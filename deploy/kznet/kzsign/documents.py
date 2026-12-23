"""PDF work of the signatures: a .docx or an HTML page turned into PDF by LibreOffice, the
audit page joined after the contract, and the result sealed with the company's A1
certificate (PAdES B-T: CMS signature plus an RFC 3161 timestamp, which Adobe validates)."""
import hashlib
import io
import os
import subprocess
import tempfile
import uuid
from datetime import timezone

from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID
from pyhanko.pdf_utils.incremental_writer import IncrementalPdfFileWriter
from pyhanko.sign import fields, signers
from pyhanko.sign.timestamps.requests_client import HTTPTimeStamper
from pypdf import PdfReader, PdfWriter

CONVERT_TIMEOUT_SECONDS = 120
TIMESTAMP_TIMEOUT_SECONDS = 20
SIGNATURE_FIELD = 'KzChat'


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


def join(first: bytes, second: bytes) -> bytes:
    writer = PdfWriter()
    for part in (first, second):
        writer.append(PdfReader(io.BytesIO(part)))
    output = io.BytesIO()
    writer.write(output)
    return output.getvalue()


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


def _common_name(name) -> str:
    values = name.get_attributes_for_oid(NameOID.COMMON_NAME)
    return values[0].value if values else name.rfc4514_string()
