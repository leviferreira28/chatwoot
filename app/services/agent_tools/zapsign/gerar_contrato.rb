# Generates the term of adhesion of a closed sale, as n8n's gerar_contrato_kznet, with the signer
# picked in Ferramentas › Contratos (ZapSign or KzSign; the only one working when there is one):
# the kind of term (internet SCM, Combo, Móvel) picks the model (ZapSign: set in Integração ›
# ZapSign; KzSign: the model marked "Usar na IA para" in Integração › KzSign), whose fixed values
# win over what the agent sends, and the customer's data the AI registered (cadastro_prospect)
# fill what the agent leaves out. The agent sends the signing link in its own reply and hands
# over. Never repeated: after a contract, or an answer that leaves it unclear whether it was
# created, the next call refuses.
class AgentTools::Zapsign::GerarContrato < AgentTools::Base
  NAME = 'gerar_contrato'.freeze
  INTEGRATION = 'contratos'.freeze
  SIGNER_NAMES = { 'zapsign' => 'ZapSign', 'kzsign' => 'KzSign' }.freeze
  CHANGES_DATA = true
  LOG_INPUT = false
  REQUIRED = %w[codigo_oferta nome_cliente cpf_cnpj_cliente valor_mensal].freeze
  # The customer's data from the registration, when the agent leaves it out
  FROM_PROSPECT = {
    'nome_cliente' => 'nome_cliente', 'cpf_cnpj_cliente' => 'cpf_cnpj', 'rg_ie_cliente' => 'rg',
    'data_nascimento_cliente' => 'data_nascimento', 'email_cliente' => 'email', 'telefone_cliente' => 'telefone',
    'dia_vencimento' => 'dia_vencimento'
  }.freeze
  TEXT_FIELDS = %w[
    codigo_oferta versao_oferta nome_contrato descricao descricao_promocao tecnologia_acesso franquia_trafego ip_contratado modalidade
    forma_pagamento equipamento_regime beneficio_fidelidade nome_cliente cpf_cnpj_cliente rg_ie_cliente data_nascimento_cliente
    telefone_cliente telefone_secundario_cliente email_cliente representante_legal_nome representante_legal_cpf_cnpj
    endereco_instalacao_cliente endereco_cobranca_cliente data_venda_descritivo operadora_origem_portabilidade movel_nome_plano
    movel_modalidade movel_franquia_total movel_franquia_base movel_franquia_bonus movel_franquia_portabilidade
    valor_mensal valor_mensal_apos_promocao quantidade_pontos_conexao download_mbps upload_mbps prazo_fidelidade_meses
    valor_beneficio_fidelidade multa_maxima_rescisao dia_vencimento movel_sms_mensais movel_reposicao_chip_valor
    movel_validade_ciclo_dias movel_primeira_recarga_valor movel_primeira_recarga_validade_dias
    autoriza_mensagens_publicitarias portabilidade_solicitada
  ].freeze
  DESCRIPTIONS = {
    modelo_termo: 'Modelo de termo da oferta na base de planos: TERMO_SCM_FIBRA, TERMO_COMBO_KZ_CONECTA ou TERMO_KZMOVEL',
    categoria: 'Categoria da oferta, só se modelo_termo faltar: RESIDENCIAL_PF, EMPRESARIAL_PJ, COMBO_INTERNET_5G_TV ou KZMOVEL_AVULSO',
    codigo_oferta: 'Código exato da oferta contratada, copiado da base de planos',
    valor_mensal: 'Valor mensal vigente da oferta, ex.: 119.90, sem "R$"',
    valor_mensal_apos_promocao: 'Valor de tabela depois da promoção; vazio sem promoção',
    dia_vencimento: 'Dia do mês do vencimento escolhido, ex.: 10',
    servicos_inclusos: 'Serviços inclusos na oferta, separados por vírgula',
    beneficios: 'Benefícios da oferta, separados por vírgula',
    movel_apps_ilimitados: 'Apps ilimitados do plano móvel, separados por vírgula (só Combo/Móvel)',
    portabilidade_solicitada: 'true se o cliente pediu portabilidade do número',
    autoriza_mensagens_publicitarias: 'true se o cliente autorizou mensagens publicitárias',
    data_venda_descritivo: 'Data da contratação por extenso; vazio usa a data de hoje'
  }.freeze
  # Every parameter goes as text, as in n8n (models often send numbers and booleans as text)
  PARAMETER_NAMES = (%w[modelo_termo categoria servicos_inclusos beneficios movel_apps_ilimitados] + TEXT_FIELDS).uniq.freeze
  PARAMETER_TEXTS = PARAMETER_NAMES.index_with { |field| DESCRIPTIONS[field.to_sym] || field.tr('_', ' ').capitalize }.freeze
  PARAMETERS = {
    type: 'object',
    properties: PARAMETER_TEXTS.to_h { |field, description| [field.to_sym, { type: 'string', description: description }] },
    required: %w[modelo_termo codigo_oferta]
  }.freeze

  def self.available?(account)
    AgentToolSetting.for(account).contract_signer.present?
  end

  def perform(arguments)
    refuse!(text('ja_gerado')) if state.data['contrato_gerado']
    refuse!(text('incerto')) if state.data['contrato_incerto']

    data = with_registration(arguments)
    model = model_for!(data)
    answers = contract_answers(data, model)
    if context.simulate || context.conversation.nil?
      return success(text('simulado', modelo: model_name(model), signer: signer_name), 'campos' => answers)
    end

    generate(data, model, answers)
  end

  private

  def with_registration(arguments)
    registered = state.data['prospecto'].to_h
    data = arguments.to_h.transform_values { |value| value.is_a?(String) ? value.strip : value }
    FROM_PROSPECT.each { |field, key| data[field] = registered[key] if data[field].blank? && registered[key].present? }
    with_defaults(data)
  end

  # The installation address of the registration and today's date
  def with_defaults(data)
    data['endereco_instalacao_cliente'] = ::Zapsign::Prefill.prospect_address(state)['endereco'] if data['endereco_instalacao_cliente'].blank?
    data['data_venda_descritivo'] = ::Zapsign::ContractData.long_date(today) if data['data_venda_descritivo'].blank?
    data
  end

  def model_for!(data)
    group = ::Zapsign::ContractData.group_for(data['modelo_termo'], data['categoria'])
    refuse!(text('termo_desconhecido')) if group.nil?
    model = signer_model(group) || refuse!(text('sem_modelo', termo: text("termos.#{group}"), signer: signer_name))
    missing = REQUIRED.select { |field| data[field].blank? }
    refuse!(text('faltando', fields: missing.join(', '))) if missing.any?
    model.merge('grupo' => group)
  end

  # The fixed values of the model (versão do contrato, URL da central...) first, then the
  # fields from what the agent sent that the model doesn't fix
  def contract_answers(data, model)
    fixed = model['fixos'].to_h.compact_blank.map { |variable, value| { 'variable' => variable, 'value' => value } }
    taken = fixed.pluck('variable')
    fixed + ::Zapsign::ContractData.new(data, model['grupo']).answers.reject { |answer| taken.include?(answer['variable']) }
  end

  # The model of this kind of term with the signer: { 'modelo', 'nome', 'fixos' } (KzSign: also 'template')
  def signer_model(group)
    return setting.contract_model(group) unless signer == 'kzsign'

    template = context.account.kz_signature_templates.active.find_by(ai_group: group)
    template && { 'modelo' => template.id.to_s, 'nome' => template.name, 'fixos' => template.fixed_values, 'template' => template }
  end

  def generate(data, model, answers)
    sign_url, name = signer == 'kzsign' ? send_kzsign(data, model, answers) : send_zapsign(data, model, answers)
    state.store!('contrato_gerado' => true)
    success(text('gerado'), 'sign_url' => sign_url, 'contrato' => name)
  rescue ::Zapsign::SendContractService::Error, ::KzSignature::SendService::Error => e
    state.store!('contrato_incerto' => true)
    { 'success' => false, 'message' => text('falha', error: e.message.truncate(200), signer: signer_name), 'acao' => 'escalar', 'data' => {} }
  end

  def send_zapsign(data, model, answers)
    record = ::Zapsign::SendContractService.new(
      conversation: context.conversation, template_token: model['modelo'], template_name: model_name(model),
      signer_name: data['nome_cliente'], sent_by: context.agent_name, answers: answers, notify_customer: false
    ).perform
    [record.sign_url, record.name]
  end

  def send_kzsign(data, model, answers)
    request = ::KzSignature::SendService.new(
      conversation: context.conversation, template: model['template'], signer_name: data['nome_cliente'],
      sent_by: context.agent_name, answers: answers, notify_customer: false
    ).perform
    [request.link_url, request.name]
  end

  def signer
    @signer ||= setting.contract_signer
  end

  def signer_name
    SIGNER_NAMES.fetch(signer.to_s, signer.to_s)
  end

  def model_name(model)
    model['nome'].presence || text("termos.#{model['grupo']}")
  end

  def today
    Time.current.in_time_zone(AiAgents::TurnInput::TIME_ZONE).to_date
  end
end
