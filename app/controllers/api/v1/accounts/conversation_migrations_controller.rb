# Moves the selected conversations (conversation list or Monitoramento, administrators) to
# another inbox of their WhatsApp number; the ones that cannot go are counted as skipped
class Api::V1::Accounts::ConversationMigrationsController < Api::V1::Accounts::BaseController
  MAX_CONVERSATIONS = 100

  before_action :check_admin_authorization?

  def create
    ids = Array(params.require(:conversation_ids))
    return render_could_not_create_error(I18n.t('inbox_migrations.errors.too_many', max: MAX_CONVERSATIONS)) if ids.size > MAX_CONVERSATIONS

    target = Current.account.inboxes.find(params.require(:target_inbox_id))
    conversations = Current.account.conversations.where(display_id: ids).includes(:inbox)
    render json: Inboxes::ConversationMigrationService.new(conversations: conversations, target_inbox: target, user: Current.user).perform
  end
end
