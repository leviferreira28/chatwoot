# "Devolver": puts the conversation back in the queue, with a reason when it had an agent.
# Agents in a permission group without "Devolver" can't.
class Api::V1::Accounts::Conversations::QueueReturnsController < Api::V1::Accounts::Conversations::BaseController
  before_action :ensure_allowed

  def create
    reason = params[:reason].to_s.strip
    if @conversation.assignee_id.present? && (reason.blank? || reason.length > ConversationReturn::REASON_MAX_LENGTH)
      return render_could_not_create_error(I18n.t('conversations.queue_return.invalid_reason'))
    end

    Conversations::ReturnToQueueService.new(conversation: @conversation, reason: reason.presence, returned_by: Current.user).perform
    head :ok
  end

  private

  def ensure_allowed
    return if Current.account_user.kz_allowed?('return_to_queue')

    render json: { error: I18n.t('conversations.queue_return.not_allowed') }, status: :forbidden
  end
end
