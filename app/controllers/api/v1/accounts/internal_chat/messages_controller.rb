class Api::V1::Accounts::InternalChat::MessagesController < Api::V1::Accounts::InternalChat::BaseController
  PAGE_SIZE = 50
  SEARCH_MIN_LENGTH = 2

  before_action :fetch_room
  before_action :fetch_message, only: [:update, :destroy, :react]
  before_action :ensure_sender, only: [:update, :destroy]

  # The latest page, an older page (before) or the messages matching a search (q)
  def index
    messages = @room.messages.includes(:sender, :shared_conversation, reply_to: :sender, files_attachments: :blob).order(id: :desc).limit(PAGE_SIZE)
    messages = messages.where(InternalChat::Message.arel_table[:id].lt(params[:before])) if params[:before].present?
    messages = search(messages) if params[:q].present?
    render json: { payload: messages.reverse.map(&:push_event_data) }
  end

  def create
    message = @room.messages.create!(
      account: Current.account,
      sender: Current.user,
      content: params[:content].presence,
      shared_conversation: shared_conversation,
      reply_to: reply_to,
      mentioned_user_ids: mentioned_user_ids,
      files: Array(params[:attachments])
    )
    @room.members.find_or_create_by!(user_id: Current.user.id).update!(last_read_at: message.created_at)
    InternalChat::Broadcaster.new(room: @room).message_created(message)
    render json: message.push_event_data
  end

  def update
    @message.edit!(params.require(:content))
    respond_with_update
  end

  def destroy
    @message.soft_delete!
    respond_with_update
  end

  def react
    emoji = params.require(:emoji).to_s
    return render_could_not_create_error(I18n.t('internal_chat.errors.invalid_reaction')) if emoji.length > InternalChat::Message::MAX_REACTION_LENGTH

    @message.toggle_reaction!(Current.user, emoji)
    respond_with_update
  end

  private

  def fetch_message
    @message = @room.messages.find(params[:id])
  end

  def ensure_sender
    return if @message.sender_id == Current.user.id && !@message.deleted?

    render json: { error: I18n.t('internal_chat.errors.not_yours') }, status: :forbidden
  end

  def respond_with_update
    InternalChat::Broadcaster.new(room: @room).message_updated(@message)
    render json: @message.push_event_data
  end

  def search(messages)
    term = params[:q].to_s.strip
    return messages.none if term.length < SEARCH_MIN_LENGTH

    messages.where(deleted_at: nil).where(InternalChat::Message.arel_table[:content].matches("%#{InternalChat::Message.sanitize_sql_like(term)}%"))
  end

  def shared_conversation
    return if params[:shared_conversation_id].blank?

    Current.account.conversations.find_by!(display_id: params[:shared_conversation_id])
  end

  def reply_to
    return if params[:reply_to_id].blank?

    @room.messages.find(params[:reply_to_id])
  end

  # Only colleagues who can see the room are notified
  def mentioned_user_ids
    ids = Array(params[:mentioned_user_ids]).map(&:to_i)
    return [] if ids.empty?

    @room.audience.where(id: ids).pluck(:id)
  end
end
