"""PDF work of the signatures: a .docx or an HTML page turned into PDF by LibreOffice, the
signatures report joined after the contract (with the KzSign logo and the QR Code of the ITI
validator), a small note of the signature at the end of the contract when there is room, a
footer line on every page, and the result sealed with the company's A1 certificate (PAdES B-T: CMS signature plus an
RFC 3161 timestamp, which Adobe validates)."""
import base64
import hashlib
import io
import os
import subprocess
import tempfile
import uuid
from datetime import timezone

import qrcode

from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID
from pyhanko import stamp
from pyhanko.pdf_utils import text
from pyhanko.pdf_utils.font.basic import SimpleFontEngineFactory
from pyhanko.pdf_utils.incremental_writer import IncrementalPdfFileWriter
from pyhanko.pdf_utils.writer import copy_into_new_writer
from pyhanko.pdf_utils.reader import PdfFileReader
from pyhanko.sign import fields, signers
from pyhanko.sign.timestamps.requests_client import HTTPTimeStamper
from pypdf import PdfReader, PdfWriter
from pypdf.generic import ArrayObject, DecodedStreamObject, DictionaryObject, NameObject

CONVERT_TIMEOUT_SECONDS = 120
TIMESTAMP_TIMEOUT_SECONDS = 20
SIGNATURE_FIELD = 'KzChat'
LOGO_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'assets', 'kzsign-logo.png')
# The report's HTML names these pictures; kzsign puts them in
LOGO_SOURCE = 'kzsign:logo'
QR_SOURCE = 'kzsign:qr'
# The note at the end of the contract: a box this tall above the bottom margin
NOTE_MARGIN = 36
NOTE_HEIGHT = 30


class DocumentError(Exception):
    pass


def to_pdf(content: bytes, extension: str) -> bytes:
    """A .docx or .html converted by LibreOffice, each call with its own profile so calls
    running together don't lock each other."""
    export = 'pdf:writer_web_pdf_Export' if extension == 'html' else 'pdf'
    with tempfile.TemporaryDirectory() as folder:
        source = os.path.join(folder, f'document.{extension}')
        with open(source, 'wb') as file:
            file.write(content)
        profile = f'file://{folder}/profile-{uuid.uuid4().hex}'
        command = ['soffice', f'-env:UserInstallation={profile}', '--headless', '--norestore',
                   '--convert-to', export, '--outdir', folder, source]
        try:
            subprocess.run(command, check=True, capture_output=True, timeout=CONVERT_TIMEOUT_SECONDS)
        except (subprocess.SubprocessError, OSError) as error:
            raise DocumentError(f'conversion failed: {type(error).__name__}') from error
        result = os.path.join(folder, 'document.pdf')
        if not os.path.exists(result):
            raise DocumentError('conversion produced no PDF')
        with open(result, 'rb') as file:
            return file.read()


def report_pdf(html: str, qr_url: str = '') -> bytes:
    """The signatures report: its HTML with the logo and the QR Code put in, without the empty
    pages LibreOffice may leave."""
    html = html.replace(LOGO_SOURCE, _data_url(_read(LOGO_PATH)))
    if qr_url:
        html = html.replace(QR_SOURCE, _data_url(qr_png(qr_url)))
    return drop_blank_pages(to_pdf(html.encode(), 'html'))


def html_pdf(html: str) -> bytes:
    """An HTML page (the quality audit's reports) as a PDF, without the empty pages LibreOffice
    may leave."""
    return drop_blank_pages(to_pdf(html.encode(), 'html'))


def qr_png(url: str) -> bytes:
    code = qrcode.QRCode(border=1, box_size=8, error_correction=qrcode.constants.ERROR_CORRECT_M)
    code.add_data(url)
    output = io.BytesIO()
    code.make_image().save(output)
    return output.getvalue()


def drop_blank_pages(pdf: bytes) -> bytes:
    reader = PdfReader(io.BytesIO(pdf))
    pages = [page for page in reader.pages if page.extract_text().strip() or _has_images(page)]
    if len(pages) == len(reader.pages) or not pages:
        return pdf
    writer = PdfWriter()
    for page in pages:
        writer.add_page(page)
    output = io.BytesIO()
    writer.write(output)
    return output.getvalue()


def add_note(pdf: bytes, note: str) -> bytes:
    """A small box with the signature note at the bottom of the last page, only when no text
    sits there; otherwise the contract stays as it is (the report comes right after it)."""
    reader = PdfReader(io.BytesIO(pdf))
    page = reader.pages[-1]
    box = page.mediabox
    left, bottom, right = float(box.left), float(box.bottom), float(box.right)
    top_of_note = bottom + NOTE_MARGIN + NOTE_HEIGHT
    lowest = _lowest_text(page)
    if not note or lowest is None or lowest < top_of_note + 12:
        return pdf
    writer = copy_into_new_writer(PdfFileReader(io.BytesIO(pdf)))
    style = stamp.TextStampStyle(
        stamp_text=note, border_width=1,
        text_box_style=text.TextBoxStyle(font=SimpleFontEngineFactory('Helvetica', 0.5), font_size=7, leading=9),
    )
    width = right - left - 2 * NOTE_MARGIN
    note_stamp = stamp.TextStamp(writer, style=style, box=_box(width, NOTE_HEIGHT))
    note_stamp.apply(len(reader.pages) - 1, left + NOTE_MARGIN, bottom + NOTE_MARGIN)
    output = io.BytesIO()
    writer.write(output)
    return output.getvalue()


FOOTER_X = 40
FOOTER_Y = 14
FOOTER_SIZE = 6.5
FOOTER_FONT = '/KzSignFooter'


def add_footer(pdf: bytes, footer: str) -> bytes:
    """One small grey line at the foot of every page (the signature platform, the protocol and
    the law), drawn straight into each page in Helvetica."""
    if not footer:
        return pdf
    reader = PdfReader(io.BytesIO(pdf))
    writer = PdfWriter(clone_from=reader)
    font = writer._add_object(DictionaryObject({
        NameObject('/Type'): NameObject('/Font'), NameObject('/Subtype'): NameObject('/Type1'),
        NameObject('/BaseFont'): NameObject('/Helvetica'), NameObject('/Encoding'): NameObject('/WinAnsiEncoding'),
    }))
    text = _pdf_string(footer)
    for page in writer.pages:
        if '/Resources' not in page:
            page[NameObject('/Resources')] = DictionaryObject()
        resources = page['/Resources'].get_object()
        if '/Font' not in resources:
            resources[NameObject('/Font')] = DictionaryObject()
        resources['/Font'].get_object()[NameObject(FOOTER_FONT)] = font
        box = page.mediabox
        line = (f'q 0.45 g BT {FOOTER_FONT} {FOOTER_SIZE} Tf {float(box.left) + FOOTER_X} '
                f'{float(box.bottom) + FOOTER_Y} Td ({text}) Tj ET Q').encode('latin-1')
        _append_content(writer, page, line)
    output = io.BytesIO()
    writer.write(output)
    return output.getvalue()


def join(first: bytes, second: bytes) -> bytes:
    writer = PdfWriter()
    for part in (first, second):
        writer.append(PdfReader(io.BytesIO(part)))
    output = io.BytesIO()
    writer.write(output)
    return output.getvalue()


def page_text(pdf: bytes, pages: int = 3) -> str:
    """The text of the first pages (the contract's identification data, such as the CPF)."""
    reader = PdfReader(io.BytesIO(pdf))
    return '\n'.join((page.extract_text() or '') for page in reader.pages[:pages])


def page_count(pdf: bytes) -> int:
    return len(PdfReader(io.BytesIO(pdf)).pages)


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def certificate_info(pkcs12_data: bytes, password: str) -> dict:
    """Who the certificate belongs to and until when it is valid, refusing a wrong password."""
    try:
        key, certificate, _chain = pkcs12.load_key_and_certificates(pkcs12_data, password.encode())
    except ValueError as error:
        raise DocumentError('invalid certificate or password') from error
    if key is None or certificate is None:
        raise DocumentError('the file has no private key and certificate')
    return {
        'subject': _common_name(certificate.subject),
        'issuer': _common_name(certificate.issuer),
        'serial': format(certificate.serial_number, 'x'),
        'not_before': certificate.not_valid_before_utc.astimezone(timezone.utc).isoformat(),
        'not_after': certificate.not_valid_after_utc.astimezone(timezone.utc).isoformat(),
    }


def seal(pdf: bytes, pkcs12_data: bytes, password: str, tsa_url: str = '', reason: str = '', location: str = '') -> bytes:
    """The PDF signed with the certificate in an incremental update, timestamped when a
    timestamp server is given."""
    try:
        signer = signers.SimpleSigner.load_pkcs12_data(pkcs12_data, other_certs=[], passphrase=password.encode())
    except (ValueError, OSError) as error:
        raise DocumentError('invalid certificate or password') from error
    if signer is None:
        raise DocumentError('invalid certificate or password')
    metadata = signers.PdfSignatureMetadata(
        field_name=SIGNATURE_FIELD, subfilter=fields.SigSeedSubFilter.PADES, md_algorithm='sha256',
        reason=reason or None, location=location or None,
    )
    timestamper = HTTPTimeStamper(tsa_url, timeout=TIMESTAMP_TIMEOUT_SECONDS) if tsa_url else None
    writer = IncrementalPdfFileWriter(io.BytesIO(pdf))
    output = io.BytesIO()
    try:
        signers.sign_pdf(writer, metadata, signer=signer, timestamper=timestamper, output=output)
    except Exception as error:  # pyHanko raises several kinds (timestamp server, PDF structure)
        raise DocumentError(f'sealing failed: {type(error).__name__}: {str(error)[:200]}') from error
    return output.getvalue()


def _append_content(writer, page, content: bytes):
    """Draws content over the page, after its own, with the page's drawing state saved and
    restored around it (so a page that leaves the coordinates changed can't move the footer)."""
    def stream(data):
        item = DecodedStreamObject()
        item.set_data(data)
        return writer._add_object(item)

    existing = page.get('/Contents')
    existing = existing.get_object() if existing is not None else None
    parts = list(existing) if isinstance(existing, ArrayObject) else ([page.raw_get('/Contents')] if existing is not None else [])
    page[NameObject('/Contents')] = ArrayObject([stream(b'q'), *parts, stream(b'Q'), stream(content)])


def _pdf_string(text: str) -> str:
    """Text for a PDF string in WinAnsi: brackets and backslashes escaped, other characters dropped."""
    safe = text.encode('cp1252', 'ignore').decode('latin-1')
    return safe.replace('\\', '\\\\').replace('(', '\\(').replace(')', '\\)')


def _lowest_text(page):
    """The height of the lowest text on the page, in PDF units (None on a page without text)."""
    heights = []

    def visit(content, cm, tm, _font, _size):
        if content.strip():
            heights.append(tm[4] * cm[1] + tm[5] * cm[3] + cm[5])

    page.extract_text(visitor_text=visit)
    return min(heights) if heights else None


def _has_images(page) -> bool:
    """Whether the page draws a picture: LibreOffice lists every picture of the document in the
    resources of every page, blank ones too, so only a drawing operation (Do) counts."""
    contents = page.get_contents()
    return contents is not None and any(operator == b'Do' for _operands, operator in contents.operations)


def _box(width, height):
    from pyhanko.pdf_utils.layout import BoxConstraints
    return BoxConstraints(width=width, height=height)


def _read(path):
    with open(path, 'rb') as file:
        return file.read()


def _data_url(png: bytes) -> str:
    return 'data:image/png;base64,' + base64.b64encode(png).decode()


def _common_name(name) -> str:
    values = name.get_attributes_for_oid(NameOID.COMMON_NAME)
    return values[0].value if values else name.rfc4514_string()
