export const SEARCH_TYPES = [
  'cpf_cnpj',
  'telefone',
  'nome_razaosocial',
  'codigo_cliente',
];
export const TRUST_UNLOCK_DAYS = [1, 2, 3];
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

// "Rua A, 161 - Centro": services are told apart by their address; the plan name only
// when HubSoft has no address for the service
export const serviceOptionLabel = service =>
  service.address_short || service.address || service.plan || '';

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

// A HubSoft atendimento still in progress: any status but the closing ones
const CLOSED_TICKET_STATUS = /fechad|finaliz|conclu|resolvid|cancel|encerrad/i;
export const isOpenTicket = ticket =>
  !CLOSED_TICKET_STATUS.test(ticket?.status || '');
