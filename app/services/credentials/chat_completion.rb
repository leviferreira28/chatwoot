# Asks an AI credential for a text: OpenAI, Groq and OpenAI-compatible services by their
# chat completions API, Anthropic by its messages API. Used by the AI features an account
# links in Settings › IA (AiFeatureSetting).
class Credentials::ChatCompletion
  TIMEOUT_SECONDS = 60
  MAX_TOKENS = 1500

  class Error < StandardError; end

  pattr_initialize [:credential!, :model!, :system!, :prompt!]

  def perform
    response = credential.provider == 'anthropic' ? ask_anthropic : ask_openai_style
    raise Error, failure(response) unless response.success?

    text = answer_text(response.parsed_response)
    raise Error, I18n.t('credentials.errors.empty_answer') if text.blank?

    text
  rescue HTTParty::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED => e
    raise Error, e.message
  end

  private

  def ask_openai_style
    HTTParty.post("#{credential.endpoint}/chat/completions",
                  headers: { 'Authorization' => "Bearer #{credential.api_key}", 'Content-Type' => 'application/json' },
                  body: { model: model, messages: [{ role: 'system', content: system }, { role: 'user', content: user_content }] }.to_json,
                  timeout: timeout_seconds)
  end

  def ask_anthropic
    HTTParty.post("#{credential.endpoint}/messages",
                  headers: { 'x-api-key' => credential.api_key, 'anthropic-version' => Credentials::Tester::ANTHROPIC_VERSION,
                             'Content-Type' => 'application/json' },
                  body: { model: model, max_tokens: max_tokens, system: system, messages: [{ role: 'user', content: user_content }] }.to_json,
                  timeout: timeout_seconds)
  end

  # How long the answer may take and how long it may be (a subclass may allow more)
  def timeout_seconds
    TIMEOUT_SECONDS
  end

  def max_tokens
    MAX_TOKENS
  end

  # What the user message carries: the prompt (a subclass may add images)
  def user_content
    prompt
  end

  def answer_text(body)
    credential.provider == 'anthropic' ? body.dig('content', 0, 'text') : body.dig('choices', 0, 'message', 'content')
  end

  def failure(response)
    body = response.parsed_response
    message = body.is_a?(Hash) ? body.dig('error', 'message') : nil
    "#{response.code}: #{message.presence || response.message}".truncate(200)
  end
end
