# Sends a contract for signature with the KzSign from a conversation: the PDF
# comes from a model filled with the values checked by the sender (kzsign renders the
# .docx) or is an uploaded PDF already filled in. The signing link goes to the customer in
# the conversation and a note records who sent it. What the customer goes through comes from
# the model (or the defaults, for a PDF) and may be changed for this send.
class KzSignature::SendService
  class Error < StandardError; end

  # answers: [{ 'variable' => '{{nome_cliente}}', 'value' => 'Maria' }]; options: { 'email_code' => true }
  pattr_initialize [:conversation!, :signer_name!, :sent_by!,
                    { template: nil, answers: [], pdf: nil, name: nil, message_sender: nil, notify_customer: true, options: {} }]

  def perform
    raise Error, I18n.t('kz_signature.errors.disabled') unless setting.enabled?
    raise Error, I18n.t('kz_signature.errors.not_ready') unless setting.ready?
    raise Error, I18n.t('kz_signature.errors.no_signer') if signer_name.blank? || phone.blank?

    check_settings!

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

  def email
    conversation.contact&.email.presence
  end

  def settings
    @settings ||= KzSignatureTemplate.normalize_options((template ? template.settings : KzSignatureTemplate::OPTIONS).merge(options.to_h))
  end

  def check_settings!
    error = KzSignatureTemplate.options_error(settings)
    raise Error, I18n.t("kz_signature.errors.options.#{error}") if error
    raise Error, I18n.t('kz_signature.errors.no_email') if settings['email_code'] && email.blank?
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
      name: (name.presence || template&.name).to_s, answers: answers, options: settings,
      original_sha256: Digest::SHA256.hexdigest(document), expires_at: setting.link_days.days.from_now
    }.merge(people_attributes)
  end

  # Who signs and who sent it
  def people_attributes
    { signer_name: signer_name, signer_phone: phone, signer_email: email, sent_by: sent_by,
      sent_by_user_id: (message_sender.id if message_sender.is_a?(User)) }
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
