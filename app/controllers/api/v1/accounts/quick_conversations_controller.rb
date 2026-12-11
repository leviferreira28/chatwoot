# Starts a conversation from a phone number typed by the agent
class Api::V1::Accounts::QuickConversationsController < Api::V1::Accounts::BaseController
  def create
    inbox = Current.account.inboxes.find(params.require(:inbox_id))
    conversation = ConversationTools::QuickStartService.new(
      account: Current.account, inbox: inbox, user: Current.user, phone: params.require(:phone_number), name: params[:name],
      resolved: ActiveModel::Type::Boolean.new.cast(params[:resolved]) || false
    ).perform
    render json: { id: conversation.display_id }
  rescue ConversationTools::TakenError => e
    render json: taken_payload(e), status: :conflict
  end

  private

  def taken_payload(error)
    assignee = error.conversation.assignee
    { error: error.message, conversation_id: error.conversation.display_id, assignee: { id: assignee.id, name: assignee.available_name } }
  end
end
