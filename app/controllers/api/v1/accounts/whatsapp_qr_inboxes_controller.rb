# Creates unofficial WhatsApp inboxes (QR code) on the chosen engine. The session is
# connected afterwards with the QR code.
class Api::V1::Accounts::WhatsappQrInboxesController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def create
    provider = params.require(:provider)
    raise ActionController::BadRequest, 'unknown provider' unless WhatsappQrServer::PROVIDERS.include?(provider)

    inbox = WhatsappQr::InboxCreationService.new(account: Current.account, name: params.require(:name), provider: provider).perform
    render json: { id: inbox.id }
  rescue WhatsappQr::Error => e
    render json: { message: e.message }, status: :unprocessable_entity
  end
end
