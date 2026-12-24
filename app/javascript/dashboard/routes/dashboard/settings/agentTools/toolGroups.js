// How the Tools screen organizes each integration: sections by subject, each with its tools
// and the rules that affect them, so every rule sits beside the tools it changes. Tools of
// an integration without sections (or left out of them) go to the section "outras".
export const GENERAL_RULES = [
  'tentativas_por_ferramenta',
  'pausa_baloes_ms',
  'espera_juntar_segundos',
  'historico_mensagens',
];

export const OTHER_SECTION = 'outras';

export const SECTIONS_BY_INTEGRATION = {
  hubsoft: [
    {
      key: 'identificacao',
      tools: [
        'obter_cliente_telefone',
        'obter_cliente_cpf_cnpj',
        'selecionar_contrato',
      ],
      numbers: ['max_contratos'],
      extras: [],
    },
    {
      key: 'financeiro',
      tools: [
        'listar_faturas_cliente',
        'enviar_fatura_cliente',
        'desbloqueio_confianca',
      ],
      numbers: [
        'faturas_dias_atras',
        'faturas_dias_a_frente',
        'desbloqueio_dias',
      ],
      extras: [],
    },
    {
      key: 'suporte',
      tools: ['diagnostico_conexao', 'reiniciar_cpe', 'enviar_login_kzplay'],
      numbers: ['reinicios_por_atendimento'],
      extras: ['kzplay_termos'],
    },
    {
      key: 'vendas',
      tools: [
        'viabilidade_instalacao_endereco',
        'viabilidade_instalacao_coordenadas',
        'cadastro_prospect',
      ],
      numbers: ['viabilidade_raio'],
      extras: ['id_crm', 'vencimentos', 'google_maps_key'],
    },
  ],
  contratos: [
    {
      key: 'contratos',
      tools: ['gerar_contrato'],
      numbers: [],
      extras: ['contratos'],
    },
  ],
};

// The sections of one integration with its tools in them, empty sections left out
export const sectionsFor = (integration, tools) => {
  const sections = SECTIONS_BY_INTEGRATION[integration] || [];
  const placed = sections.flatMap(section => section.tools);
  const result = sections.map(section => ({
    ...section,
    tools: section.tools
      .map(name => tools.find(tool => tool.name === name))
      .filter(Boolean),
  }));
  const others = tools.filter(tool => !placed.includes(tool.name));
  if (others.length) {
    result.push({ key: OTHER_SECTION, tools: others, numbers: [], extras: [] });
  }
  return result.filter(section => section.tools.length);
};
