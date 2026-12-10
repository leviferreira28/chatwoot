# Signed, short-lived token carried through the engine license registration, so the
# callback only finishes activations a super admin started from the dashboard
class WhatsappQr::LicenseState
  PURPOSE = :whatsapp_qr_license
  EXPIRES_IN = 1.hour

  def self.generate(provider:, account_id:)
    verifier.generate({ 'provider' => provider, 'account_id' => account_id.to_i }, purpose: PURPOSE, expires_in: EXPIRES_IN)
  end

  # The provider and account of a valid state, or nil
  def self.read(state)
    verifier.verified(state.to_s, purpose: PURPOSE)
  end

  # URL-safe, because the token travels in the path of the callback address: the licensing
  # server appends ?code= to it
  def self.verifier
    ActiveSupport::MessageVerifier.new(Rails.application.key_generator.generate_key(PURPOSE.to_s), url_safe: true)
  end
end
