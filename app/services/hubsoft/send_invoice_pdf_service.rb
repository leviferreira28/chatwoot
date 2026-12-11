# Sends an open invoice to the customer as a PDF file, instead of a link: the invoice is
# read again from HubSoft (the agent only picks it), its PDF downloaded and attached to an
# outgoing message of the conversation.
class Hubsoft::SendInvoicePdfService
  MAX_PDF_SIZE = 10.megabytes
  DOWNLOAD_TIMEOUT_SECONDS = 30

  pattr_initialize [:client!, :user!, :conversation!, :service_id!, :invoice_id!, :caption]

  def perform
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(download), filename: filename, content_type: 'application/pdf')
    Messages::MessageBuilder.new(user, conversation, { content: caption.presence, private: false, attachments: [blob] }).perform
  end

  private

  def invoice
    @invoice ||= client.open_invoices(service_id).find { |item| item['id_fatura'].to_i == invoice_id.to_i } ||
                 raise(Hubsoft::Client::Error, I18n.t('hubsoft.errors.invoice_not_found'))
  end

  def download
    link = invoice['link'].to_s
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.no_pdf') unless link.start_with?('https://')

    response = HTTParty.get(link, timeout: DOWNLOAD_TIMEOUT_SECONDS)
    body = response.body.to_s
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.pdf_download') unless response.success? && pdf?(body)

    body
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.unreachable', error: e.message.truncate(150))
  end

  # HubSoft answers an expired or wrong link with an HTML page, not an error code
  def pdf?(body)
    body.start_with?('%PDF') && body.bytesize <= MAX_PDF_SIZE
  end

  def filename
    due_date = invoice['data_vencimento'].to_s.tr('/', '-')
    ['fatura', due_date.presence || invoice['id_fatura']].join('-') + '.pdf'
  end
end
