class Api::V1::Accounts::Conversations::HoldsController < Api::V1::Accounts::Conversations::BaseController
  def create
    reason = params.require(:reason).to_s.strip
    if reason.blank? || reason.length > ConversationHold::REASON_MAX_LENGTH
      return render_could_not_create_error(I18n.t('conversations.hold.invalid_reason'))
    end
    return render_could_not_create_error(I18n.t('conversations.hold.not_open')) unless @conversation.open? && @conversation.assignee_id.present?

    @conversation.put_on_hold!(reason: reason, user: Current.user)
    # The agent has a free slot now, so waiting conversations can be distributed to them
    AutoAssignment::AssignmentJob.enqueue_for_inbox(@conversation.inbox_id)
    head :ok
  end

  def destroy
    @conversation.release_hold!
    head :ok
  end
end
