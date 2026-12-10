export const HOLD_REASON_MAX_LENGTH = 120;

// i18n keys of the ready-made reasons offered when holding a conversation
export const HOLD_REASON_KEYS = [
  'CUSTOMER_REPLY',
  'EXTERNAL_RETURN',
  'TECHNICIAN',
  'OTHER_TEAM',
  'PAYMENT',
];

export const conversationHold = conversation =>
  conversation?.additional_attributes?.on_hold || null;
