# Whether the AI identity check holds the signature, on a model with "Bloquear se a IA não
# confirmar" on: while the check of the photos sent runs ("checking"), and when the AI says
# the face, name or CPF do not match ("mismatch": the customer takes the photos again). After
# MAX_FAILURES mismatches the contract stays "locked" and the team is told. A check that
# fails (AI out) or says "attention" lets the customer sign, the team warned; a check that
# doesn't come in FAIL_OPEN_AFTER lets the customer go on too, so no one gets stuck.
class KzSignature::IdentityGate
  MAX_FAILURES = 3
  FAIL_OPEN_AFTER = 3.minutes
  HOLDING = %w[checking mismatch locked].freeze

  pattr_initialize :request

  def required?
    settings = request.settings
    (settings['document_photo'] && settings['ai_check'] && settings['ai_block'] &&
      request.account.kz_signature_setting&.ai_credential.present?) || false
  end

  # none, checking, ok, mismatch or locked (mismatch also while the new photos are taken); the
  # team's approval of the photos refused lets the customer sign with them
  def state
    return 'none' unless required?
    return 'ok' if approved?
    return 'locked' if locked?
    return 'mismatch' if retaking?
    return 'none' unless photos.complete?

    checked_state
  end

  def holding?
    HOLDING.include?(state)
  end

  def locked?
    request.identity_check['failures'].to_i >= MAX_FAILURES
  end

  def approved?
    request.identity_check['approved_at'].present?
  end

  private

  # After a mismatch the photos are taken again, all of them
  def retaking?
    request.identity_check['retake'] && !photos.complete?
  end

  def checked_state
    check = request.identity_check
    return waited_too_long? ? 'ok' : 'checking' if check['photos'] != photos.fingerprint

    check['result'] == 'mismatch' ? 'mismatch' : 'ok'
  end

  def waited_too_long?
    last = request.events.reverse.find { |event| event['event'].to_s.start_with?('photo_') }
    last.present? && Time.zone.parse(last['at'].to_s) < FAIL_OPEN_AFTER.ago
  end

  def photos
    @photos ||= KzSignature::Photos.new(request)
  end
end
