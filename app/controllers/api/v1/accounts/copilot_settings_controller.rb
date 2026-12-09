# The account's copilot (reply suggestions and rewrite with AI). It lives in Chatwoot's
# OpenAI integration, so every Captain task of the account uses the same key. Agents
# read whether it is ready and whether suggestions appear by themselves; admins change
# the key, that toggle and the extra instructions for the suggestions.
class Api::V1::Accounts::CopilotSettingsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?, only: [:update]
  before_action :fetch_hook

  def show
    render json: present_setting
  end

  def update
    @hook ||= Current.account.hooks.build(app_id: 'openai')
    @hook.assign_attributes(status: enabled? ? :enabled : :disabled, settings: merged_settings)
    @hook.save!
    render json: present_setting
  end

  private

  def fetch_hook
    @hook = Current.account.hooks.find_by(app_id: 'openai')
  end

  def copilot_params
    params.require(:copilot_setting).permit(:enabled, :api_key, :auto_suggestions, :custom_prompt)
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
    settings
  end

  def present_setting
    settings = @hook&.settings || {}
    payload = {
      configured: @hook.present? && @hook.enabled? && settings['api_key'].present?,
      enabled: @hook.nil? || @hook.enabled?,
      auto_suggestions: settings['auto_suggestions'] == true
    }
    return payload unless Current.account_user.administrator?

    payload.merge(has_api_key: settings['api_key'].present?, custom_prompt: settings['custom_prompt'].to_s)
  end
end
