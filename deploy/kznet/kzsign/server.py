"""kzsign: the KzChat document service for its own signatures. Internal only (the stack's
network), with the server key in every request. Bodies are JSON with files in base64;
nothing is stored and no body is logged, as they carry customer data and the certificate.

GET  /health
POST /variables   { docx }                      -> { variables }
POST /render      { docx, values }              -> { pdf, pages }
POST /certificate { pkcs12, password }          -> { subject, issuer, serial, not_before, not_after }
POST /watermark   { image, lines }              -> { image }  (a verification photo marked)
POST /page        { pdf }                       -> { image }  (the first page of a PDF, as a PNG)
POST /text        { pdf }                       -> { text }   (the text of the first pages)
POST /html        { html }                      -> { pdf, pages } (an HTML page as a PDF: the quality audit's reports)
POST /finalize    { pdf, audit_html, qr_url, note, footer, pkcs12, password, tsa_url, reason, location }
                                                -> { pdf, sha256, pages }
The report's HTML names its pictures kzsign:logo and kzsign:qr (the QR Code of qr_url).
"""
import base64
import binascii
import hmac
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import docx_fill
import documents
import watermark

PORT = int(os.environ.get('PORT', '8080'))
API_KEY = os.environ.get('API_KEY', '')
MAX_BODY_BYTES = 60 * 1024 * 1024


class RequestError(Exception):
    pass


def decode(payload, key):
    value = payload.get(key)
    if not isinstance(value, str) or not value:
        raise RequestError(f'{key} is required')
    try:
        return base64.b64decode(value, validate=True)
    except (binascii.Error, ValueError) as error:
        raise RequestError(f'{key} is not base64') from error


def encode(data):
    return base64.b64encode(data).decode()


def handle_variables(payload):
    return {'variables': docx_fill.variables(decode(payload, 'docx'))}


def handle_render(payload):
    values = payload.get('values') or {}
    if not isinstance(values, dict):
        raise RequestError('values must be an object')
    pdf = documents.to_pdf(docx_fill.fill(decode(payload, 'docx'), values), 'docx')
    return {'pdf': encode(pdf), 'pages': documents.page_count(pdf)}


def handle_certificate(payload):
    return documents.certificate_info(decode(payload, 'pkcs12'), str(payload.get('password') or ''))


def handle_finalize(payload):
    contract = decode(payload, 'pdf')
    audit_html = payload.get('audit_html')
    if not isinstance(audit_html, str) or not audit_html:
        raise RequestError('audit_html is required')
    contract = documents.add_note(contract, str(payload.get('note') or ''))
    report = documents.report_pdf(audit_html, str(payload.get('qr_url') or ''))
    joined = documents.add_footer(documents.join(contract, report), str(payload.get('footer') or ''))
    sealed = documents.seal(joined, decode(payload, 'pkcs12'), str(payload.get('password') or ''),
                            str(payload.get('tsa_url') or ''), str(payload.get('reason') or ''),
                            str(payload.get('location') or ''))
    return {'pdf': encode(sealed), 'sha256': documents.sha256(sealed), 'pages': documents.page_count(sealed)}


def handle_watermark(payload):
    lines = payload.get('lines') or []
    if not isinstance(lines, list):
        raise RequestError('lines must be a list')
    return {'image': encode(watermark.mark(decode(payload, 'image'), lines))}


def handle_page(payload):
    return {'image': encode(watermark.first_page(decode(payload, 'pdf')))}


def handle_text(payload):
    return {'text': documents.page_text(decode(payload, 'pdf'))}


def handle_html(payload):
    html = payload.get('html')
    if not isinstance(html, str) or not html:
        raise RequestError('html is required')
    pdf = documents.html_pdf(html)
    return {'pdf': encode(pdf), 'pages': documents.page_count(pdf)}


ROUTES = {
    '/html': handle_html,
    '/page': handle_page,
    '/text': handle_text,
    '/variables': handle_variables,
    '/render': handle_render,
    '/certificate': handle_certificate,
    '/finalize': handle_finalize,
    '/watermark': handle_watermark,
}


class Handler(BaseHTTPRequestHandler):
    server_version = 'kzsign'

    def do_GET(self):
        if self.path == '/health':
            return self.reply(200, {'ok': True})
        return self.reply(404, {'error': 'not found'})

    def do_POST(self):
        route = ROUTES.get(self.path)
        if route is None:
            return self.reply(404, {'error': 'not found'})
        if not self.authorized():
            return self.reply(401, {'error': 'unauthorized'})
        try:
            return self.reply(200, route(self.read_json()))
        except RequestError as error:
            return self.reply(400, {'error': str(error)})
        except documents.DocumentError as error:
            return self.reply(422, {'error': str(error)})
        except Exception as error:  # the cause goes to the log, never the request body
            print(f'{self.path} failed: {type(error).__name__}', file=sys.stderr)
            return self.reply(500, {'error': 'internal error'})

    def authorized(self):
        given = self.headers.get('Authorization', '')
        expected = f'Bearer {API_KEY}'
        return bool(API_KEY) and hmac.compare_digest(given.encode(), expected.encode())

    def read_json(self):
        length = int(self.headers.get('Content-Length') or 0)
        if length <= 0 or length > MAX_BODY_BYTES:
            raise RequestError('body missing or too large')
        try:
            payload = json.loads(self.rfile.read(length))
        except ValueError as error:
            raise RequestError('body is not JSON') from error
        if not isinstance(payload, dict):
            raise RequestError('body must be an object')
        return payload

    def reply(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    # Only method, path and status: bodies carry customer data and the certificate
    def log_message(self, format, *args):  # noqa: A002 (the base class names it so)
        sys.stderr.write(f'{self.command} {self.path} {args[1] if len(args) > 1 else ""}\n')


def main():
    if not API_KEY:
        print('API_KEY is required', file=sys.stderr)
        sys.exit(1)
    ThreadingHTTPServer(('0.0.0.0', PORT), Handler).serve_forever()


if __name__ == '__main__':
    main()
