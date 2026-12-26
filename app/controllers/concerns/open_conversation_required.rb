# The conversation panel's integrations (HubSoft, the network, contracts) only act on an open
# attendance: a resolved one is for reading until it is reopened.
module OpenConversationRequired
  private

  def ensure_open_conversation
    return unless @conversation&.resolved?

    render_could_not_create_error(I18n.t('conversations.errors.resolved_read_only'))
  end
end
