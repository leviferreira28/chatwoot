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

  def setting_attributes(setting)
    attributes = params.require(:ai_feature_setting).permit(:credential_id, :model, :instructions, :assistant_name,
                                                             disabled_tools: [], media_types: [])
    extra = { 'disabled_tools' => attributes.delete(:disabled_tools), 'assistant_name' => attributes.delete(:assistant_name),
              'media_types' => attributes.delete(:media_types) }.compact
    attributes[:settings] = setting.settings.merge(extra) if extra.any?
    attributes
  end

  def present(feature, setting)
    { feature: feature, credential_id: setting&.credential_id, model: setting&.model, instructions: setting&.instructions,
      disabled_tools: setting&.disabled_tools || [], assistant_name: setting&.assistant_name,
      media_types: setting&.media_types || AiFeatureSetting::MEDIA_TYPES }
  end

  def validate_feature
    return if AiFeatureSetting::FEATURES.include?(params[:id])

    render_could_not_create_error(I18n.t('credentials.errors.unknown_feature'))
  end
end
