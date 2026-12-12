# Restarts the customer's CPE (ONU/router) through HubSoft's CPE manager and records the
# result in the conversation. HubSoft addresses the CPE by the service's serial (phy_addr).
# The restart can take longer than a web request may last, so it runs in a job: the agent
# gets the serial checked at once and the result as an activity message.
class Hubsoft::RebootCpeService
  RESTART_TIMEOUT_SECONDS = 90

  pattr_initialize [:client!, :user!, :service_id!, :conversation]

  def serial
    @serial ||= begin
      customers = client.get('cliente', busca: 'id_cliente_servico', termo_busca: service_id, limit: 1)['clientes']
      services = Array(customers).flat_map { |customer| Array(customer['servicos']) }
      service = services.find { |item| item['id_cliente_servico'].to_i == service_id.to_i }
      service&.dig('phy_addr').presence || raise(Hubsoft::Client::Error, I18n.t('hubsoft.errors.no_cpe'))
    end
  end

  def restart(cpe_serial)
    response = client.post("rede/reiniciar_cpe/#{ERB::Util.url_encode(cpe_serial)}", {}, timeout: RESTART_TIMEOUT_SECONDS)
    record_activity(:activity, response['msg'].presence&.to_s || I18n.t('hubsoft.reboot_cpe.done'))
  rescue Hubsoft::Client::Error => e
    record_activity(:failed, e.message)
  end

  private

  def record_activity(key, result)
    return if conversation.nil?

    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
      content: I18n.t("hubsoft.reboot_cpe.#{key}", agent: user.available_name, service: service_id, result: result)
    )
  end
end
