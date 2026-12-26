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

    result.parts.each { |part| @parts << { 'text' => part }.merge(sender(agent)) }
    true
  end

  def add_instability(agent)
    @parts << { 'text' => INSTABILITY_REPLY }.merge(sender(agent))
  end

  # { 'action' => 'hand_to_team', 'team_id' =>, 'label' =>, 'priority' => } or { 'action' => 'resolve' }
  def after_last(action)
    @after = action
  end

  def deliver!
    mark_location_request
    return AiAgents::DeliveryJob.finish(@conversation, @after) if @parts.empty?

    # A tool still sending (the invoice's QR code and PIX) can hold the first balloon up to its limit
    sending = AiAgents::DeliveryJob.total_seconds(@parts, AiAgents::DeliveryJob.pause_ms(@conversation.account))
    Redis::Alfred.set(format(SENDING_KEY, id: @conversation.id), 1, ex: AgentTools::Sender::BUSY_TTL + sending)
    AiAgents::DeliveryJob.perform_later(@conversation.id, @parts, 0, @after)
  end

  def self.sending?(conversation)
    Redis::Alfred.exists?(format(SENDING_KEY, id: conversation.id))
  end

  private

  # pedir_localizacao asked for WhatsApp's location button: it goes on the reply's last balloon
  # (the question). The request is used once, even when the turn sent no reply.
  # The reply asks for the location or the address in text, which every customer sees; on the
  # official API the "Enviar localização" button follows it in a balloon of its own, because
  # WhatsApp Web shows the button's message as unsupported. Sessions without the button only
  # get the text.
  def mark_location_request
    state = AgentConversationState.find_by(conversation_id: @conversation.id)
    return unless state&.data&.dig(AgentTools::Kzchat::PedirLocalizacao::STATE_KEY)

    state.store!(AgentTools::Kzchat::PedirLocalizacao::STATE_KEY => nil)
    return unless @parts.any? && @conversation.inbox.channel.is_a?(Channel::Whatsapp)

    last_sender = @parts.last.slice('agent_id', 'agent_name', 'agent_avatar')
    @parts << last_sender.merge('text' => I18n.t('ai_agents.location_button_text'), 'location_request' => true)
  end

  # Who the balloon shows as its sender in the conversation (name and photo)
  def sender(agent)
    { 'agent_id' => agent.id, 'agent_name' => agent.name, 'agent_avatar' => agent.avatar_url.presence }.compact
  end
end
