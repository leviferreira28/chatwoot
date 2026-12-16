# Message to many conversations in progress at once, from the conversation list: preview
# how many it reaches, then send
class Api::V1::Accounts::BulkMessagesController < Api::V1::Accounts::BaseController
  CONTENT_MAX_LENGTH = 4096

  def preview
    render json: service.preview
  end

  def create
    content = params.require(:content).to_s.strip
    if content.blank? || content.length > CONTENT_MAX_LENGTH
      return render_could_not_create_error(I18n.t('conversations.bulk_message.invalid_content'))
    end

    render json: { queued: service.perform(content) }
  end

  private

  def service
    ConversationTools::BulkMessageService.new(account: Current.account, user: Current.user, filters: filter_params)
  end

  def filter_params
    params.fetch(:filters, {}).permit(:assignee, :folder_id, :team_id, :inbox_id, :callback, :hold, ids: [])
  end
end
