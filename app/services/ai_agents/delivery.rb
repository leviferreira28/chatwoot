# What one AI turn sends to the customer, in order, as the n8n flows did: every reply goes
# through the formatter into balloons, which go out one at a time with a short pause
# (AiAgents::DeliveryJob). What the action does to the conversation after the reply (hand it
# to the team, resolve it) waits for the last balloon, so the customer reads the goodbye
# before the team's out-of-office notice. While balloons are going out, the conversation's
# next turn waits (SENDING_KEY).
class AiAgents::Delivery
  SENDING_KEY = 'ai_agents:sending:%<id>d'.freeze
  INSTABILITY_REPLY = 'Identificamos uma instabilidade no atendimento. Em poucos instantes um atendente vai continuar por aqui. 🙏'.freeze

  attr_reader :parts, :after

  def initialize(conversation)
    @conversation = conversation
    @parts = []
    @after = nil
  end

  # false when the reply is anomalous (too many balloons): the caller hands over instead
  def add(agent, text)
    result = AiAgents::ReplyFormatter.perform(text)
    return false if result.too_many

    result.parts.each { |part| @parts << { 'text' => part, 'agent_id' => agent.id, 'agent_name' => agent.name } }
    true
  end

  def add_instability(agent)
    @parts << { 'text' => INSTABILITY_REPLY, 'agent_id' => agent.id, 'agent_name' => agent.name }
  end

  # { 'action' => 'hand_to_team', 'team_id' =>, 'label' => } or { 'action' => 'resolve' }
  def after_last(action)
    @after = action
  end

  def deliver!
    return AiAgents::DeliveryJob.finish(@conversation, @after) if @parts.empty?

    wait = tools_busy_seconds
    sending = AiAgents::DeliveryJob.total_seconds(@parts, AiAgents::DeliveryJob.pause_ms(@conversation.account))
    Redis::Alfred.set(format(SENDING_KEY, id: @conversation.id), 1, ex: wait + sending)
    AiAgents::DeliveryJob.set(wait: wait.seconds).perform_later(@conversation.id, @parts, 0, @after)
  end

  # A tool still sending (the invoice's QR code and PIX): the reply comes after it
  def tools_busy_seconds
    busy_until = Redis::Alfred.get(format(AgentTools::Sender::BUSY_KEY, id: @conversation.id)).to_i
    [busy_until - Time.current.to_i, 0].max
  end

  def self.sending?(conversation)
    Redis::Alfred.exists?(format(SENDING_KEY, id: conversation.id))
  end
end
