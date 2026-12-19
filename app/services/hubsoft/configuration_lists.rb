# The HubSoft lists the "Motivos de atendimento" screen picks from: atendimento types and
# service order (OS) types, each as [{ id, name }]. A list HubSoft refuses comes back empty,
# and the screen then takes the ID typed in.
class Hubsoft::ConfigurationLists
  TICKET_TYPES_PATH = 'configuracao/tipo_atendimento'.freeze
  ORDER_TYPES_PATH = 'configuracao/tipo_ordem_servico'.freeze

  pattr_initialize [:client!]

  def ticket_types
    list(TICKET_TYPES_PATH)
  end

  def order_types
    list(ORDER_TYPES_PATH)
  end

  private

  # HubSoft answers each list under its own key ("tipos_atendimento", ...), every item with
  # an "id_..." field and a "descricao"
  def list(path)
    items = client.get(path).values.find { |value| value.is_a?(Array) } || []
    items.map { |item| { id: item.find { |key, _value| key.start_with?('id_') }&.last, name: item['descricao'] } }
  rescue Hubsoft::Client::Error => e
    Rails.logger.info("[ServiceReasons] HubSoft #{path} unavailable: #{e.message}")
    []
  end
end
