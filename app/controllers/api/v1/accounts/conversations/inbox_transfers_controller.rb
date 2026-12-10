class Api::V1::Accounts::Conversations::InboxTransfersController < Api::V1::Accounts::Conversations::BaseController
  def create
    inbox = Current.account.inboxes.find(params.require(:inbox_id))
    ConversationTools::InboxTransferService.new(conversation: @conversation, inbox: inbox, user: Current.user).perform
    head :ok
  end
end
