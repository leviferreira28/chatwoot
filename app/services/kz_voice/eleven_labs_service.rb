# Turns a short text into speech with ElevenLabs (the global ElevenLabs credential in Super
# Admin › Credenciais, with its voice ID), for the
# guided tour and other spoken texts. The same text is spoken the same way, so the audio is
# kept for a while instead of asked for again. Without the key, KzChat keeps the browser voice.
class KzVoice::ElevenLabsService
  API_URL = 'https://api.elevenlabs.io/v1/text-to-speech'.freeze
  DEFAULT_MODEL = 'eleven_multilingual_v2'.freeze
  MAX_TEXT_LENGTH = 1000
  CACHE_FOR = 30.days
  TIMEOUT_SECONDS = 20

  class Error < StandardError; end

  def self.credential
    Credential.global.where(provider: 'elevenlabs').order(:id).first
  end

  def self.configured?
    credential&.voice_id.present?
  end

  pattr_initialize :text

  def perform
    raise Error, I18n.t('kz_voice.not_configured') unless self.class.configured?
    raise Error, I18n.t('kz_voice.invalid_text') if text.blank? || text.length > MAX_TEXT_LENGTH

    Rails.cache.fetch(cache_key, expires_in: CACHE_FOR) { synthesize }
  end

  # Super Admin's "Testar voz": always asks ElevenLabs, so a fixed key or voice shows at once
  def test
    raise Error, I18n.t('kz_voice.not_configured') unless self.class.configured?

    synthesize
  end

  private

  def synthesize
    response = HTTParty.post(
      "#{API_URL}/#{voice_id}?output_format=mp3_44100_128",
      headers: { 'xi-api-key' => credential.api_key, 'Content-Type' => 'application/json',
                 'Accept' => 'audio/mpeg' },
      body: { text: text, model_id: model_id }.to_json, timeout: TIMEOUT_SECONDS
    )
    raise Error, I18n.t('kz_voice.failed', status: failure_reason(response)) unless response.success?

    response.body
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise Error, I18n.t('kz_voice.failed', status: e.class.name)
  end

  # ElevenLabs explains a refusal in detail.message (or detail as text); the HTTP code alone
  # doesn't say whether it was the key, the voice, the plan or the credits
  def failure_reason(response)
    detail = JSON.parse(response.body.to_s)['detail']
    message = detail.is_a?(Hash) ? detail['message'] : detail
    message.is_a?(String) && message.present? ? "#{response.code}: #{message.truncate(200)}" : response.code
  rescue JSON::ParserError
    response.code
  end

  def credential
    @credential ||= self.class.credential
  end

  def voice_id
    credential.voice_id
  end

  def model_id
    credential.default_model.presence || DEFAULT_MODEL
  end

  def cache_key
    "kz_voice:#{voice_id}:#{model_id}:#{Digest::SHA256.hexdigest(text)}"
  end
end
