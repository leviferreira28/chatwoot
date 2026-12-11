# Finds text in the messages of one conversation, like ZPRO's search in the chat: the
# latest matches first, so the agent can jump to them.
class Api::V1::Accounts::Conversations::MessageSearchesController < Api::V1::Accounts::Conversations::BaseController
  MIN_QUERY_LENGTH = 2
  RESULT_LIMIT = 50
  PREVIEW_LENGTH = 160

  def show
    query = params[:q].to_s.strip
    if query.length < MIN_QUERY_LENGTH
      return render_could_not_create_error(I18n.t('errors.conversation_tools.search_too_short', min: MIN_QUERY_LENGTH))
    end

    render json: { payload: matching_messages(query).map { |message| present(message) } }
  end

  private

  def matching_messages(query)
    content_matches = Message.arel_table[:content].matches("%#{Message.sanitize_sql_like(query)}%")
    messages = @conversation.messages.where(message_type: %i[incoming outgoing]).where(content_matches)
    messages.reorder(created_at: :desc).limit(RESULT_LIMIT).includes(:sender)
  end

  def present(message)
    {
      id: message.id, content: message.content.to_s.truncate(PREVIEW_LENGTH), created_at: message.created_at.to_i,
      message_type: message.message_type, private: message.private, sender_name: message.sender.try(:available_name) || message.sender.try(:name)
    }
  end
end
