// Which rules of the Tools screen belong to every tool ("Geral") and which to the tools
// of one integration, so each integration tab shows only its own
export const GENERAL_GROUP = 'geral';

export const RULES_BY_GROUP = {
  [GENERAL_GROUP]: ['tentativas_por_ferramenta'],
  hubsoft: [
    'desbloqueio_dias',
    'max_contratos',
    'reinicios_por_atendimento',
    'faturas_dias_atras',
    'faturas_dias_a_frente',
    'viabilidade_raio',
  ],
};

// Integrations with settings beyond numbers (KzPlay words, registration, Google Maps key)
export const GROUPS_WITH_EXTRAS = ['hubsoft'];

export const hasRules = group =>
  Boolean(RULES_BY_GROUP[group]?.length) || GROUPS_WITH_EXTRAS.includes(group);
