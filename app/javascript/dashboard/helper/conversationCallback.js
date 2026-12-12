// Pending return (retorno pendente): the customer is owed something, with what to return about
export const CALLBACK_NOTE_MAX_LENGTH = 200;

export const conversationCallback = conversation =>
  conversation?.additional_attributes?.callback || null;
