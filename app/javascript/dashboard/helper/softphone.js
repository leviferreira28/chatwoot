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

const BRAZIL_CODE = '55';
const NATIONAL_WITHOUT_NINTH_DIGIT = 10;
// Brazilian mobile numbers start with 6 to 9 after the area code
const MOBILE_FIRST_DIGIT = /^[6-9]$/;

// +55 75 99251-1474 → 75992511474 (area code and number). Mobile numbers saved before
// the ninth digit (+55 75 9251-1474, as WhatsApp often keeps them) get it back.
export const nationalNumber = rawNumber => {
  const digits = String(rawNumber || '').replace(/\D/g, '');
  const national =
    digits.startsWith(BRAZIL_CODE) && digits.length > 11
      ? digits.slice(BRAZIL_CODE.length)
      : digits;
  if (
    national.length === NATIONAL_WITHOUT_NINTH_DIGIT &&
    MOBILE_FIRST_DIGIT.test(national[2])
  ) {
    return `${national.slice(0, 2)}9${national.slice(2)}`;
  }
  return national;
};

// Ordinary call through the PBX trunk: 0 + area code + number (075992511474)
export const sipDialNumber = rawNumber => {
  const national = nationalNumber(rawNumber);
  return national ? `0${national}` : '';
};

// Call to the customer's WhatsApp through the PBX route: the route identifier set in the
// phone integration + area code + number (5149 → 514975992511474)
export const whatsappDialNumber = (rawNumber, routePrefix) => {
  const national = nationalNumber(rawNumber);
  const prefix = String(routePrefix || '').replace(/\D/g, '');
  return national && prefix ? `${prefix}${national}` : '';
};

// The ways to call a customer: the phone line, and WhatsApp when the PBX has the route
export const customerCallOptions = (rawNumber, routePrefix) =>
  [
    { key: 'PHONE', icon: 'i-lucide-phone', number: sipDialNumber(rawNumber) },
    {
      key: 'WHATSAPP',
      icon: 'i-ri-whatsapp-line',
      number: whatsappDialNumber(rawNumber, routePrefix),
    },
  ].filter(option => option.number);

// The phone line and WhatsApp through each given channel whose PBX route is set
// ("WhatsApp — canal X"). A number typed on the keypad dials the phone line as typed.
export const customerCallOptionsByChannel = (
  rawNumber,
  channels,
  { dialAsTyped = false } = {}
) => {
  const typed = String(rawNumber || '').replace(/\D/g, '');
  const phone = dialAsTyped
    ? [{ key: 'PHONE', icon: 'i-lucide-phone', number: typed }]
    : customerCallOptions(rawNumber, '');
  const customerNumber = dialAsTyped ? typed.replace(/^0+/, '') : rawNumber;
  const whatsapp = channels.flatMap(channel =>
    customerCallOptions(customerNumber, channel.route)
      .filter(option => option.key === 'WHATSAPP')
      .map(option => ({
        ...option,
        key: `WHATSAPP-${channel.id}`,
        channelName: channel.name,
      }))
  );
  return [...phone, ...whatsapp];
};
