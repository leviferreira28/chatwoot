# Relatórios › Auditoria › Configurar (administrators): on or off, the AI credential and model,
# the sample per attendant, the minimum of replies, who is left out, the report recipients and
# the company's own rules. The audit prompt itself is the system's.
class Api::V1::Accounts::QualityAudit::SettingsController < Api::V1::Accounts::BaseController
  include QualityAuditFeature

  before_action :check_admin_authorization?

  def show
    render json: present(QualityAuditSetting.for(Current.account))
  end

  def update
    setting = QualityAuditSetting.for(Current.account)
    setting.update!(setting_params)
    render json: present(setting)
  end

  private

  def setting_params
    permitted = params.permit(:enabled, :credential_id, :ai_model, :sample_size, :min_replies, :recipients, :company_rules,
                              excluded_user_ids: [])
    permitted[:excluded_user_ids] = Current.account.users.where(id: permitted[:excluded_user_ids]).ids if permitted.key?(:excluded_user_ids)
    permitted
  end

  def present(setting)
    setting.as_json(only: %i[enabled credential_id ai_model sample_size min_replies excluded_user_ids recipients company_rules])
           .merge(default_model: setting.credential&.default_model)
  end
end
