# Asks the copilot about one message of the conversation
class Api::V1::Accounts::Conversations::AskAiController < Api::V1::Accounts::Conversations::BaseController
  def create
    authorize(:'captain/tasks', :reply_suggestion?)
    result = Captain::AskAboutMessageService.new(
      account: Current.account, conversation_display_id: @conversation.display_id,
      message: @conversation.messages.find(params.require(:message_id)), question: params.require(:question)
    ).perform
    return render json: { error: result[:error] }, status: :unprocessable_content if result[:error]

    render json: { message: result[:message] }
  end
end
