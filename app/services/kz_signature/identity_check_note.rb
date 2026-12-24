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
    text = I18n.t('kz_signature.identity_check.note',
                  contract: request.name, signer: request.signer_name, checks: check_lines,
                  result: I18n.t("kz_signature.identity_check.results.#{result['result']}"), reason: result['reason'].presence || '-')
    result['locked'] ? "#{text}\n\n#{I18n.t('kz_signature.identity_check.locked', count: KzSignature::IdentityGate::MAX_FAILURES)}" : text
  end

  # One line per check the AI answered: "Rosto (selfie x documento): confere"
  def check_lines
    lines = result['checks'].to_h.map do |check, answer|
      word = I18n.t("kz_signature.identity_check.answers.#{answer}", default: answer.to_s.tr('_', ' '))
      "#{I18n.t("kz_signature.identity_check.checks.#{check}")}: #{word}"
    end
    lines.any? ? "#{lines.join("\n")}\n" : ''
  end
end
