# kzsign, the stack's internal document service (deploy/kznet/kzsign): reads a .docx's
# variables, fills it into a PDF, reads an A1 certificate and seals a signed contract with
# it. Files travel in base64; KZSIGN_URL and KZSIGN_API_KEY come from the stack.
class KzSignature::Client
  TIMEOUT_SECONDS = 150

  class Error < StandardError; end

  def variables(docx)
    request('/variables', docx: encode(docx))['variables']
  end

  def render(docx, values)
    decode(request('/render', docx: encode(docx), values: values)['pdf'])
  end

  # { 'subject', 'issuer', 'serial', 'not_before', 'not_after' }
  def certificate(pkcs12, password)
    request('/certificate', pkcs12: encode(pkcs12), password: password)
  end

  # A verification photo with the lines written across it (CONFIDENCIAL, when it was sent)
  def watermark(image, lines)
    decode(request('/watermark', image: encode(image), lines: lines)['image'])
  end

  # The first page of a PDF as a PNG (a document sent as PDF, for the identity check)
  def page_image(pdf)
    decode(request('/page', pdf: encode(pdf))['image'])
  end

  # The text of a PDF's first pages (the contract's identification data)
  def page_text(pdf)
    request('/text', pdf: encode(pdf))['text'].to_s
  end

  # An HTML page as a PDF (the quality audit's reports)
  def html_pdf(html)
    decode(request('/html', html: html)['pdf'])
  end

  # The contract (with the signature note at its end, when there is room) and the signatures
  # report after it, sealed with the certificate: [pdf, sha256].
  # report: { audit_html:, qr_url:, note:, footer:, reason: } (the QR Code of qr_url goes in the
  # report; the footer line on every page)
  def finalize(pdf:, setting:, report:, timestamp: true)
    body = report.slice(:audit_html, :qr_url, :note, :footer, :reason)
                 .merge(pdf: encode(pdf), pkcs12: setting.certificate, password: setting.certificate_password,
                        tsa_url: timestamp ? setting.timestamp_url : '')
    result = request('/finalize', body)
    [decode(result['pdf']), result['sha256']]
  end

  private

  def request(path, body)
    response = HTTParty.post("#{base_url}#{path}", body: body.to_json, timeout: TIMEOUT_SECONDS,
                                                   headers: { 'Authorization' => "Bearer #{api_key}", 'Content-Type' => 'application/json' })
    raise Error, error_of(response) unless response.success?

    response.parsed_response
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error => e
    raise Error, "kzsign: #{e.class.name}"
  end

  def error_of(response)
    body = response.parsed_response
    (body.is_a?(Hash) && body['error'].presence) || "kzsign #{response.code}"
  end

  def base_url
    ENV.fetch('KZSIGN_URL', 'http://kzsign:8080')
  end

  def api_key
    ENV.fetch('KZSIGN_API_KEY', '')
  end

  def encode(data)
    Base64.strict_encode64(data)
  end

  def decode(data)
    Base64.strict_decode64(data.to_s)
  end
end
