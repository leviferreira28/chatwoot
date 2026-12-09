// Brazilian numbers come with or without +55 and with or without the mobile 9;
// the last 8 digits are enough to find the contact
export const CONTACT_MATCH_DIGITS = 8;
export const DTMF_KEYS = [
  '1',
  '2',
  '3',
  '4',
  '5',
  '6',
  '7',
  '8',
  '9',
  '*',
  '0',
  '#',
];

export const CALL_STATES = {
  IDLE: 'idle',
  INCOMING: 'incoming',
  CALLING: 'calling',
  IN_CALL: 'in_call',
};

export const CONSULT_STATES = {
  NONE: 'none',
  CALLING: 'calling',
  TALKING: 'talking',
};

export const CONNECTION_STATES = {
  NOT_CONFIGURED: 'not_configured',
  CONNECTING: 'connecting',
  REGISTERED: 'registered',
  DISCONNECTED: 'disconnected',
  FAILED: 'failed',
};

export const onlyDigits = value => String(value || '').replace(/[^\d*#]/g, '');

// +55 75 99999-0000 → 75999990000 when the PBX expects national numbers
export const normalizeDialNumber = (rawNumber, stripPrefix = '') => {
  const hasPlus = String(rawNumber || '')
    .trim()
    .startsWith('+');
  const digits = onlyDigits(rawNumber);
  if (hasPlus && stripPrefix && digits.startsWith(stripPrefix)) {
    return digits.slice(stripPrefix.length);
  }
  return digits;
};

export const contactSearchKey = rawNumber => {
  const digits = onlyDigits(rawNumber).replace(/[*#]/g, '');
  return digits.length >= CONTACT_MATCH_DIGITS
    ? digits.slice(-CONTACT_MATCH_DIGITS)
    : '';
};

export const formatCallDuration = totalSeconds => {
  const seconds = Math.max(0, Math.floor(totalSeconds));
  const minutes = Math.floor(seconds / 60);
  return `${String(minutes).padStart(2, '0')}:${String(seconds % 60).padStart(2, '0')}`;
};
