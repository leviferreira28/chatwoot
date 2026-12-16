# Network actions on a customer's service from the "Rede" tab: drop the connection so it
# reconnects (desconexão), or clear the MAC address bound to the authentication, for when the
# customer changed router (MAC) or ONU (MAC Layer2). Each one is recorded in the conversation,
# since it changes the customer's connection.
class Hubsoft::NetworkActionService
  ACTIONS = %w[disconnect reset_mac reset_mac_layer2].freeze
  MAC_PATHS = { 'reset_mac' => 'cliente/reset_mac_addr', 'reset_mac_layer2' => 'cliente/reset_phy_addr' }.freeze

  pattr_initialize [:client!, :user!, :service_id!, :action!, :conversation]

  def perform
    response = action == 'disconnect' ? disconnect : client.post(MAC_PATHS.fetch(action), { id_cliente_servico: service_id.to_s })
    message = response['msg'].presence || I18n.t("hubsoft.network.#{action}.done")
    record_activity(message) if conversation
    message
  end

  private

  def disconnect
    client.get("cliente/solicitar_desconexao/#{service_id.to_i}")
  end

  def record_activity(message)
    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
      content: I18n.t("hubsoft.network.#{action}.activity", agent: user.available_name, service: service_id, result: message)
    )
  end
end
