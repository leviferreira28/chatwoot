class Api::V1::Accounts::Conversations::QueueReturnsController < Api::V1::Accounts::Conversations::BaseController
  def create
    Conversations::ReturnToQueueService.new(conversation: @conversation).perform
    head :ok
  end
end
