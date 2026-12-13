class Api::V1::Accounts::Conversations::QueueReturnsController < Api::V1::Accounts::Conversations::BaseController
  def create
    reason = params[:reason].to_s.strip
    if @conversation.assignee_id.present? && (reason.blank? || reason.length > ConversationReturn::REASON_MAX_LENGTH)
      return render_could_not_create_error(I18n.t('conversations.queue_return.invalid_reason'))
    end

    Conversations::ReturnToQueueService.new(conversation: @conversation, reason: reason.presence, returned_by: Current.user).perform
    head :ok
  end
end
