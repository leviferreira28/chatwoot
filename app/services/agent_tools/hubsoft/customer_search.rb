# Finds a customer in HubSoft for the AI agents (by phone or CPF/CNPJ), keeps the customers
# and their contracts in the conversation state and answers in the n8n flows' cases: one
# contract (selected at once), a few to choose from, too many (hand-over), a registration
# without an active service, or nobody found. The model sees the CPF/CNPJ masked and never
# the equipment serial, kept only for the CPE restart. The registration data a new installation
# reuses (RG, birth date, mother's name, e-mail) goes to the model only for one record found,
# or after the customer typed the whole CPF/CNPJ: with several records on a phone, nobody's
# data shows before the customer says which one is theirs. A record found by the whole CPF/CNPJ
# is the conversation's customer (the HubSoft panel opens it); its only contract is selected at
# once, except for the sales agent, who may be taking a new order and selects it only when the
# subject is that contract.
class AgentTools::Hubsoft::CustomerSearch
  # Services the agents handle; cancelled ones are left out
  ACTIVE_STATUSES = %w[servico_habilitado suspenso_parcialmente suspenso_debito suspenso_pedido_cliente aguardando_instalacao
                       aguardando_configuracao aguardando_migracao].freeze
  INTERNAL_KEYS = %w[cpf_cnpj serial_equipamento].freeze
  RESULT_LIMIT = 10
  QUERY = { limit: RESULT_LIMIT, relacoes: 'endereco_instalacao,pacotes', ultima_conexao: 'sim', inativo: 'todos', cancelado: 'nao',
            incluir_contrato: 'nao' }.freeze

  # Read by the agent with the registration data, whatever its base says
  REUSE_NOTE = 'Dados já cadastrados no HubSoft: reaproveitar no novo pedido sem pedir de novo; pedir só o que não está aqui.'.freeze

  pattr_initialize [:context!, :busca!, :termos!, :not_found_message!]

  def perform
    customers = termos.flat_map { |termo| find(termo) }.uniq { |customer| customer['id_cliente'] }.map { |customer| present(customer) }
    context.state.store!('clientes' => customers, 'contrato_selecionado' => nil, 'faturas' => [], 'cliente_selecionado' => nil)
    context.state.store!('cliente_selecionado' => customers.first['cliente_id']) if busca == 'cpf_cnpj' && customers.one?
    answer(customers)
  end

  private

  def find(termo)
    Array(context.hubsoft_client.get('cliente', QUERY.merge(busca: busca, termo_busca: termo))['clientes'])
  rescue Hubsoft::Client::EmptyResult
    []
  end

  def answer(customers)
    contracts = customers.flat_map { |customer| customer['contratos'] }
    return refuse(not_found_message) if customers.empty?
    return refuse(text('sem_servico'), customers) if contracts.empty?
    # The contract limit is per record: with several records, the customer chooses one first
    return result(false, text('multiplos_cadastros'), customers) if customers.size > 1
    return several_contracts(customers, contracts) if contracts.size > 1
    return result(true, text('contrato_unico_sem_selecao'), customers) if context.agent_role == 'comercial'

    context.state.store!('contrato_selecionado' => contracts.first['contrato_id'])
    result(true, text('contrato_unico'), customers)
  end

  # One record with several contracts: the customer chooses one, or above the limit a person helps
  def several_contracts(customers, contracts)
    return result(false, text('muitos_contratos'), customers, acao: 'escalar') if contracts.size > context.setting.number('max_contratos')

    result(false, text('multiplos_contratos'), customers)
  end

  def refuse(message, customers = [])
    raise AgentTools::Refusal.new(message, { 'clientes' => customers.map { |customer| for_model(customer, customers) } })
  end

  # Several contracts still need the customer's choice, so success stays false as in n8n
  def result(success, message, customers, extra = {})
    { 'success' => success, 'message' => message, 'data' => { 'clientes' => customers.map { |customer| for_model(customer, customers) } } }
      .merge(extra.stringify_keys)
  end

  def text(key)
    I18n.t("agent_tools.customer.#{key}")
  end

  def for_model(customer, customers)
    hidden = busca == 'cpf_cnpj' || customers.size == 1 ? INTERNAL_KEYS : INTERNAL_KEYS + ['dados_cadastro']
    customer.except(*hidden).merge(
      'cpf_cnpj_final' => customer['cpf_cnpj'].to_s.gsub(/\D/, '').last(4),
      'contratos' => customer['contratos'].map { |contract| contract.except(*INTERNAL_KEYS) }
    )
  end

  def present(customer)
    {
      'cliente_id' => customer['id_cliente'].to_s, 'nome_cliente' => customer['nome_razaosocial'],
      'tipo_cliente' => customer['tipo_pessoa'].to_s.upcase.presence, 'cpf_cnpj' => customer['cpf_cnpj'].to_s.gsub(/\D/, ''),
      'alerta' => alert(customer['alerta'], customer['alerta_mensagens']), 'dados_cadastro' => registration(customer),
      'contratos' => Array(customer['servicos']).select { |service| ACTIVE_STATUSES.include?(service['status_prefixo']) }
                                                .map { |service| AgentTools::Hubsoft::ContractPresenter.new(service, context.setting).perform }
    }
  end

  # What a new registration of the same customer reuses. rg_emissao holds the issuing body when it
  # has letters (SSP-BA); a date or a number there is not an issuer and is left out.
  def registration(customer)
    issuer = customer['rg_emissao'].to_s.strip
    data = { 'rg' => customer['rg'], 'rg_emissor' => issuer.match?(/[[:alpha:]]/) ? issuer : nil,
             'data_nascimento' => birth_date(customer['data_nascimento']), 'nome_mae' => customer['nome_mae'],
             'email' => customer['email_principal'],
             'telefone' => customer['telefone_primario'].to_s.gsub(/\D/, '') }.transform_values { |value| value.to_s.strip.presence }.compact
    data.empty? ? data : data.merge('uso' => REUSE_NOTE)
  end

  def birth_date(value)
    Date.parse(value.to_s).strftime('%d/%m/%Y')
  rescue Date::Error
    nil
  end

  def alert(active, messages)
    return unless active

    Array.wrap(messages).map { |message| message.is_a?(Hash) ? message.values.compact.join(' ') : message.to_s }.compact_blank.join(' • ').presence
  end
end
