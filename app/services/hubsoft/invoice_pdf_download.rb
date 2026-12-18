# Downloads an invoice's PDF from its HubSoft link, refusing what is not a PDF (HubSoft
# answers an expired or wrong link with an HTML page, not an error code)
class Hubsoft::InvoicePdfDownload
  MAX_PDF_SIZE = 10.megabytes
  DOWNLOAD_TIMEOUT_SECONDS = 30

  pattr_initialize :link

  def perform
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.no_pdf') unless link.to_s.start_with?('https://')

    response = HTTParty.get(link.to_s, timeout: DOWNLOAD_TIMEOUT_SECONDS)
    body = response.body.to_s
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.pdf_download') unless response.success? && pdf?(body)

    body
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.unreachable', error: e.message.truncate(150))
  end

  def upload(filename)
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new(perform), filename: filename, content_type: 'application/pdf')
  end

  private

  def pdf?(body)
    body.start_with?('%PDF') && body.bytesize <= MAX_PDF_SIZE
  end
end
