# "Inativar canal" / "Reativar canal" in the inbox settings (administrators)
class Api::V1::Accounts::Inboxes::ActivationsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  rescue_from WhatsappQr::Error do |error|
    render json: { error: error.message }, status: :unprocessable_entity
  end

  def update
    inbox = Current.account.inboxes.find(params[:inbox_id])
    active = ActiveModel::Type::Boolean.new.cast(params.require(:active))
    Inboxes::ActivationService.new(inbox: inbox, active: active).perform
    render json: { inbox_id: inbox.id, inactive_at: inbox.inactive_at&.to_i, whatsapp_qr_status: inbox.whatsapp_qr_connection&.status }
  end
end
