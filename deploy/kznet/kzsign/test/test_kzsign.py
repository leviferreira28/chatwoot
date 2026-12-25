"""kzsign checks: variables split over runs, sealing with an A1-like certificate (a
self-signed one made here) and the HTTP layer. The LibreOffice checks run where soffice is
installed (the image)."""
import base64
import logging
import datetime
import io
import json
import os
import shutil
import sys
import threading
import unittest
import urllib.error
import urllib.request
import zipfile

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID
from pyhanko.pdf_utils.reader import PdfFileReader
from pyhanko.sign.validation import validate_pdf_signature
from pyhanko.sign.validation.status import SignatureCoverageLevel
from pypdf import PdfReader, PdfWriter

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.environ.setdefault('API_KEY', 'test-key')
# pyHanko logs why a self-signed test certificate is not trusted; that is expected here
logging.disable(logging.CRITICAL)

import docx_fill  # noqa: E402
import documents  # noqa: E402
import server  # noqa: E402

W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'


def make_docx(runs_by_paragraph):
    body = ''.join(
        '<w:p>' + ''.join(f'<w:r><w:t xml:space="preserve">{run}</w:t></w:r>' for run in runs) + '</w:p>'
        for runs in runs_by_paragraph
    )
    document = f'<?xml version="1.0" encoding="UTF-8"?><w:document xmlns:w="{W}"><w:body>{body}</w:body></w:document>'
    types = ('<?xml version="1.0" encoding="UTF-8"?>'
             '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
             '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
             '<Default Extension="xml" ContentType="application/xml"/>'
             '<Override PartName="/word/document.xml" '
             'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>')
    rels = ('<?xml version="1.0" encoding="UTF-8"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
            'Target="word/document.xml"/></Relationships>')
    output = io.BytesIO()
    with zipfile.ZipFile(output, 'w') as archive:
        archive.writestr('[Content_Types].xml', types)
        archive.writestr('_rels/.rels', rels)
        archive.writestr('word/document.xml', document)
    return output.getvalue()


def document_text(docx):
    with zipfile.ZipFile(io.BytesIO(docx)) as archive:
        xml = archive.read('word/document.xml').decode()
    from lxml import etree
    root = etree.fromstring(xml.encode())
    return [''.join(t.text or '' for t in p.iter(f'{{{W}}}t')) for p in root.iter(f'{{{W}}}p')]


def make_certificate(password='senha'):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, 'KZNET TESTE:12345678000199')])
    now = datetime.datetime.now(datetime.timezone.utc)
    certificate = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key())
                   .serial_number(x509.random_serial_number()).not_valid_before(now - datetime.timedelta(days=1))
                   .not_valid_after(now + datetime.timedelta(days=365))
                   .add_extension(x509.KeyUsage(True, True, False, False, False, False, False, False, False), critical=True)
                   .sign(key, hashes.SHA256()))
    return pkcs12.serialize_key_and_certificates(b'kz', key, certificate, None,
                                                 serialization.BestAvailableEncryption(password.encode()))


def blank_pdf():
    writer = PdfWriter()
    writer.add_blank_page(width=595, height=842)
    output = io.BytesIO()
    writer.write(output)
    return output.getvalue()


def pdf_with_pages(count):
    writer = PdfWriter()
    for _ in range(count):
        writer.add_blank_page(width=595, height=842)
    output = io.BytesIO()
    writer.write(output)
    return output.getvalue()


def text_pdf(words, height=700):
    """One page with the words written at that height (Helvetica, no other resources)."""
    from pypdf.generic import DecodedStreamObject, DictionaryObject, NameObject
    writer = PdfWriter()
    page = writer.add_blank_page(width=595, height=842)
    font = DictionaryObject({NameObject('/Type'): NameObject('/Font'), NameObject('/Subtype'): NameObject('/Type1'),
                             NameObject('/BaseFont'): NameObject('/Helvetica')})
    page[NameObject('/Resources')] = DictionaryObject(
        {NameObject('/Font'): DictionaryObject({NameObject('/F1'): writer._add_object(font)})})
    stream = DecodedStreamObject()
    stream.set_data(f'BT /F1 12 Tf 72 {height} Td ({words}) Tj ET'.encode('latin-1'))
    page[NameObject('/Contents')] = writer._add_object(stream)
    output = io.BytesIO()
    writer.write(output)
    return output.getvalue()


def join_pdfs(*parts):
    return documents.join(parts[0], parts[1]) if len(parts) == 2 else parts[0]


class DocxTest(unittest.TestCase):
    def test_fills_variables_split_over_runs_and_lists_them(self):
        docx = make_docx([['Cliente: {{nome_', 'cliente}} CPF {', '{cpf_cnpj_cliente}}'], ['Sem variável'], ['{{ dia_vencimento }}']])

        self.assertEqual(docx_fill.variables(docx), ['nome_cliente', 'cpf_cnpj_cliente', 'dia_vencimento'])
        filled = docx_fill.fill(docx, {'nome_cliente': 'Maria & Filhos', 'cpf_cnpj_cliente': '123'})
        self.assertEqual(document_text(filled), ['Cliente: Maria & Filhos CPF 123', 'Sem variável', ''])

    def test_fills_two_variables_in_the_same_run(self):
        filled = docx_fill.fill(make_docx([['{{a}} e {{b}}!']]), {'a': 'um', 'b': 'dois'})

        self.assertEqual(document_text(filled), ['um e dois!'])


class SealTest(unittest.TestCase):
    def test_reads_the_certificate_and_refuses_a_wrong_password(self):
        info = documents.certificate_info(make_certificate(), 'senha')

        self.assertEqual(info['subject'], 'KZNET TESTE:12345678000199')
        with self.assertRaises(documents.DocumentError):
            documents.certificate_info(make_certificate(), 'errada')

    def test_seals_the_pdf_in_an_incremental_update(self):
        original = blank_pdf()
        sealed = documents.seal(original, make_certificate(), 'senha', reason='Contrato assinado')

        self.assertEqual(sealed[:len(original)], original)
        signature = PdfFileReader(io.BytesIO(sealed)).embedded_signatures[0]
        status = validate_pdf_signature(signature)
        self.assertEqual(signature.field_name, 'KzChat')
        self.assertTrue(status.intact)
        self.assertEqual(status.coverage, SignatureCoverageLevel.ENTIRE_FILE)

    def test_refuses_a_wrong_password_when_sealing(self):
        with self.assertRaises(documents.DocumentError):
            documents.seal(blank_pdf(), make_certificate(), 'errada')


class WatermarkTest(unittest.TestCase):
    def test_marks_a_photo_keeping_its_size(self):
        from PIL import Image
        import watermark
        source = io.BytesIO()
        Image.new('RGB', (800, 1000), (200, 160, 120)).save(source, 'JPEG')

        marked = Image.open(io.BytesIO(watermark.mark(source.getvalue(), ['CONFIDENCIAL', '24/12/2026 13:40:14'])))

        self.assertEqual(marked.size, (800, 1000))
        middle = marked.crop((0, 400, 800, 600)).convert('L').getextrema()
        corner = marked.crop((0, 0, 200, 200)).convert('L').getextrema()
        self.assertGreater(middle[1] - middle[0], 30)
        self.assertLess(corner[1] - corner[0], 10)


    def test_marks_the_first_page_of_a_pdf_document(self):
        from PIL import Image
        import watermark
        pdf = pdf_with_pages(2)

        marked = Image.open(io.BytesIO(watermark.mark(pdf, ['CONFIDENCIAL'])))

        self.assertEqual(marked.format, 'JPEG')
        self.assertGreater(marked.size[0], 500)


    def test_gives_the_first_page_of_a_pdf_as_a_png(self):
        import watermark

        self.assertTrue(watermark.first_page(pdf_with_pages(1)).startswith(b'\x89PNG'))


class ReportPartsTest(unittest.TestCase):
    def test_drops_empty_pages_and_keeps_the_others(self):
        two_blank = pdf_with_pages(2)

        self.assertEqual(documents.page_count(documents.drop_blank_pages(two_blank)), 2)
        self.assertEqual(documents.page_count(documents.drop_blank_pages(join_pdfs(text_pdf('Relatório'), two_blank))), 1)

    def test_makes_a_qr_code_picture(self):
        self.assertTrue(documents.qr_png('https://kzchat.example/verify/abc').startswith(b'\x89PNG'))

    def test_reads_the_text_of_the_first_pages(self):
        self.assertIn('CPF / CNPJ 123', documents.page_text(text_pdf('CPF / CNPJ 123')))

    def test_writes_the_footer_on_every_page(self):
        pages = join_pdfs(text_pdf('Contrato', 700), text_pdf('Relatório', 700))

        footed = PdfReader(io.BytesIO(documents.add_footer(pages, 'KzSign KZS-1 (teste) · Lei 14.063/2020')))

        self.assertEqual([page.extract_text().splitlines()[-1] for page in footed.pages], ['KzSign KZS-1 (teste) · Lei 14.063/2020'] * 2)

    def test_adds_the_note_only_where_the_last_page_has_room(self):
        roomy = text_pdf('Fim do contrato', height=700)
        full = text_pdf('Rodapé', height=40)

        noted = documents.add_note(roomy, 'Assinado eletronicamente por MARIA via KzSign')
        self.assertIn('MARIA', PdfReader(io.BytesIO(noted)).pages[-1].extract_text())
        self.assertEqual(documents.add_note(full, 'Assinado eletronicamente por MARIA'), full)


@unittest.skipUnless(shutil.which('soffice'), 'LibreOffice not installed')
class ConversionTest(unittest.TestCase):
    def test_renders_a_filled_docx_and_finalizes_with_the_audit_page(self):
        rendered = documents.to_pdf(docx_fill.fill(make_docx([['Olá {{nome_cliente}}']]), {'nome_cliente': 'Maria'}), 'docx')
        audit = documents.to_pdf('<html><body><h1>Auditoria</h1></body></html>'.encode(), 'html')
        joined = documents.join(rendered, audit)

        self.assertEqual(documents.page_count(rendered), 1)
        self.assertEqual(documents.page_count(joined), 2)
        self.assertIn('Maria', PdfReader(io.BytesIO(rendered)).pages[0].extract_text())

    def test_converts_an_html_report_to_pdf(self):
        # The audit reports start with a table, as here: LibreOffice may drop loose text that opens the page
        html = ('<html><body><table><tr><td><h1>Auditoria de atendimento</h1></td></tr></table>'
                '<table><tr><td>Ana</td><td>92</td></tr></table></body></html>')
        pdf = documents.html_pdf(html)

        self.assertEqual(documents.page_count(pdf), 1)
        self.assertIn('Auditoria de atendimento', PdfReader(io.BytesIO(pdf)).pages[0].extract_text())

    def test_puts_the_logo_and_the_qr_code_in_the_report(self):
        html = '<html><body><p>Relatório</p><img src="kzsign:logo" width="100"><img src="kzsign:qr" width="80"></body></html>'
        report = documents.report_pdf(html, 'https://kzchat.example/verify/abc')
        page = PdfReader(io.BytesIO(report)).pages[0]

        self.assertEqual(documents.page_count(report), 1)
        self.assertEqual(len(page.images), 2)


class HttpTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        server.API_KEY = 'test-key'
        cls.httpd = server.ThreadingHTTPServer(('127.0.0.1', 0), server.Handler)
        cls.url = f'http://127.0.0.1:{cls.httpd.server_address[1]}'
        threading.Thread(target=cls.httpd.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.httpd.shutdown()

    def post(self, path, body, key='test-key'):
        request = urllib.request.Request(f'{self.url}{path}', data=json.dumps(body).encode(), method='POST',
                                         headers={'Authorization': f'Bearer {key}', 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(request) as response:
                return response.status, json.loads(response.read())
        except urllib.error.HTTPError as error:
            return error.code, json.loads(error.read())

    def test_refuses_without_the_key(self):
        status, _ = self.post('/variables', {'docx': 'x'}, key='wrong')

        self.assertEqual(status, 401)

    def test_lists_variables_and_reads_a_certificate(self):
        docx = base64.b64encode(make_docx([['{{nome_cliente}}']])).decode()
        status, body = self.post('/variables', {'docx': docx})
        self.assertEqual((status, body), (200, {'variables': ['nome_cliente']}))

        status, body = self.post('/certificate', {'pkcs12': base64.b64encode(make_certificate()).decode(), 'password': 'x'})
        self.assertEqual(status, 422)

    def test_says_what_is_missing(self):
        status, body = self.post('/render', {'values': {}})

        self.assertEqual((status, body), (400, {'error': 'docx is required'}))


if __name__ == '__main__':
    unittest.main()
