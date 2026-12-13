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
