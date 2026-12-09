# Finds the HubSoft customers of a contact (by CPF/CNPJ attribute, else by phone) or by a
# search an agent typed, and returns only what the conversation panel shows.
class Hubsoft::CustomerLookupService
  SEARCH_TYPES = %w[cpf_cnpj telefone nome_razaosocial codigo_cliente].freeze
  DOCUMENT_ATTRIBUTES = %w[cpf_cnpj cpf cnpj].freeze
  RESULT_LIMIT = 5

  pattr_initialize [:client!, :contact, :busca, :termo]

  def perform
    search_type, term = search
    return [] if term.blank?

    response = client.get('cliente', busca: search_type, termo_busca: term, limit: RESULT_LIMIT, ultima_conexao: 'sim')
    Array(response['clientes']).map { |customer| present_customer(customer) }
  end

  private

  def search
    return [busca, termo.to_s.strip] if busca.present?

    document = DOCUMENT_ATTRIBUTES.lazy.map { |key| contact&.custom_attributes&.dig(key) }.find(&:present?)
    return ['cpf_cnpj', document.to_s.gsub(/\D/, '')] if document.present?

    ['telefone', national_phone]
  end

  # HubSoft keeps Brazilian numbers without the +55 country code
  def national_phone
    digits = contact&.phone_number.to_s.gsub(/\D/, '')
    digits.start_with?('55') && digits.length > 11 ? digits.delete_prefix('55') : digits
  end

  def present_customer(customer)
    {
      id: customer['id_cliente'], code: customer['codigo_cliente'], name: customer['nome_razaosocial'],
      document: customer['cpf_cnpj'], email: customer['email_principal'],
      phones: customer.values_at('telefone_primario', 'telefone_secundario', 'telefone_terciario').compact_blank,
      alert: customer['alerta'] ? alert_text(customer['alerta_mensagens']) : nil,
      services: Array(customer['servicos']).map { |service| present_service(service) }
    }
  end

  def alert_text(messages)
    Array.wrap(messages).map { |message| message.is_a?(Hash) ? message.values.compact.join(' ') : message.to_s }.compact_blank.join(' • ').presence
  end

  def present_service(service)
    connection = service['ultima_conexao'].is_a?(Hash) ? service['ultima_conexao'] : {}
    {
      id: service['id_cliente_servico'], plan: service['nome'], price: service['valor'],
      status: service['status'], status_key: service['status_prefixo'], login: service['login'],
      address: service.dig('endereco_instalacao', 'completo'),
      connected: connection['conectado'], connection_text: connection['status_txt_resumido'],
      last_ip: connection['ultimo_ipv4']
    }
  end
end
