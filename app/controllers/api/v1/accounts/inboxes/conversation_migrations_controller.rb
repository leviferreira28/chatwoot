# "Transferir atendimentos" on a channel card (Canais, administrators): every open and pending
# conversation of the inbox goes to another inbox of the same WhatsApp number, in the background
class Api::V1::Accounts::Inboxes::ConversationMigrationsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def create
    source = Current.account.inboxes.find(params[:inbox_id])
    target_id = params.require(:target_inbox_id).to_i
    target = source.migration_targets.find { |inbox| inbox.id == target_id }
    return render_could_not_create_error(I18n.t('inbox_migrations.errors.not_same_number')) if target.nil?

    count = source.conversations.where(status: %i[open pending]).count
    Inboxes::ConversationMigrationJob.perform_later(source, target, Current.user)
    render json: { count: count }
  end
end
