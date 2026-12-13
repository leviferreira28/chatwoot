# A conversation that reaches an agent by automatic distribution or by transfer waits for
# them to start it ("Iniciar atendimento"): until then the reply box is blocked, and if the
# inbox has a response timeout it goes back to the queue when the time runs out. Taking a
# conversation yourself (from the queue, or starting one) needs no start. Replying from
# anywhere else (the mobile app, the API) also counts as starting it.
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
      self.additional_attributes = additional_attributes.to_h.merge(AWAITING_ACCEPT_KEY => { 'since' => Time.current.to_i })
    end
  end

  # Distribution, a transfer by someone else, the bot or the API; not the agent taking it
  def assigned_to_someone_else?
    assignee_id.present? && Current.user&.id != assignee_id
  end

  def schedule_accept_timeout
    return unless saved_change_to_assignee_id? && awaiting_accept? && assignee

    AutoAssignment::ResponseTimeout.new(conversation: self).schedule(assignee)
  end
end
