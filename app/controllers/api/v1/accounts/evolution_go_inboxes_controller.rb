# Creates unofficial WhatsApp inboxes (QR code). The session is connected afterwards from
# the inbox settings.
class Api::V1::Accounts::EvolutionGoInboxesController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def create
    inbox = EvolutionGo::InboxCreationService.new(account: Current.account, name: params.require(:name)).perform
    render json: { id: inbox.id }
  rescue EvolutionGo::Client::Error => e
    render json: { message: e.message }, status: :unprocessable_entity
  end
end
