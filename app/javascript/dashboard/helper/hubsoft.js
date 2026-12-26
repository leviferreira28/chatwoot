export const SEARCH_TYPES = [
  'cpf_cnpj',
  'telefone',
  'nome_razaosocial',
  'codigo_cliente',
];
// Payment promise: 1 up to the most days set in Settings › Integrations › HubSoft
export const promiseDayOptions = maxDays =>
  Array.from({ length: Math.max(1, maxDays || 1) }, (_, index) => index + 1);
// Tabs of the conversation side bar that show HubSoft data
export const HUBSOFT_SECTIONS = Object.freeze({
  CUSTOMER: 'customer',
  FINANCE: 'finance',
  SUPPORT: 'support',
  NETWORK: 'network',
  LEAD: 'lead',
});
// Conversation attribute with the HubSoft service (id_cliente_servico) in question
export const SELECTED_SERVICE_ATTRIBUTE = 'hubsoft_servico_id';
// The CPF/CNPJ of the registration the AI identified (even with no service chosen, as in a new
// order): the conversation's lookup searches it when no service is saved
export const DOCUMENT_ATTRIBUTE = 'cpf_cnpj';

// "Rua A, 161 - Centro": services are told apart by their address; the plan name only
// when HubSoft has no address for the service
// The service id first, as the team quotes it to HubSoft, then where it is
export const serviceOptionLabel = service => {
  const place = service.address_short || service.address || service.plan || '';
  return service.id ? `${service.id} · ${place}` : place;
};

const currency = new Intl.NumberFormat('pt-BR', {
  style: 'currency',
  currency: 'BRL',
});

export const formatCurrency = value => currency.format(Number(value) || 0);

// HubSoft sends dates as YYYY-MM-DD
export const formatDueDate = date => {
  const [year, month, day] = String(date || '').split('-');
  return year && month && day ? `${day}/${month}/${year}` : date || '';
};

// HubSoft status keys look like servico_habilitado, servico_suspenso, servico_cancelado…
export const statusClass = statusKey => {
  const key = statusKey || '';
  if (key.includes('habilitado')) return 'bg-n-teal-9/10 text-n-teal-11';
  if (/cancel|bloque/.test(key)) return 'bg-n-ruby-9/10 text-n-ruby-11';
  if (key.includes('suspen')) return 'bg-n-amber-9/10 text-n-amber-11';
  return 'bg-n-alpha-2 text-n-slate-11';
};

// HubSoft marks late invoices with the status "vencido"
export const isOverdue = invoice =>
  String(invoice?.status || '')
    .toLowerCase()
    .startsWith('vencid');

// Suspended services (suspenso_debito, suspenso_parcialmente, suspenso_pedido_cliente)
// are the ones the trust unlock releases
export const isSuspended = service =>
  String(service?.status_key || '').includes('suspen');

// HubSoft answers (unlock, CPE restart, ticket) stay longer and can be closed, so the agent
// has time to read them
export const HUBSOFT_RESULT_ALERT = { duration: 10000, closable: true };

const DAY_MS = 24 * 60 * 60 * 1000;

// HubSoft sends due dates as DD/MM/YYYY (sometimes YYYY-MM-DD): both as YYYY-MM-DD, so they
// sort and count days
const isoDueDate = date => {
  const match = String(date || '').match(/^(\d{2})\/(\d{2})\/(\d{4})$/);
  return match ? `${match[3]}-${match[2]}-${match[1]}` : String(date || '');
};

// What a suspended service owes: overdue invoices, their total and the oldest one with its
// days overdue, an estimate of how long the service is suspended (HubSoft's API gives no
// suspension date)
export const debtSummary = (invoices, today = new Date()) => {
  const overdue = (invoices || []).filter(isOverdue);
  const oldest = overdue
    .map(invoice => isoDueDate(invoice.due_date))
    .filter(Boolean)
    .sort()[0];
  const daysOverdue = oldest
    ? Math.max(
        0,
        Math.floor(
          (Date.UTC(today.getFullYear(), today.getMonth(), today.getDate()) -
            Date.parse(`${oldest}T00:00:00Z`)) /
            DAY_MS
        )
      )
    : 0;
  return {
    overdueCount: overdue.length,
    overdueTotal: overdue.reduce(
      (sum, invoice) => sum + (Number(invoice.amount) || 0),
      0
    ),
    oldestDueDate: oldest || '',
    daysOverdue,
  };
};

// "↓ 60 Mb · ↑ 30 Mb": the plan's speeds from HubSoft, empty when it has none
export const planSpeeds = service =>
  [
    service?.download && `↓ ${service.download}`,
    service?.upload && `↑ ${service.upload}`,
  ]
    .filter(Boolean)
    .join(' · ');

// A phone as DDD and its last 8 digits, without +55 or the ninth digit, so the same number
// written in different ways compares equal
const phoneKey = phone => {
  let digits = String(phone || '').replace(/\D/g, '');
  if (digits.length >= 12 && digits.startsWith('55')) digits = digits.slice(2);
  if (digits.length < 8) return null;
  return {
    ddd: digits.length >= 10 ? digits.slice(0, 2) : '',
    local: digits.slice(-8),
  };
};

// Whether the conversation's number is one of the registration's phones; true when there is
// nothing to compare, so the warning only shows for a real difference
export const phoneInRegistration = (contactPhone, phones) => {
  const contact = phoneKey(contactPhone);
  const registered = (phones || []).map(phoneKey).filter(Boolean);
  if (!contact || !registered.length) return true;
  return registered.some(
    item =>
      item.local === contact.local &&
      (!item.ddd || !contact.ddd || item.ddd === contact.ddd)
  );
};
