# The fields of a term of adhesion filled from what the AI agent collected (gerar_contrato),
# as the n8n flow "Gerar Contrato via ZapSign" did: the kind of term comes from the offer's
# modelo_termo (or its category), values in reais go as "119,90", lists joined with " · "
# (apps with ", ") and yes/no as "Sim"/"Não". The agent sends everything as text; numbers
# and booleans are read leniently. A value the offer doesn't have stays empty.
class Zapsign::ContractData
  GROUP_BY_TERM = { 'TERMO_SCM_FIBRA' => 'scm', 'TERMO_COMBO_KZ_CONECTA' => 'combo', 'TERMO_KZMOVEL' => 'movel' }.freeze
  GROUP_BY_CATEGORY = {
    'RESIDENCIAL_PF' => 'scm', 'EMPRESARIAL_PJ' => 'scm', 'COMBO_INTERNET_5G_TV' => 'combo', 'KZMOVEL_AVULSO' => 'movel'
  }.freeze
  MONTHS = %w[janeiro fevereiro março abril maio junho julho agosto setembro outubro novembro dezembro].freeze

  CUSTOMER = %w[nome_cliente cpf_cnpj_cliente rg_ie_cliente data_nascimento_cliente telefone_cliente telefone_secundario_cliente
                email_cliente representante_legal_nome representante_legal_cpf_cnpj].freeze
  OFFER = %w[codigo_oferta versao_oferta nome_contrato descricao_oferta].freeze
  INTERNET = %w[tecnologia_acesso quantidade_pontos_conexao download_mbps upload_mbps franquia_trafego ip_contratado modalidade].freeze
  MOBILE = %w[plano_movel portabilidade_solicitada operadora_origem_portabilidade franquia_total_movel franquia_base_movel
              franquia_bonus_movel franquia_portabilidade_movel sms_mensais_movel apps_ilimitados_movel].freeze
  LOYALTY = %w[servicos_inclusos beneficios_inclusos equipamento_regime prazo_fidelidade_meses beneficio_fidelidade
               valor_beneficio_fidelidade multa_maxima_rescisao].freeze
  SALE = %w[forma_pagamento dia_vencimento autoriza_mensagens_publicitarias data_venda_descritivo].freeze

  # The variables of each kind of term, in the order of the n8n payloads
  VARIABLES = {
    'scm' => [*CUSTOMER, 'endereco_instalacao_cliente', 'endereco_cobranca_cliente', *OFFER, *INTERNET,
              'valor_mensal_contratado', 'valor_mensal_apos_promocao', 'descricao_promocao', *LOYALTY, *SALE],
    'combo' => [*CUSTOMER, 'endereco_instalacao_cliente', 'endereco_cobranca_cliente', *OFFER, 'valor_mensal_contratado',
                'valor_mensal_apos_promocao', 'descricao_promocao', *INTERNET, 'modalidade_movel', 'validade_ciclo_movel', *MOBILE,
                'valor_reposicao_chip', *LOYALTY, *SALE],
    'movel' => [*CUSTOMER, 'endereco_cobranca_cliente', *OFFER, 'modalidade_movel', 'valor_primeira_recarga', 'valor_recarga_mensal',
                'validade_ciclo_movel', 'descricao_promocao', *MOBILE, *SALE]
  }.freeze

  # The agent's parameter for a variable, when the names differ
  SOURCES = {
    'descricao_oferta' => 'descricao', 'beneficios_inclusos' => 'beneficios', 'plano_movel' => 'movel_nome_plano',
    'franquia_total_movel' => 'movel_franquia_total', 'franquia_base_movel' => 'movel_franquia_base',
    'franquia_bonus_movel' => 'movel_franquia_bonus', 'franquia_portabilidade_movel' => 'movel_franquia_portabilidade',
    'sms_mensais_movel' => 'movel_sms_mensais',
    'apps_ilimitados_movel' => 'movel_apps_ilimitados'
  }.freeze
  MONEY = { 'valor_mensal_contratado' => 'valor_mensal', 'valor_mensal_apos_promocao' => 'valor_mensal_apos_promocao',
            'valor_recarga_mensal' => 'valor_mensal', 'valor_beneficio_fidelidade' => 'valor_beneficio_fidelidade',
            'multa_maxima_rescisao' => 'multa_maxima_rescisao', 'valor_reposicao_chip' => 'movel_reposicao_chip_valor' }.freeze
  YES_NO = %w[portabilidade_solicitada autoriza_mensagens_publicitarias].freeze
  LISTS = { 'servicos_inclusos' => ' · ', 'beneficios_inclusos' => ' · ', 'apps_ilimitados_movel' => ', ' }.freeze

  def self.group_for(term, category)
    GROUP_BY_TERM[term.to_s.strip.upcase] || GROUP_BY_CATEGORY[category.to_s.strip.upcase]
  end

  # "23 de dezembro de 2026"
  def self.long_date(date)
    "#{date.day} de #{MONTHS[date.month - 1]} de #{date.year}"
  end

  pattr_initialize :arguments, :group

  # [{ 'variable' => '{{nome_cliente}}', 'value' => 'Maria' }]
  def answers
    VARIABLES.fetch(group).map { |variable| { 'variable' => "{{#{variable}}}", 'value' => value(variable).to_s } }
  end

  private

  def value(variable)
    raw = arguments[SOURCES[variable] || variable]
    return money(arguments[MONEY[variable]]) if MONEY.key?(variable)
    return yes_no(raw) if YES_NO.include?(variable)
    return list(raw, LISTS[variable]) if LISTS.key?(variable)

    mobile_value(variable) || text(raw)
  end

  # The mobile fields with a default, as in n8n
  def mobile_value(variable)
    case variable
    when 'modalidade_movel'
      text(arguments['movel_modalidade']).presence || mobile_mode
    when 'validade_ciclo_movel'
      mobile_validity
    when 'valor_primeira_recarga'
      money(arguments['movel_primeira_recarga_valor'].presence || arguments['valor_mensal'])
    end
  end

  # Days of the mobile cycle: the first top-up's for Móvel avulso, the plan's for Combo
  def mobile_validity
    field = group == 'movel' ? 'movel_primeira_recarga_validade_dias' : 'movel_validade_ciclo_dias'
    text(arguments[field]).presence || '30'
  end

  # Móvel avulso falls back to the offer's modalidade, as in n8n
  def mobile_mode
    return 'Controle' unless group == 'movel'

    text(arguments['modalidade']).presence || 'Pré-pago Controle'
  end

  def text(raw)
    value = raw.is_a?(Float) && raw == raw.to_i ? raw.to_i : raw
    value.to_s.strip.then { |result| %w[null undefined].include?(result) ? '' : result }
  end

  # 119.9, "119,90", "R$ 1.119,90" => "119,90" / "1119,90"
  def money(raw)
    number = text(raw).delete('R$ ')
    number = number.delete('.') if number.include?(',')
    number = number.tr(',', '.')
    number.match?(/\A\d+(\.\d+)?\z/) ? format('%<value>.2f', value: number.to_f).tr('.', ',') : ''
  end

  def yes_no(raw)
    %w[true 1 sim yes].include?(text(raw).downcase) ? 'Sim' : 'Não'
  end

  def list(raw, separator)
    items = raw.is_a?(Array) ? raw : text(raw).split(/[,;]/)
    items.map { |item| text(item) }.compact_blank.join(separator)
  end
end
