# The PIX QR code image of an invoice, as the n8n flow sent it: the copy-and-paste code drawn
# by api.qrserver.com (300x300 PNG) and attached to the conversation. When the image doesn't
# come, the invoice still goes with the PDF and the copy button.
class AgentTools::PixQrCode
  URL = 'https://api.qrserver.com/v1/create-qr-code/'.freeze
  SIZE = '300x300'.freeze
  TIMEOUT_SECONDS = 15
  PNG_SIGNATURE = "\x89PNG".b

  pattr_initialize :pix_code

  # The blob to attach, or nil
  def upload
    response = HTTParty.get(URL, query: { size: SIZE, data: pix_code }, timeout: TIMEOUT_SECONDS)
    body = response.body.to_s.b
    return log("HTTP #{response.code}") unless response.success? && body.start_with?(PNG_SIGNATURE)

    ActiveStorage::Blob.create_and_upload!(io: StringIO.new(body), filename: 'pix-qrcode.png', content_type: 'image/png')
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    log(e.message)
  end

  private

  def log(reason)
    Rails.logger.warn("[PixQrCode] QR code image not created: #{reason.to_s.truncate(150)}")
    nil
  end
end
