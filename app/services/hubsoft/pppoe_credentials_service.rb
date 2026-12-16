# The PPPoE login and password of a service, asked to HubSoft only when the agent clicks to
# see them. The password is never stored by KzChat; each time it is shown is audited.
class Hubsoft::PppoeCredentialsService
  pattr_initialize [:client!, :service_id!]

  def perform
    customers = client.get('cliente', busca: 'id_cliente_servico', termo_busca: service_id.to_i, limit: 1)['clientes']
    service = Array(customers).flat_map { |customer| Array(customer['servicos']) }
                              .find { |item| item['id_cliente_servico'].to_i == service_id.to_i }
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.no_pppoe') if service.nil? || service['login'].blank?

    { login: service['login'], password: service['senha'].to_s }
  end
end
