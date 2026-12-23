# The signed contract in the conversation: a private note for the team with the sealed PDF
# and its SHA-256, and the same PDF to the customer when the channel can still reply.
class KzSignature::Delivery
  pattr_initialize :request, :pdf

  def perform
    note = message(message_type: :outgoing, private: true,
                   content: I18n.t('kz_signature.notes.signed', contract: request.name, hash: request.signed_sha256.to_s.first(16)))
    attach(note)
    return unless conversation.can_reply?

    attach(message(message_type: :outgoing, content: I18n.t('kz_signature.signed_message', contract: request.name)))
  end

  private

  def conversation
    request.conversation
  end

  def message(attributes)
    conversation.messages.new(attributes.merge(account: request.account, inbox: conversation.inbox))
  end

  def attach(message)
    message.attachments.new(account_id: request.account_id, file_type: :file,
                            file: { io: StringIO.new(pdf), filename: request.signed_pdf.filename.to_s, content_type: 'application/pdf' })
    message.save!
  end
end
