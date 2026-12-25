# Sends one balloon of the AI's reply and schedules the next after a short pause: the
# "Intervalo entre os balões" of the Tools screen (1 s by default, ±20%), with "digitando..."
# on the customer's WhatsApp during it (shown once the balloon before went out). If a person takes the
# conversation in the meantime, the rest of the reply is not sent, but a hand-over still
# applies its label and team (only resolving is dropped). After the last balloon, the action
# that waited for it runs: the conversation goes to the team or is resolved.
class AiAgents::DeliveryJob < ApplicationJob
  queue_as :default
  # The arguments carry customer data (name, number, message text): kept out of the logs
  self.log_arguments = false

  # Room for the queue and the WhatsApp send on top of the pauses
  SENDING_MARGIN = 15
  TOOLS_WAIT = 1
  # Time for the balloon before to go out, so "digitando..." comes after it
  TYPING_LEAD = 1

  def self.pause_ms(account)
    AgentToolSetting.for(account).number('pausa_baloes_ms')
  end

  def self.pause(base_ms)
    (base_ms / 1000.0 * rand(0.8..1.2)).round(1)
  end

  def self.total_seconds(parts, base_ms)
    ((parts.size * ((base_ms * 1.2 / 1000.0) + TYPING_LEAD)) + SENDING_MARGIN).ceil
  end

  # The hand-over or resolution that waited for the reply
  def self.finish(conversation, after)
    Redis::Alfred.delete(format(AiAgents::Delivery::SENDING_KEY, id: conversation.id))
    case after&.dig('action')
    when 'hand_to_team' then hand_to_team(conversation, after)
    when 'resolve' then resolve(conversation, after['ticket'], after['agent_id'])
    end
  end

  # The conversation's history says which AI agent resolved it (ActivityMessageHandler)
  def self.resolve(conversation, ticket, agent_id = nil)
    Current.executed_by = conversation.account.ai_agents.find_by(id: agent_id)
    conversation.resolved!
    AiAgents::ClosingTicketJob.perform_later(conversation.id, ticket) if ticket
  ensure
    Current.executed_by = nil
  end

  def self.hand_to_team(conversation, after)
    conversation.add_labels([after['label']]) if after['label'].present?
    team = conversation.account.teams.find_by(id: after['team_id']) || conversation.team
    conversation.update!(team: team, status: :open, priority: raised_priority(conversation.priority, after['priority']),
                         additional_attributes: with_handoff(conversation, after['handoff']), waiting_since: Time.current)
    # The team's reports count from here (first response, reply time), not from the AI's part
    conversation.dispatch_bot_handoff_event
    # A closed team: the customer learns now when it opens (sent once, also on team change)
    Teams::OutOfOfficeMessageService.new(conversation: conversation).perform
  end

  # The reason's HubSoft type and the summary, offered when an agent closes the conversation
  def self.with_handoff(conversation, handoff)
    attributes = conversation.additional_attributes || {}
    handoff.present? ? attributes.merge('ai_handoff' => handoff) : attributes
  end

  # The handover never lowers a priority someone already set
  def self.raised_priority(current, wanted)
    return current if wanted.blank?
    return wanted if current.blank?

    Conversation.priorities.fetch(wanted) > Conversation.priorities.fetch(current) ? wanted : current
  end

  def perform(conversation_id, parts, index, after, typed: false)
    conversation = Conversation.find_by(id: conversation_id)
    return if conversation.nil?
    return self.class.finish(conversation, after_taken_over(after)) if conversation.assignee_id.present?
    # The first balloon waits until a tool's own messages (invoice QR code, PIX) were all sent
    return self.class.set(wait: TOOLS_WAIT.seconds).perform_later(conversation_id, parts, index, after) if waits_for_tools?(conversation, index)
    return type_first(conversation, parts, index, after) if index.positive? && !typed

    send_part(conversation, parts[index])
    return self.class.finish(conversation, after) if index == parts.size - 1

    schedule_next(conversation, parts, index, after)
  end

  private

  def schedule_next(conversation, parts, index, after)
    self.class.set(wait: TYPING_LEAD.seconds).perform_later(conversation.id, parts, index + 1, after)
  end

  # "digitando..." during the pause, then the balloon
  def type_first(conversation, parts, index, after)
    AiAgents::Typing.new(conversation: conversation).show
    wait = self.class.pause(self.class.pause_ms(conversation.account))
    self.class.set(wait: wait.seconds).perform_later(conversation.id, parts, index, after, typed: true)
  end

  def waits_for_tools?(conversation, index)
    index.zero? && AgentTools::Sender.busy?(conversation)
  end

  def after_taken_over(after)
    after&.dig('action') == 'hand_to_team' ? after : nil
  end

  def send_part(conversation, part)
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :outgoing, content: part['text'],
                                  content_attributes: part_attributes(part))
  end

  # The agent who wrote it and, on the balloon that asks for it, WhatsApp's location button
  def part_attributes(part)
    attributes = { 'ai_agent' => { 'id' => part['agent_id'], 'name' => part['agent_name'], 'avatar_url' => part['agent_avatar'] }.compact }
    part['location_request'] ? attributes.merge('kz_interactive' => { 'type' => 'location_request' }) : attributes
  end
end
