# The AI provider the account picked for its copilot (reply suggestions, rewrite, summary,
# ask AI). It lives in the settings of the account's OpenAI hook. OpenAI with its official
# address and the routed model keeps Chatwoot's stock path; any other provider, address or
# model goes through this engine.
class Llm::CopilotEngine
  # ruby_llm: provider used to talk to it; base: address when the account leaves it blank
  PROVIDERS = {
    'openai' => { ruby_llm: :openai, base: 'https://api.openai.com/v1', model: 'gpt-4o-mini' },
    'anthropic' => { ruby_llm: :anthropic, base: 'https://api.anthropic.com', model: 'claude-haiku-4-5' },
    'gemini' => { ruby_llm: :gemini, base: 'https://generativelanguage.googleapis.com/v1beta', model: 'gemini-2.5-flash' },
    'xai' => { ruby_llm: :openai, base: 'https://api.x.ai/v1', model: 'grok-3-mini' },
    'groq' => { ruby_llm: :openai, base: 'https://api.groq.com/openai/v1', model: 'llama-3.3-70b-versatile' },
    'deepseek' => { ruby_llm: :openai, base: 'https://api.deepseek.com/v1', model: 'deepseek-chat' }
  }.freeze
  # Anthropic requires an answer size; the others use the provider's own limit
  ANTHROPIC_DEFAULT_MAX_TOKENS = 4096
  KEY_CHECK_TIMEOUT = 5

  attr_reader :provider, :api_key

  def self.from_settings(settings)
    settings = settings.to_h
    return if settings['api_key'].blank?

    new(settings)
  end

  # The key is checked against the provider when an administrator saves it
  def self.valid_key?(settings)
    engine = from_settings(settings)
    return false unless engine
    return Integrations::Openai::KeyValidator.valid?(engine.api_key) if engine.stock_openai?

    engine.key_accepted?
  end

  def initialize(settings)
    @provider = PROVIDERS.key?(settings['provider']) ? settings['provider'] : 'openai'
    @api_key = settings['api_key']
    @custom_base = settings['api_base'].to_s.strip.chomp('/').presence
    @custom_model = settings['model'].to_s.strip.presence
    @max_tokens = settings['max_tokens'].presence&.to_i
  end

  # Plain OpenAI keeps Chatwoot's routed models and the Responses API
  def stock_openai?
    provider == 'openai' && @custom_base.nil? && @custom_model.nil? && @max_tokens.nil?
  end

  def model
    @custom_model || PROVIDERS.dig(provider, :model)
  end

  def api_base
    @custom_base || PROVIDERS.dig(provider, :base)
  end

  def max_tokens
    @max_tokens || (ANTHROPIC_DEFAULT_MAX_TOKENS if provider == 'anthropic')
  end

  def chat_options
    { model: model, provider: ruby_llm_provider, assume_model_exists: true }
  end

  def with_context
    Llm::Config.initialize!
    context = RubyLLM.context do |config|
      config.public_send("#{ruby_llm_provider}_api_key=", api_key)
      config.public_send("#{ruby_llm_provider}_api_base=", api_base)
    end
    yield context
  end

  def key_accepted?
    response = key_check_connection.get(models_url) { |request| request.headers.update(auth_headers) }
    rejected_statuses = provider == 'gemini' ? [400, 401, 403] : [401, 403]
    rejected_statuses.exclude?(response.status)
  rescue Faraday::Error => e
    # A provider that can't be reached now shouldn't block saving the key
    Rails.logger.warn("[copilot-engine] #{provider} key check failed: #{e.class}")
    true
  end

  private

  def ruby_llm_provider
    PROVIDERS.dig(provider, :ruby_llm)
  end

  def models_url
    provider == 'anthropic' ? "#{api_base}/v1/models" : "#{api_base}/models"
  end

  def auth_headers
    case provider
    when 'anthropic' then { 'x-api-key' => api_key, 'anthropic-version' => '2023-06-01' }
    when 'gemini' then { 'x-goog-api-key' => api_key }
    else { 'Authorization' => "Bearer #{api_key}" }
    end
  end

  def key_check_connection
    Faraday.new do |faraday|
      faraday.options.timeout = KEY_CHECK_TIMEOUT
      faraday.options.open_timeout = KEY_CHECK_TIMEOUT
    end
  end
end
