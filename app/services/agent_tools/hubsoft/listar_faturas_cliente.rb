# Lists the invoices to offer, by the identified customer's CPF/CNPJ and not by contract:
# with unified invoices the customer often can't tell which service a bill belongs to. The
# invoices stay in the conversation state; the model gets them grouped by address, numbered
# in one sequence, without the PIX code or payment link.
class AgentTools::Hubsoft::ListarFaturasCliente < AgentTools::Base
  NAME = 'listar_faturas_cliente'.freeze
  INTEGRATION = 'hubsoft'.freeze
  INTERNAL_KEYS = %w[link pix_copia_cola linha_digitavel nome_razaosocial].freeze
  PARAMETERS = {
    type: 'object',
    properties: { cliente_id: { type: 'string', description: 'cliente_id do cadastro escolhido, quando o telefone tem mais de um cadastro' } },
    required: []
  }.freeze

  def perform(arguments)
    choose_customer(arguments['cliente_id']) if arguments['cliente_id'].present?
    customer = state.invoice_customer || refuse_without_customer
    invoices = AgentTools::Hubsoft::InvoiceSelection.new(fetch(customer['cpf_cnpj'])).perform
    state.store!('faturas' => invoices)
    refuse!(text('sem_fatura'), 'sem_fatura' => true) if invoices.empty?

    success(text(invoices.one? ? 'unica' : 'multiplas'), summary(invoices))
  end

  private

  # Several customers and none chosen: the options go back with the refusal, so the model can
  # ask the customer and call again with the cliente_id
  def refuse_without_customer
    refuse!(text('sem_cliente')) if state.customers.empty?

    options = state.customers.map do |customer|
      { 'cliente_id' => customer['cliente_id'], 'nome_cliente' => customer['nome_cliente'],
        'cpf_cnpj_final' => customer['cpf_cnpj'].to_s.last(4) }
    end
    refuse!(text('escolha_cliente'), 'clientes' => options)
  end

  # The number has more than one customer: the one the customer chose lists the invoices. A
  # contract selected before, of another customer, no longer counts.
  def choose_customer(customer_id)
    chosen = state.customers.find { |customer| customer['cliente_id'].to_s == customer_id.to_s } || refuse!(text('cliente_invalido'))
    changes = { 'cliente_selecionado' => customer_id.to_s }
    changes['contrato_selecionado'] = nil unless Array(chosen['contratos']).include?(state.selected_contract)
    state.store!(changes)
  end

  def fetch(document)
    zone = Time.find_zone(AgentTools::Hubsoft::InvoiceSelection::TIME_ZONE)
    query = { busca: 'cpf_cnpj', termo_busca: document, apenas_pendente: 'sim', tipo_data: 'data_vencimento',
              data_inicio: (zone.today - setting.number('faturas_dias_atras')).iso8601,
              data_fim: (zone.today + setting.number('faturas_dias_a_frente')).iso8601, exibir_pix_copia_cola: 'sim', cobrancas_agrupadas: 'sim' }
    Array(hubsoft_client.get('cliente/financeiro', query)['faturas'])
  rescue Hubsoft::Client::EmptyResult
    []
  end

  def summary(invoices)
    services = invoices.group_by { |invoice| invoice['id_servico'] }.map do |service_id, items|
      { 'id_servico' => service_id, 'nome_servico' => items.first['nome_servico'], 'endereco_instalacao' => items.first['endereco_instalacao'],
        'faturas' => items.map { |item| item.except(*INTERNAL_KEYS, 'id_servico', 'nome_servico', 'endereco_instalacao') } }
    end
    { 'nome_razaosocial' => invoices.first['nome_razaosocial'], 'total_faturas' => invoices.size,
      'valor_total' => format('%.2f', invoices.sum { |item| item['valor'].to_f }), 'enderecos' => services }
  end
end
