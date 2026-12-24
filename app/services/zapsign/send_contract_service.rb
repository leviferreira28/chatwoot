# Sends a contract for signature from a conversation ("Contratos" tab, or an AI agent's tool):
# ZapSign creates it from the model with the values checked by whoever sends it, or from a PDF
# already filled in (pdf: the file's bytes, template_token "pdf"), follows it
# with a webhook to KzChat, and the signing link goes to the customer in the conversation
# itself (an AI agent sends it in its own reply: notify_customer false). A note records who
# sent which contract.
class Zapsign::SendContractService
  class Error < StandardError; end

  # answers: [{ 'variable' => '{{NOME}}', 'value' => 'Maria' }]; sent_by: the person or AI agent, for the note
  PDF_SOURCE = 'pdf'.freeze

  pattr_initialize [:conversation!, :template_token!, :template_name!, :signer_name!, :sent_by!,
                    { answers: [], pdf: nil, message_sender: nil, notify_customer: true }]

  def perform
    raise Error, I18n.t(saved_but_off? ? 'zapsign.errors.disabled' : 'zapsign.errors.no_credential') if client.nil?
    raise Error, I18n.t('zapsign.errors.no_signer') if signer_name.blank? || phone.blank?

    record = save(pdf ? client.upload_document(upload_body) : client.create_document(document_body))
    follow(record)
    send_link(record)
    record
  rescue Zapsign::Client::Error => e
    raise Error, I18n.t('zapsign.errors.api', error: e.message)
  end

  private

  # ZapSign tells KzChat when the contract is signed, refused or deleted
  def follow(record)
    account = conversation.account
    client.follow_document(record.doc_token, url: Zapsign::Webhook.url(account), secret: Zapsign::Webhook.secret(account))
  end

  def client
    @client ||= Zapsign::Client.for(conversation.account)
  end

  def saved_but_off?
    Zapsign::Client.for(conversation.account, even_off: true).present?
  end

  # The customer's WhatsApp, without the country code
  def phone
    @phone ||= conversation.contact&.phone_number.to_s.gsub(/\D/, '').delete_prefix('55').presence
  end

  def document_body
    {
      template_id: template_token, signer_name: signer_name, signer_phone_country: '55', signer_phone_number: phone,
      data: answers.map { |answer| { de: answer['variable'], para: answer['value'].to_s } },
      external_id: "kzchat-#{conversation.account_id}-#{conversation.display_id}", lang: 'pt-br', folder_path: '/KzChat',
      disable_signer_emails: true, send_automatic_whatsapp: false
    }
  end

  def upload_body
    {
      name: template_name, base64_pdf: Base64.strict_encode64(pdf), lang: 'pt-br', folder_path: '/KzChat', disable_signer_emails: true,
      external_id: "kzchat-#{conversation.account_id}-#{conversation.display_id}",
      signers: [{ name: signer_name, phone_country: '55', phone_number: phone, auth_mode: 'assinaturaTela',
                  send_automatic_email: false, send_automatic_whatsapp: false }]
    }
  end

  def save(document)
    signer = Array(document['signers']).first.to_h
    ZapsignDocument.create!(
      account: conversation.account, conversation: conversation, contact: conversation.contact, doc_token: document['token'],
      template_token: pdf ? PDF_SOURCE : template_token, name: template_name, answers: answers, sent_by: sent_by,
      sent_by_user_id: (message_sender.id if message_sender.is_a?(User)),
      sign_url: signer['sign_url'].presence || "https://app.zapsign.com.br/verificar/#{signer['token']}"
    )
  end

  def send_link(record)
    return note(I18n.t('zapsign.notes.sent', contract: record.name, by: sent_by)) unless notify_customer

    first_name = AiAgents::ContactName.first_name(signer_name).presence || signer_name
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :outgoing,
                                  sender: message_sender, content: I18n.t('zapsign.link_message', name: first_name,
                                                                                                  contract: record.name, link: record.sign_url))
    note(I18n.t('zapsign.notes.sent', contract: record.name, by: sent_by))
  end

  def note(content)
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :activity, content: content)
  end
end
