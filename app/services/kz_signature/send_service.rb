# Sends a contract for signature with the Assinatura KzChat from a conversation: the PDF
# comes from a model filled with the values checked by the sender (kzsign renders the
# .docx) or is an uploaded PDF already filled in. The signing link goes to the customer in
# the conversation and a note records who sent it.
class KzSignature::SendService
  class Error < StandardError; end

  # answers: [{ 'variable' => '{{nome_cliente}}', 'value' => 'Maria' }]
  pattr_initialize [:conversation!, :signer_name!, :sent_by!,
                    { template: nil, answers: [], pdf: nil, name: nil, message_sender: nil, notify_customer: true }]

  def perform
    raise Error, I18n.t('kz_signature.errors.not_ready') unless setting.ready?
    raise Error, I18n.t('kz_signature.errors.no_signer') if signer_name.blank? || phone.blank?

    request = create(pdf || rendered)
    request.record_event!('created', nil, 'by' => sent_by)
    send_link(request)
    request
  rescue KzSignature::Client::Error => e
    raise Error, I18n.t('kz_signature.errors.service', error: e.message)
  end

  private

  def setting
    @setting ||= KzSignatureSetting.for(conversation.account)
  end

  def phone
    @phone ||= conversation.contact&.phone_number.presence
  end

  def rendered
    values = answers.to_h { |answer| [answer['variable'].to_s.delete('{} '), answer['value'].to_s] }
    docx = template.file.blob.open(&:read)
    KzSignature::Client.new.render(docx, values)
  end

  def create(document)
    request = KzSignatureRequest.new(request_attributes(document))
    request.original_pdf.attach(io: StringIO.new(document), filename: "#{request.name.parameterize.presence || 'contrato'}.pdf",
                                content_type: 'application/pdf')
    request.save!
    request
  end

  def request_attributes(document)
    {
      account: conversation.account, conversation: conversation, contact: conversation.contact, kz_signature_template: template,
      name: (name.presence || template&.name).to_s, signer_name: signer_name, signer_phone: phone, sent_by: sent_by,
      answers: answers, options: template ? template.settings : KzSignatureTemplate::OPTIONS,
      original_sha256: Digest::SHA256.hexdigest(document), expires_at: setting.link_days.days.from_now
    }
  end

  def send_link(request)
    if notify_customer
      first_name = AiAgents::ContactName.first_name(signer_name).presence || signer_name
      conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :outgoing, sender: message_sender,
                                    content: I18n.t('kz_signature.link_message', name: first_name, contract: request.name,
                                                                                 link: request.link_url, days: setting.link_days))
    end
    note(I18n.t('kz_signature.notes.sent', contract: request.name, by: sent_by))
  end

  def note(content)
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :activity, content: content)
  end
end
