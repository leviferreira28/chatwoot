// "Retomar conversa parada" of an AI agent (AiAgentFollowup on the server): the same
// defaults as the n8n follow-up flow
export const FOLLOWUP_DEFAULTS = {
  ativo: false,
  primeira_min: 30,
  segunda_min: 30,
  encerrar_min: 20,
  inicio: 8,
  fim: 19,
};

export const FOLLOWUP_MINUTES = { min: 5, max: 720 };

export const followupOf = agent => ({
  ...FOLLOWUP_DEFAULTS,
  ...(agent.followup || {}),
});

// Minutes from the AI's last message until the conversation is closed without an answer
export const followupTotal = followup =>
  Number(followup.primeira_min) +
  Number(followup.segunda_min) +
  Number(followup.encerrar_min);

// The inactivity auto-resolve closes the conversation before the follow-up ends
export const autoResolveCutsFollowup = (followup, autoResolveAfter) =>
  Boolean(followup.ativo) &&
  Number(autoResolveAfter) > 0 &&
  Number(autoResolveAfter) < followupTotal(followup);
