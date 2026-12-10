class Api::V1::Accounts::Conversations::ForwardsController < Api::V1::Accounts::Conversations::BaseController
  def create
    inbox = params[:inbox_id].present? ? Current.account.inboxes.find(params[:inbox_id]) : @conversation.inbox
    targets = ConversationTools::ForwardService.new(
      conversation: @conversation, user: Current.user, inbox: inbox,
      message_ids: params.require(:message_ids), contact_ids: params.require(:contact_ids)
    ).perform
    render json: { conversation_ids: targets.map(&:display_id) }
  end
end
