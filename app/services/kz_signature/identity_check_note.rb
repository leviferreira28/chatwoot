# The identity check's result for the team: a private note in the contract's conversation
# (Confere, Atenção, Não confere or Não verificado, with the reason), reminding that it is an
# automatic check to be confirmed by looking at the document and the selfie.
class KzSignature::IdentityCheckNote
  pattr_initialize :request, :result

  def perform
    conversation = request.conversation
    conversation.messages.create!(account: request.account, inbox: conversation.inbox, message_type: :outgoing, private: true,
                                  content: content)
  end

  private

  def content
    I18n.t('kz_signature.identity_check.note',
           contract: request.name, signer: request.signer_name,
           result: I18n.t("kz_signature.identity_check.results.#{result['result']}"), reason: result['reason'].presence || '-')
  end
end
