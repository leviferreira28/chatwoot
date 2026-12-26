# Puts WhatsApp's "Enviar localização" button after the agent's next reply: the customer taps it
# and sends where they are now (a live location doesn't reach the official API). The reply
# itself asks for the location or the full address, so nothing is sent twice. QR code and
# linked sessions, without the button, get the reply with the steps to send the location.
class AgentTools::Kzchat::PedirLocalizacao < AgentTools::Base
  NAME = 'pedir_localizacao'.freeze
  INTEGRATION = 'kzchat'.freeze
  STATE_KEY = 'pedir_localizacao'.freeze
  PARAMETERS = { type: 'object', properties: {} }.freeze

  def perform(_arguments)
    return success(text('simulado')) if context.simulate || context.conversation.nil?

    state.store!(STATE_KEY => true)
    success(text('pronto'))
  end
end
