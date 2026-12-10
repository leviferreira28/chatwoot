class Api::V1::Accounts::Conversations::ScheduledMessagesController < Api::V1::Accounts::Conversations::BaseController
  def index
    @scheduled_messages = @conversation.scheduled_messages.includes(:user).order(:send_at).limit(100)
    render json: @scheduled_messages.map { |scheduled| present(scheduled) }
  end

  def create
    scheduled = @conversation.scheduled_messages.create!(
      account: Current.account, user: Current.user, content: params.require(:content), send_at: params.require(:send_at)
    )
    render json: present(scheduled)
  end

  # Only a message that has not gone out yet can be cancelled
  def destroy
    scheduled = @conversation.scheduled_messages.pending.find(params[:id])
    scheduled.update!(status: :cancelled)
    head :ok
  end

  private

  def present(scheduled)
    scheduled.slice(:id, :content, :send_at, :status, :error, :message_id).merge(user: { id: scheduled.user_id, name: scheduled.user.name })
  end
end
