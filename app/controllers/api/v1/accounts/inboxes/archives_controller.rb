# "Arquivar caixa" / "Restaurar" (administrators): see Inboxes::ArchiveService
class Api::V1::Accounts::Inboxes::ArchivesController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  rescue_from WhatsappQr::Error do |error|
    render json: { error: error.message }, status: :unprocessable_entity
  end

  def update
    inbox = Current.account.inboxes.find(params[:inbox_id])
    archived = ActiveModel::Type::Boolean.new.cast(params.require(:archived))
    Inboxes::ArchiveService.new(inbox: inbox, archived: archived).perform
    render json: { inbox_id: inbox.id, archived_at: inbox.archived_at&.to_i, inactive_at: inbox.inactive_at&.to_i }
  end
end
