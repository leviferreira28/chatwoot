# "IA" (administrators): which credential and model each AI feature of the account uses.
# A feature without one stays off.
class Api::V1::Accounts::AiFeatureSettingsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :validate_feature, only: [:update, :destroy]

  def index
    settings = Current.account.ai_feature_settings.index_by(&:feature)
    render json: {
      payload: AiFeatureSetting::FEATURES.map { |feature| present(feature, settings[feature]) }
    }
  end

  def update
    setting = Current.account.ai_feature_settings.find_or_initialize_by(feature: params[:id])
    setting.update!(setting_attributes(setting))
    render json: present(setting.feature, setting)
  end

  def destroy
    Current.account.ai_feature_settings.where(feature: params[:id]).destroy_all
    head :ok
  end

  private

  # A save also clears the last failure the card was showing
  def setting_attributes(setting)
    attributes = params.require(:ai_feature_setting)
                       .permit(:credential_id, :model, :instructions, :assistant_name, :fallback_credential_id, :fallback_model,
                               disabled_tools: [], media_types: [])
    attributes[:settings] = setting.settings.except('last_failure').merge(settings_of(attributes))
    attributes
  end

  def settings_of(attributes)
    extra = { 'disabled_tools' => attributes.delete(:disabled_tools), 'assistant_name' => attributes.delete(:assistant_name),
              'media_types' => attributes.delete(:media_types) }.compact
    fallback = fallback_of(attributes.delete(:fallback_credential_id), attributes.delete(:fallback_model))
    extra['fallback'] = fallback unless fallback.nil?
    extra
  end

  # The reserve credential and model; an empty credential removes the reserve, a missing one keeps it
  def fallback_of(credential_id, model)
    return if credential_id.nil?
    return {} if credential_id.blank?

    { 'credential_id' => credential_id.to_i, 'model' => model.to_s.strip }
  end

  def present(feature, setting)
    return { feature: feature, disabled_tools: [], media_types: AiFeatureSetting::MEDIA_TYPES } if setting.nil?

    { feature: feature, credential_id: setting.credential_id, model: setting.model, instructions: setting.instructions,
      disabled_tools: setting.disabled_tools, assistant_name: setting.assistant_name, media_types: setting.media_types,
      fallback_credential_id: setting.settings.dig('fallback', 'credential_id'), fallback_model: setting.settings.dig('fallback', 'model'),
      last_failure: setting.settings['last_failure'] }
  end

  def validate_feature
    return if AiFeatureSetting::FEATURES.include?(params[:id])

    render_could_not_create_error(I18n.t('credentials.errors.unknown_feature'))
  end
end
