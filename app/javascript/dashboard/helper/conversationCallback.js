// Pending return (retorno pendente): the customer is owed something, with what to return
// about and, when it comes from an appointment (Agendamentos), when

export const conversationCallback = conversation =>
  conversation?.additional_attributes?.callback || null;

// Past its scheduled time (red); before it, or without a time, it is still on schedule
export const isCallbackLate = (callback, nowMs = Date.now()) =>
  Boolean(callback?.due_at) && callback.due_at * 1000 <= nowMs;
