# The identity check's result for the team: a private note in the contract's conversation
# (Confere, Atenção, Não confere or Não verificado, with the reason), reminding that it is an
# automatic check to be confirmed by looking at the document and the selfie. A mismatch that
# holds the signature brings the refused photos, marked CONFIDENCIAL, so the team can approve the
# identity in the Contratos tab when the AI got it wrong.
class KzSignature::IdentityCheckNote
  # photos: { kind => { image: } } marked by kzsign (KzSignature::Photos#marked)
  pattr_initialize :request, :result, [{ photos: {} }]

  def perform
    conversation = request.conversation
    note = conversation.messages.new(account: request.account, inbox: conversation.inbox, message_type: :outgoing, private: true,
                                     content: content)
    photos.each do |kind, photo|
      note.attachments.new(account_id: request.account_id, file_type: :image,
                           file: { io: StringIO.new(photo[:image]), filename: "#{kind}.jpg", content_type: 'image/jpeg' })
    end
    note.save!
    note
  end

  private

  def content
    text = I18n.t('kz_signature.identity_check.note',
                  contract: request.name, signer: request.signer_name, checks: check_lines,
                  result: I18n.t("kz_signature.identity_check.results.#{result['result']}"), reason: result['reason'].presence || '-')
    text = "#{text}\n\n#{I18n.t('kz_signature.identity_check.locked', count: KzSignature::IdentityGate::MAX_FAILURES)}" if result['locked']
    photos.any? ? "#{text}\n\n#{photos_hint}" : text
  end

  # How the team approves with the refused photos, and when they are removed
  def photos_hint
    days = KzSignatureSetting.for(request.account).refused_photos_days
    "#{I18n.t('kz_signature.identity_check.approve_hint')}\n#{I18n.t('kz_signature.identity_check.retention', days: days)}"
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
