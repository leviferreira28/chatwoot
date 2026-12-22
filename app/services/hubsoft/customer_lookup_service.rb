# Finds the HubSoft customers of a conversation and returns only what the panel shows.
# Search order: what the agent typed, the service the bot already selected (conversation
# attribute hubsoft_servico_id, set by n8n), a CPF/CNPJ attribute, then the phone. A phone
# is searched with and without the mobile ninth digit, and every customer of either is listed
# for the agent to pick (the same number is often on more than one registration).
class Hubsoft::CustomerLookupService
  SEARCH_TYPES = %w[cpf_cnpj telefone nome_razaosocial codigo_cliente].freeze
  DOCUMENT_ATTRIBUTES = %w[cpf_cnpj cpf cnpj].freeze
  RESULT_LIMIT = 10
  # HubSoft only sends the service addresses and packages when they are asked for as relations
  ADDRESS_RELATIONS = 'endereco_instalacao,endereco_cadastral,pacotes'.freeze

  SELECTED_SERVICE_ATTRIBUTE = 'hubsoft_servico_id'.freeze

  pattr_initialize [:client!, :conversation, :busca, :termo]

  # HubSoft searches phones as area code + number (DDD + número), without +55 or the 0 of a
  # long-distance call: "+55 (75) 99251-1474" and "075 99251-1474" -> 75992511474
  def self.national_phone(phone_number)
    digits = phone_number.to_s.gsub(/\D/, '').sub(/\A0+/, '')
    digits.start_with?('55') && digits.length > 11 ? digits.delete_prefix('55') : digits
  end

  # Mobile numbers registered before the ninth digit: 75992511474 -> 7592511474
  def self.without_ninth_digit(phone)
    phone.length == 11 && phone[2] == '9' ? phone[0, 2] + phone[3..] : nil
  end

  # The same mobile saved with the ninth digit: 7592511474 -> 75992511474
  def self.with_ninth_digit(phone)
    phone.length == 10 && phone[2].to_i >= 6 ? "#{phone[0, 2]}9#{phone[2..]}" : nil
  end

  def self.phone_variants(phone)
    [phone, without_ninth_digit(phone), with_ninth_digit(phone)].compact
  end

  def perform
    search_type, term = search
    return [] if term.blank?

    terms = search_type == 'telefone' ? self.class.phone_variants(term) : [term]
    customers = terms.flat_map { |variant| find(search_type, variant) }.uniq { |customer| customer['id_cliente'] }
    customers.map { |customer| present_customer(customer) }
  end

  private

  def find(search_type, term)
    Array(client.get('cliente', busca: search_type, termo_busca: term, limit: RESULT_LIMIT, ultima_conexao: 'sim',
                                relacoes: ADDRESS_RELATIONS)['clientes'])
  rescue Hubsoft::Client::EmptyResult
    []
  end

  def search
    return ['telefone', self.class.national_phone(termo)] if busca == 'telefone'
    return [busca, termo.to_s.strip] if busca.present?

    service_id = conversation&.custom_attributes&.dig(SELECTED_SERVICE_ATTRIBUTE)
    return ['id_cliente_servico', service_id.to_s.gsub(/\D/, '')] if service_id.present?

    document = document_attribute
    return ['cpf_cnpj', document.to_s.gsub(/\D/, '')] if document.present?

    ['telefone', national_phone]
  end

  def contact
    conversation&.contact
  end

  def document_attribute
    [conversation&.custom_attributes, contact&.custom_attributes].compact.each do |attributes|
      value = DOCUMENT_ATTRIBUTES.lazy.map { |key| attributes[key] }.find(&:present?)
      return value if value.present?
    end
    nil
  end

  def national_phone
    self.class.national_phone(contact&.phone_number)
  end

  def present_customer(customer)
    {
      id: customer['id_cliente'], code: customer['codigo_cliente'], name: customer['nome_razaosocial'],
      document: customer['cpf_cnpj'], email: customer['email_principal'],
      phones: customer.values_at('telefone_primario', 'telefone_secundario', 'telefone_terciario').compact_blank,
      alert: customer['alerta'] ? alert_text(general_alerts(customer)) : nil, identity: identity(customer),
      services: Array(customer['servicos']).map { |service| present_service(service) }
    }
  end

  # Registration data the agent asks the customer to confirm who they are
  def identity(customer)
    { mother_name: customer['nome_mae'], birth_date: customer['data_nascimento'], document: customer['cpf_cnpj'] }.compact_blank
  end

  # "Rua A, 161 - Centro", to tell a customer's services apart at a glance
  def short_address(address)
    return if address.blank?

    street = [address['endereco'].presence || address['logradouro'], address['numero']].compact_blank.join(', ')
    [street, address['bairro']].compact_blank.join(' - ').presence || address['completo']
  end

  # Installation address, or the registration one when the service has none
  def service_address(service)
    addresses = [service['endereco_instalacao'], service['endereco_cadastral']].map { |address| Array.wrap(address).first }
    addresses.find { |address| address.is_a?(Hash) && address.present? }
  end

  # HubSoft repeats each service's alerts on the customer; the customer keeps only the ones
  # no service has, so the selected service's alert isn't shown twice
  def general_alerts(customer)
    from_services = Array(customer['servicos']).flat_map { |service| Array.wrap(service['alerta_mensagens']) }.map { |text| text.to_s.strip }
    Array.wrap(customer['alerta_mensagens']).reject { |message| from_services.include?(message.to_s.strip) }
  end

  def alert_text(messages)
    Array.wrap(messages).map { |message| message.is_a?(Hash) ? message.values.compact.join(' ') : message.to_s }.compact_blank.join(' • ').presence
  end

  def present_service(service)
    service_summary(service).merge(plan_speeds(service), packages: Array(service['pacotes']).map { |package| present_package(package) })
  end

  def service_summary(service)
    connection = service['ultima_conexao'].is_a?(Hash) ? service['ultima_conexao'] : {}
    {
      id: service['id_cliente_servico'], plan: service['nome'], price: service['valor'],
      status: service['status'], status_key: service['status_prefixo'], login: service['login'],
      address: service_address(service)&.dig('completo'), address_short: short_address(service_address(service)),
      connected: connection['conectado'], connection_text: connection['status_txt_resumido'],
      last_ip: connection['ultimo_ipv4'], alert: service['alerta'] ? alert_text(service['alerta_mensagens']) : nil
    }
  end

  # The plan's speeds as HubSoft writes them, shown beside the plan name
  def plan_speeds(service)
    { download: service['velocidade_download'].presence, upload: service['velocidade_upload'].presence }
  end

  # A package (SVA, TV, app) of the service; HubSoft may nest its data under "pacote"
  def present_package(package)
    data = package['pacote'].is_a?(Hash) ? package['pacote'].merge(package.slice('valor')) : package
    { name: data['descricao'].presence || data['nome'], price: data['valor'] }
  end
end
