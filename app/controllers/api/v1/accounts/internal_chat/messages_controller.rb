class Api::V1::Accounts::InternalChat::MessagesController < Api::V1::Accounts::InternalChat::BaseController
  PAGE_SIZE = 50

  before_action :fetch_room

  def index
    messages = @room.messages.includes(:sender, :shared_conversation, files_attachments: :blob).order(id: :desc).limit(PAGE_SIZE)
    messages = messages.where(InternalChat::Message.arel_table[:id].lt(params[:before])) if params[:before].present?
    render json: { payload: messages.reverse.map(&:push_event_data) }
  end

  def create
    message = @room.messages.create!(
      account: Current.account,
      sender: Current.user,
      content: params[:content].presence,
      shared_conversation: shared_conversation,
      files: Array(params[:attachments])
    )
    @room.members.find_or_create_by!(user_id: Current.user.id).update!(last_read_at: message.created_at)
    InternalChat::Broadcaster.new(room: @room).message_created(message)
    render json: message.push_event_data
  end

  private

  def shared_conversation
    return if params[:shared_conversation_id].blank?

    Current.account.conversations.find_by!(display_id: params[:shared_conversation_id])
  end
end
