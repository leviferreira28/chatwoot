// Pending return (retorno pendente): the customer is owed something, with what to return
// about and, when it comes from an appointment (Agendamentos), when

export const conversationCallback = conversation =>
  conversation?.additional_attributes?.callback || null;
