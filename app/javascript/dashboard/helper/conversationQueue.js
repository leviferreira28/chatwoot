// A conversation still waiting in the queue ("Espera": open without an agent), with the
// bot ("Automação": pending) or waiting for the agent it reached by distribution or transfer
// to start it ("Iniciar atendimento") can be read but not answered yet
export const QUEUE_STATES = {
  WAITING: 'waiting',
  AUTOMATION: 'automation',
  AWAITING_ACCEPT: 'awaiting_accept',
};

export const AWAITING_ACCEPT_KEY = 'awaiting_accept';

export const isAwaitingAccept = conversation =>
  Boolean(conversation?.additional_attributes?.[AWAITING_ACCEPT_KEY]);

export const queueState = conversation => {
  if (!conversation?.id) return null;
  if (conversation.status === 'pending') return QUEUE_STATES.AUTOMATION;
  if (conversation.status === 'open' && !conversation.meta?.assignee) {
    return QUEUE_STATES.WAITING;
  }
  if (conversation.status === 'open' && isAwaitingAccept(conversation)) {
    return QUEUE_STATES.AWAITING_ACCEPT;
  }
  return null;
};

// Seconds left for the agent to start a conversation with a time limit, and whether it is in
// its last 30% (shown in red, as Opa! Suite's countdown). Null without a time limit.
const URGENT_SHARE = 0.3;

export const acceptCountdown = (conversation, nowSeconds) => {
  const awaiting = conversation?.additional_attributes?.[AWAITING_ACCEPT_KEY];
  if (!awaiting?.expires_at) return null;
  const total = Math.max(1, awaiting.expires_at - awaiting.since);
  const remaining = Math.max(0, awaiting.expires_at - nowSeconds);
  return { remaining, urgent: remaining <= total * URGENT_SHARE };
};

export const formatCountdown = seconds => {
  const minutes = Math.floor(seconds / 60);
  const rest = String(seconds % 60).padStart(2, '0');
  return `${minutes}:${rest}`;
};
