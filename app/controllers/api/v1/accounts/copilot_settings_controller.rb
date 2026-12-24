# The account's copilot (reply suggestions and rewrite with AI). It lives in Chatwoot's
# OpenAI integration, so every Captain task of the account uses the same key. Agents
# read whether it is ready and whether suggestions appear by themselves; admins change
# the provider, key, address, model, that toggle and the extra instructions.
class Api::V1::Accounts::CopilotSettingsController < Api::V1::Accounts::BaseController
  ENGINE_KEYS = %w[provider api_base].freeze

  before_action :check_admin_authorization?, only: [:update, :destroy]
  before_action :fetch_hook

  def show
    render json: present_setting
  end

  def update
    @hook ||= Current.account.hooks.build(app_id: 'openai')
    settings = merged_settings
    return render_could_not_create_error(I18n.t('copilot_settings.key_required')) if engine_changed_without_key?(settings)

    @hook.assign_attributes(status: enabled? ? :enabled : :disabled, settings: settings)
    @hook.save!
    render json: present_setting
  end

  # Erases the provider and key (the account's OpenAI integration, shared by its Captain tasks)
  def destroy
    @hook&.destroy!
    head :ok
  end

  private

  def fetch_hook
    @hook = Current.account.hooks.find_by(app_id: 'openai')
  end

  def copilot_params
    params.require(:copilot_setting).permit(:enabled, :api_key, :auto_suggestions, :custom_prompt, :provider, :api_base, :model, :max_tokens)
  end

  def enabled?
    ActiveModel::Type::Boolean.new.cast(copilot_params.fetch(:enabled, true))
  end

  # A blank key keeps the saved one, since the form never shows it back
  def merged_settings
    settings = (@hook.settings || {}).dup
    settings['api_key'] = copilot_params[:api_key].strip if copilot_params[:api_key].present?
    settings['auto_suggestions'] = ActiveModel::Type::Boolean.new.cast(copilot_params[:auto_suggestions]) || false
    settings['custom_prompt'] = copilot_params[:custom_prompt].to_s.strip
    settings.merge(engine_settings(settings))
  end

  # Which AI answers: provider, address, model and reply size
  def engine_settings(settings)
    {
      'provider' => copilot_params[:provider].presence || settings['provider'] || 'openai',
      'api_base' => copilot_params[:api_base].to_s.strip,
      'model' => copilot_params[:model].to_s.strip,
      'max_tokens' => copilot_params[:max_tokens].presence&.to_i
    }
  end

  # A key belongs to one provider and address, so changing them asks for the new key
  def engine_changed_without_key?(settings)
    return false if copilot_params[:api_key].present? || @hook.new_record?

    saved = @hook.settings || {}
    ENGINE_KEYS.any? { |key| saved[key].to_s.presence != settings[key].to_s.presence && !default_provider_change?(key, saved, settings) }
  end

  # Old hooks have no provider saved, which means OpenAI
  def default_provider_change?(key, saved, settings)
    key == 'provider' && saved[key].blank? && settings[key] == 'openai'
  end

  def present_setting
    settings = @hook&.settings || {}
    payload = {
      configured: @hook.present? && @hook.enabled? && settings['api_key'].present?,
      enabled: @hook.nil? || @hook.enabled?,
      auto_suggestions: settings['auto_suggestions'] == true
    }
    return payload unless Current.account_user.administrator?

    payload.merge(admin_setting(settings))
  end

  # What only administrators see (never the key itself)
  def admin_setting(settings)
    {
      has_api_key: settings['api_key'].present?,
      custom_prompt: settings['custom_prompt'].to_s,
      provider: settings['provider'].presence || 'openai',
      api_base: settings['api_base'].to_s,
      model: settings['model'].to_s,
      max_tokens: settings['max_tokens']
    }
  end
end
