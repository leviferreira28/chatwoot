// A conversation still waiting in the queue ("Espera": open without an agent) or with the
// bot ("Automação": pending) can be read but not answered until someone takes it
export const QUEUE_STATES = {
  WAITING: 'waiting',
  AUTOMATION: 'automation',
};

export const queueState = conversation => {
  if (!conversation?.id) return null;
  if (conversation.status === 'pending') return QUEUE_STATES.AUTOMATION;
  if (conversation.status === 'open' && !conversation.meta?.assignee) {
    return QUEUE_STATES.WAITING;
  }
  return null;
};
