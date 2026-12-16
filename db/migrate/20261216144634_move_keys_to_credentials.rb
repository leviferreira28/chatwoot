# The keys saved before "Credenciais" existed move there: ElevenLabs (Super Admin settings)
# becomes the global ElevenLabs credential, and each account's Chatwoot OpenAI integration
# key is copied as one of the account's credentials, so the KzChat AI features can use it.
# The Chatwoot integration keeps its own copy, which it still reads.
class MoveKeysToCredentials < ActiveRecord::Migration[7.1]
  CHATWOOT_AI_NAME = 'Integração OpenAI do Chatwoot'.freeze
  HOOK_PROVIDERS = { 'openai' => 'openai', 'anthropic' => 'anthropic', 'groq' => 'groq' }.freeze

  def up
    move_elevenlabs
    copy_openai_integrations
  end

  def down; end

  private

  def move_elevenlabs
    key = InstallationConfig.find_by(name: 'ELEVENLABS_API_KEY')&.value
    return if key.blank? || Credential.global.exists?(provider: 'elevenlabs')

    Credential.create!(name: 'ElevenLabs', provider: 'elevenlabs', api_key: key,
                       voice_id: InstallationConfig.find_by(name: 'ELEVENLABS_VOICE_ID')&.value,
                       default_model: InstallationConfig.find_by(name: 'ELEVENLABS_MODEL_ID')&.value)
  end

  def copy_openai_integrations
    Integrations::Hook.where(app_id: 'openai').find_each do |hook|
      settings = hook.settings.to_h
      provider = hook_provider(settings)
      next if provider.nil? || settings['api_key'].blank? || Credential.exists?(account_id: hook.account_id, name: CHATWOOT_AI_NAME)

      Credential.create!(account_id: hook.account_id, name: CHATWOOT_AI_NAME, provider: provider, api_key: settings['api_key'],
                         base_url: settings['api_base'].presence, default_model: settings['model'].presence)
    end
  end

  # Other providers (Gemini, xAI, DeepSeek) go as OpenAI-compatible when the address is known
  def hook_provider(settings)
    HOOK_PROVIDERS[settings['provider'].presence || 'openai'] || (settings['api_base'].present? ? 'openai_compatible' : nil)
  end
end
