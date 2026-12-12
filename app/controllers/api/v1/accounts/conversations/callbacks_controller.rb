# Flags the conversation as owing the customer a return, with what to return about, and
# clears it once done. Both are recorded in the conversation.
class Api::V1::Accounts::Conversations::CallbacksController < Api::V1::Accounts::Conversations::BaseController
  def create
    note = params.require(:note).to_s.strip
    if note.blank? || note.length > ConversationCallback::NOTE_MAX_LENGTH
      return render_could_not_create_error(I18n.t('conversations.callback.invalid_note'))
    end

    @conversation.flag_callback!(note: note, user: Current.user)
    record_activity(I18n.t('conversations.callback.flagged', agent: Current.user.available_name, note: note))
    head :ok
  end

  def destroy
    if @conversation.callback_pending?
      @conversation.clear_callback!
      record_activity(I18n.t('conversations.callback.cleared', agent: Current.user.available_name))
    end
    head :ok
  end

  private

  def record_activity(content)
    @conversation.messages.create!(account_id: @conversation.account_id, inbox_id: @conversation.inbox_id, message_type: :activity, content: content)
  end
end
