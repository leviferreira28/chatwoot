# Restarts the customer's CPE (ONU/router) through HubSoft's CPE manager and records who
# did it in the conversation. HubSoft addresses the CPE by the service's serial (phy_addr).
class Hubsoft::RebootCpeService
  pattr_initialize [:client!, :user!, :service_id!, :conversation]

  def perform
    response = client.post("rede/reiniciar_cpe/#{ERB::Util.url_encode(serial)}")
    message = response['msg'].presence&.to_s || I18n.t('hubsoft.reboot_cpe.done')
    record_activity(message) if conversation
    message
  end

  private

  def serial
    @serial ||= begin
      customers = client.get('cliente', busca: 'id_cliente_servico', termo_busca: service_id, limit: 1)['clientes']
      services = Array(customers).flat_map { |customer| Array(customer['servicos']) }
      service = services.find { |item| item['id_cliente_servico'].to_i == service_id.to_i }
      service&.dig('phy_addr').presence || raise(Hubsoft::Client::Error, I18n.t('hubsoft.errors.no_cpe'))
    end
  end

  def record_activity(message)
    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
      content: I18n.t('hubsoft.reboot_cpe.activity', agent: user.available_name, service: service_id, result: message)
    )
  end
end
