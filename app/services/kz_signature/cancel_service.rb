# Cancels a contract still waiting for the customer, from the "Contratos" tab: a KzSign link
# stops working at once (the reason goes to its audit trail); a ZapSign document is deleted
# there first, so its link stops too. Only who sent it and administrators may cancel. A note
# records who canceled and why; the customer is told only when the sender asks.
class KzSignature::CancelService
  class Error < StandardError; end

  pattr_initialize [:contract!, :user!, :reason!, { notify_customer: false }]

  def perform
    raise Error, I18n.t('kz_signature.errors.cancel_denied') unless contract.cancelable_by?(user)
    raise Error, I18n.t('kz_signature.errors.cancel_reason') if reason.to_s.strip.blank?

    contract.is_a?(ZapsignDocument) ? cancel_zapsign : cancel_kz_signature
    note
    tell_customer if notify_customer
    contract
  end

  private

  def cancel_kz_signature
    contract.update!(status: 'canceled')
    contract.record_event!('canceled', nil, 'by' => user.available_name, 'reason' => clean_reason)
  end

  def cancel_zapsign
    client = Zapsign::Client.for(contract.account)
    raise Error, I18n.t('zapsign.errors.no_credential') if client.nil?

    client.delete_document(contract.doc_token)
    contract.update!(status: 'canceled')
  rescue Zapsign::Client::Error => e
    raise Error, I18n.t('zapsign.errors.api', error: e.message)
  end

  def clean_reason
    reason.to_s.strip.first(500)
  end

  def provider
    contract.is_a?(ZapsignDocument) ? 'ZapSign' : 'KzSign'
  end

  def conversation
    contract.conversation
  end

  def note
    conversation.messages.create!(account: contract.account, inbox: conversation.inbox, message_type: :activity,
                                  content: I18n.t('kz_signature.notes.canceled', contract: contract.name, by: user.available_name,
                                                                                provider: provider, reason: clean_reason))
  end

  def tell_customer
    return unless conversation.can_reply?

    conversation.messages.create!(account: contract.account, inbox: conversation.inbox, message_type: :outgoing, sender: user,
                                  content: I18n.t('kz_signature.canceled_message', contract: contract.name))
  end
end
