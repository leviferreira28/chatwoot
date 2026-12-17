# KzNet steps of changing a conversation's status: the close options (farewell message,
# survey) when an agent resolves it, and a human taking it over from the AI when reopening
module ConversationStatusKznetConcern
  extend ActiveSupport::Concern

  private

  def apply_close_options
    Conversations::CloseOptionsService.new(
      conversation: @conversation, user: Current.user,
      mode: params[:close_mode].presence || 'default', farewell_message: params[:farewell_message]
    ).perform
  end

  def handle_human_open
    @conversation.with_lock do
      @conversation.ai_assignee = nil
      @conversation.assignee = Current.user if Current.user.agent?
      @conversation.save!
    end
  end
end
