# How an agent closes a conversation: the usual way (Chatwoot sends the satisfaction
# survey when the inbox has it), directly (no survey and no message) or with a farewell
# message sent before it closes. Administrators use any mode; agents use the modes the
# account allows them (agent_close_modes), the usual way and the farewell by default.
class Conversations::CloseOptionsService
  MODES = %w[default direct farewell].freeze
  DEFAULT_AGENT_MODES = %w[default farewell].freeze

  pattr_initialize [:conversation!, :user!, :mode, :farewell_message]

  # Errors are returned to the request as 422
  class InvalidOptions < StandardError; end

  def perform
    validate!
    send_farewell if mode == 'farewell'
    conversation.additional_attributes = (conversation.additional_attributes || {}).merge('skip_csat' => mode == 'direct')
  end

  private

  def validate!
    raise InvalidOptions, 'invalid close mode' unless MODES.include?(mode)
    raise Pundit::NotAuthorizedError unless administrator? || agent_modes.include?(mode)
    raise InvalidOptions, 'farewell message is blank' if mode == 'farewell' && farewell_message.blank?
  end

  def administrator?
    conversation.account.account_users.find_by(user: user)&.administrator?
  end

  def agent_modes
    conversation.account.agent_close_modes.presence || DEFAULT_AGENT_MODES
  end

  def send_farewell
    conversation.messages.create!(
      account: conversation.account, inbox: conversation.inbox, sender: user,
      message_type: :outgoing, content: farewell_message.strip
    )
  end
end
