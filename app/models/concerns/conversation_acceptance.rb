# A conversation that reaches an agent by automatic distribution or by transfer waits for
# them to start it ("Iniciar atendimento"): until then the reply box is blocked. When it came
# from the distribution (or by transfer, if the inbox asks for it) and the inbox has a time
# limit, it goes back to the queue when the time runs out; expires_at drives the countdown.
# Taking a conversation yourself (from the queue, or starting one) needs no start. Replying
# from anywhere else (the mobile app, the API) also counts as starting it.
module ConversationAcceptance
  extend ActiveSupport::Concern

  AWAITING_ACCEPT_KEY = 'awaiting_accept'.freeze

  included do
    before_save :track_awaiting_accept
    after_commit :schedule_accept_timeout, on: [:create, :update]
  end

  def awaiting_accept?
    additional_attributes.is_a?(Hash) && additional_attributes.key?(AWAITING_ACCEPT_KEY)
  end

  def awaiting_accept_since
    Time.zone.at(additional_attributes[AWAITING_ACCEPT_KEY]['since'].to_i) if awaiting_accept?
  end

  def accept!
    update!(additional_attributes: additional_attributes.except(AWAITING_ACCEPT_KEY)) if awaiting_accept?
  end

  def accept_on_agent_reply(message)
    return unless awaiting_accept?
    return unless message.outgoing? && !message.private? && message.sender_type == 'User' && message.sender_id == assignee_id

    accept!
  end

  private

  def track_awaiting_accept
    if (will_save_change_to_status? && !open?) || (will_save_change_to_assignee_id? && !assigned_to_someone_else?)
      self.additional_attributes = additional_attributes.to_h.except(AWAITING_ACCEPT_KEY)
    elsif will_save_change_to_assignee_id?
      self.additional_attributes = additional_attributes.to_h.merge(AWAITING_ACCEPT_KEY => awaiting_accept_details)
    end
  end

  def awaiting_accept_details
    details = { 'since' => Time.current.to_i, 'via' => distributed? ? 'distribution' : 'transfer' }
    minutes = accept_time_limit(details['via'])
    minutes ? details.merge('expires_at' => minutes.minutes.from_now.to_i) : details
  end

  # Distribution, a transfer by someone else, the bot or the API; not the agent taking it
  def assigned_to_someone_else?
    assignee_id.present? && Current.user&.id != assignee_id
  end

  # The automatic distribution assigns with no user, on behalf of the inbox or its policy
  def distributed?
    Current.user.nil? && (Current.executed_by.is_a?(Inbox) || Current.executed_by.is_a?(AssignmentPolicy))
  end

  # The rules of the conversation's team, or the inbox's when it has no team
  def accept_time_limit(via)
    rules = team || inbox
    return if via == 'transfer' && !rules.accept_timeout_on_transfer?

    rules.response_timeout_minutes
  end

  def schedule_accept_timeout
    return unless saved_change_to_assignee_id? && awaiting_accept? && assignee
    return if additional_attributes[AWAITING_ACCEPT_KEY]['expires_at'].blank?

    AutoAssignment::ResponseTimeout.new(conversation: self).schedule(assignee)
  end
end
