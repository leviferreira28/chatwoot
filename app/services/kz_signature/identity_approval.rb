# The team approves the identity the AI did not confirm (Contratos tab, who sent the contract or
# an administrator), after looking at the refused photos in the private note: the customer signs
# with the photos already sent, with no new ones, also after the attempts locked the contract.
# The approval goes to the contract's identity check (kept out of the signed PDF) and to a note.
class KzSignature::IdentityApproval
  class Error < StandardError; end

  pattr_initialize [:contract!, :user!]

  def perform
    raise Error, I18n.t('kz_signature.errors.approve_forbidden') unless contract.cancelable_by?(user)
    raise Error, I18n.t('kz_signature.errors.approve_nothing') unless approvable?

    check = contract.identity_check
    contract.update!(identity_check: check.merge('retake' => false, 'approved_by' => user.available_name, 'approved_at' => Time.current.iso8601))
    note
  end

  def approvable?
    contract.status == 'pending' && %w[mismatch locked].include?(KzSignature::IdentityGate.new(contract).state)
  end

  private

  def note
    conversation = contract.conversation
    conversation.messages.create!(account: contract.account, inbox: conversation.inbox, message_type: :outgoing, private: true,
                                  content: I18n.t('kz_signature.identity_check.approved', contract: contract.name, name: user.available_name))
  end
end
