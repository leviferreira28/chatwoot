# Sends one balloon of the AI's reply and schedules the next after a typing pause, as the
# n8n flows did (about 35 characters a second, 1.2 to 6 s, ±20%). If a person takes the
# conversation in the meantime, the rest of the reply is not sent, but a hand-over still
# applies its label and team (only resolving is dropped). After the last balloon, the action
# that waited for it runs: the conversation goes to the team or is resolved.
class AiAgents::DeliveryJob < ApplicationJob
  queue_as :default

  CHARS_PER_SECOND = 35.0
  MIN_PAUSE = 1.2
  MAX_PAUSE = 6.0
  # Room for the queue and the WhatsApp send on top of the pauses
  SENDING_MARGIN = 15

  def self.pause(text)
    seconds = (text.length / CHARS_PER_SECOND) * rand(0.8..1.2)
    seconds.clamp(MIN_PAUSE, MAX_PAUSE).round(1)
  end

  def self.total_seconds(parts)
    (parts.drop(1).sum { |part| MAX_PAUSE.to_i + (part['text'].length / CHARS_PER_SECOND).ceil } + SENDING_MARGIN).to_i
  end

  # The hand-over or resolution that waited for the reply
  def self.finish(conversation, after)
    Redis::Alfred.delete(format(AiAgents::Delivery::SENDING_KEY, id: conversation.id))
    case after&.dig('action')
    when 'hand_to_team' then hand_to_team(conversation, after)
    when 'resolve' then conversation.resolved!
    end
  end

  def self.hand_to_team(conversation, after)
    conversation.add_labels([after['label']]) if after['label'].present?
    team = conversation.account.teams.find_by(id: after['team_id']) || conversation.team
    conversation.update!(team: team, status: :open)
    # A closed team: the customer learns now when it opens (sent once, also on team change)
    Teams::OutOfOfficeMessageService.new(conversation: conversation).perform
  end

  def perform(conversation_id, parts, index, after)
    conversation = Conversation.find_by(id: conversation_id)
    return if conversation.nil?
    return self.class.finish(conversation, after_taken_over(after)) if conversation.assignee_id.present?

    send_part(conversation, parts[index])
    return self.class.finish(conversation, after) if index == parts.size - 1

    self.class.set(wait: self.class.pause(parts[index + 1]['text']).seconds).perform_later(conversation_id, parts, index + 1, after)
  end

  private

  def after_taken_over(after)
    after&.dig('action') == 'hand_to_team' ? after : nil
  end

  def send_part(conversation, part)
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :outgoing, content: part['text'],
                                  content_attributes: { 'ai_agent' => { 'id' => part['agent_id'], 'name' => part['agent_name'] } })
  end
end
