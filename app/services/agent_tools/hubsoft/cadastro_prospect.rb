# Registers the new customer as a HubSoft prospect, after the agent confirmed the summary
# with them. The address of the viability check fills what the agent leaves out. Never
# repeated: after a registration, or an answer that leaves it unclear whether HubSoft saved
# it, the next call refuses and the agent hands over. The customer's data stays in the
# conversation state for the contract.
class AgentTools::Hubsoft::CadastroProspect < AgentTools::Base
  NAME = 'cadastro_prospect'.freeze
  INTEGRATION = 'hubsoft'.freeze
  CHANGES_DATA = true
  LOG_INPUT = false
  REQUIRED = %w[tipo_cadastro nome_cliente cpf_cnpj telefone plano_id plano_valor dia_vencimento].freeze
  ADDRESS = %w[cep logradouro numero bairro].freeze
  PARAMETERS = {
    type: 'object',
    properties: {
      tipo_cadastro: { type: 'string', enum: %w[fibra combo movel_5g pj], description: 'Tipo da venda' },
      nome_cliente: { type: 'string', description: 'Nome completo ou razão social' },
      cpf_cnpj: { type: 'string', description: 'CPF ou CNPJ' }, rg: { type: 'string', description: 'RG' },
      rg_emissor: { type: 'string', description: 'Órgão emissor do RG' },
      data_nascimento: { type: 'string', description: 'Data de nascimento, dd/mm/aaaa' }, nome_mae: { type: 'string', description: 'Nome da mãe' },
      email: { type: 'string', description: 'E-mail' }, telefone: { type: 'string', description: 'Telefone com DDD' },
      cep: { type: 'string', description: 'CEP da instalação' }, logradouro: { type: 'string', description: 'Rua da instalação' },
      numero: { type: 'string', description: 'Número' }, bairro: { type: 'string', description: 'Bairro' },
      referencia: { type: 'string', description: 'Ponto de referência' },
      plano_id: { type: 'string', description: 'plano_id da oferta escolhida, da base de planos' },
      plano_valor: { type: 'string', description: 'Valor mensal da oferta, ex.: 99.90' },
      dia_vencimento: { type: 'integer', description: 'Dia de vencimento escolhido' },
      periodo_instalacao: { type: 'string', description: 'Período preferido para a instalação' },
      portabilidade: { type: 'boolean', description: 'Se vai portar um número móvel' },
      numero_portabilidade: { type: 'string', description: 'Número a portar' },
      inscricao_estadual: { type: 'string', description: 'IE (PJ)' }, responsavel_legal: { type: 'string', description: 'Responsável legal (PJ)' },
      cpf_responsavel: { type: 'string', description: 'CPF do responsável legal (PJ)' }
    },
    required: REQUIRED
  }.freeze

  def perform(arguments)
    refuse!(text('ja_cadastrado')) if state.data['prospecto_cadastrado']
    refuse!(text('incerto')) if state.data['prospecto_incerto']

    data = with_viability_address(arguments)
    check!(data)
    check_due_day!(data)
    body = AgentTools::Hubsoft::ProspectBody.new(data, setting).perform
    return success(text('simulado'), 'body' => body) if context.simulate

    register(body, data)
  end

  private

  def with_viability_address(arguments)
    checked = state.data['endereco_instalacao'].to_h
    ADDRESS.each_with_object(arguments.to_h.dup) { |field, data| data[field] = checked[field] if data[field].blank? }
  end

  def check!(data)
    missing = (REQUIRED + ADDRESS).select { |field| data[field].blank? }
    refuse!(text('faltando', fields: missing.join(', '))) if missing.any?
    refuse!(text('documento_invalido')) unless BrazilianDocument.valid?(data['cpf_cnpj'])
    refuse!(I18n.t('agent_tools.errors.prospect_settings')) if setting.crm_id.blank?
  end

  def check_due_day!(data)
    days = setting.due_day_ids.keys
    refuse!(text('vencimento_invalido', days: days.join(', '))) unless days.include?(data['dia_vencimento'].to_i)
  end

  def register(body, data)
    hubsoft_client.post('prospecto', body)
    state.store!('prospecto_cadastrado' => true, 'prospecto' => data)
    sender.activity(text('atividade', agent: context.agent_name, name: data['nome_cliente']))
    success(text('cadastrado'))
  rescue Hubsoft::Client::EmptyResult, Hubsoft::Client::Rejected => e
    refuse!(text('recusado', error: e.message))
  rescue Hubsoft::Client::Error => e
    state.store!('prospecto_incerto' => true)
    { 'success' => false, 'message' => text('falha', error: e.message.truncate(200)), 'acao' => 'escalar', 'data' => {} }
  end
end
