# Sends an open invoice to the customer as a PDF file, instead of a link: the invoice is
# read again from HubSoft (the agent only picks it), its PDF downloaded and attached to an
# outgoing message of the conversation.
class Hubsoft::SendInvoicePdfService
  pattr_initialize [:client!, :user!, :conversation!, :service_id!, :invoice_id!, :caption]

  def perform
    blob = Hubsoft::InvoicePdfDownload.new(invoice['link']).upload(filename)
    Messages::MessageBuilder.new(user, conversation, { content: caption.presence, private: false, attachments: [blob] }).perform
  end

  private

  def invoice
    @invoice ||= client.open_invoices(service_id).find { |item| item['id_fatura'].to_i == invoice_id.to_i } ||
                 raise(Hubsoft::Client::Error, I18n.t('hubsoft.errors.invoice_not_found'))
  end

  def filename
    due_date = invoice['data_vencimento'].to_s.tr('/', '-')
    ['fatura', due_date.presence || invoice['id_fatura']].join('-') + '.pdf'
  end
end
