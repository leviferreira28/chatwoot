# "IA" (administrators): which credential and model each AI feature of the account uses.
# A feature without one stays off.
class Api::V1::Accounts::AiFeatureSettingsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :validate_feature, only: [:update, :destroy]

  def index
    settings = Current.account.ai_feature_settings.index_by(&:feature)
    render json: {
      payload: AiFeatureSetting::FEATURES.map do |feature|
        { feature: feature, credential_id: settings[feature]&.credential_id, model: settings[feature]&.model,
          instructions: settings[feature]&.instructions, disabled_tools: settings[feature]&.disabled_tools || [] }
      end
    }
  end

  def update
    setting = Current.account.ai_feature_settings.find_or_initialize_by(feature: params[:id])
    attributes = params.require(:ai_feature_setting).permit(:credential_id, :model, :instructions, disabled_tools: [])
    disabled = attributes.delete(:disabled_tools)
    attributes[:settings] = setting.settings.merge('disabled_tools' => disabled) unless disabled.nil?
    setting.update!(attributes)
    render json: { feature: setting.feature, credential_id: setting.credential_id, model: setting.model,
                   instructions: setting.instructions, disabled_tools: setting.disabled_tools }
  end

  def destroy
    Current.account.ai_feature_settings.where(feature: params[:id]).destroy_all
    head :ok
  end

  private

  def validate_feature
    return if AiFeatureSetting::FEATURES.include?(params[:id])

    render_could_not_create_error(I18n.t('credentials.errors.unknown_feature'))
  end
end
