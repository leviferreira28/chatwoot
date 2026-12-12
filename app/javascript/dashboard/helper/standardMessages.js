// Standard messages of the account (Configurações > Mensagens padrão): the greeting offered
// to the agent who takes a conversation and the closing message used when it is closed
// with a farewell. Placeholders are filled in when the message is used.
export const STANDARD_MESSAGE_VARIABLES = [
  'saudacao',
  'nome_cliente',
  'nome_atendente',
  'protocolo',
];

const AFTERNOON_HOUR = 12;
const EVENING_HOUR = 18;

// Key of the "bom dia / boa tarde / boa noite" text for the hour
export const greetingPeriod = hour => {
  if (hour < AFTERNOON_HOUR) return 'MORNING';
  if (hour < EVENING_HOUR) return 'AFTERNOON';
  return 'EVENING';
};

const firstName = name => (name || '').trim().split(/\s+/)[0] || '';

// Customers saved only by their number have no name to greet them by
const greetableName = name =>
  /\d{6,}/.test(name || '') ? '' : firstName(name);

export const renderStandardMessage = (
  template,
  { greeting, contactName, agentName, protocol = '' }
) =>
  (template || '')
    .replace(/\{saudacao\}/g, greeting)
    .replace(/\{protocolo\}/g, protocol)
    .replace(/\{nome_cliente\}/g, greetableName(contactName))
    .replace(/\{nome_atendente\}/g, firstName(agentName))
    .replace(/ ,/g, ',')
    .replace(/,\s*([!.?])/g, '$1')
    .trim();
