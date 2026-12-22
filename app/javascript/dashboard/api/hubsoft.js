/* global axios */
import ApiClient from './ApiClient';

class HubsoftAPI extends ApiClient {
  constructor() {
    super('hubsoft', { accountScoped: true });
  }

  customers({ conversationId, busca, termo }) {
    return axios.get(`${this.url}/customers`, {
      params: { conversation_id: conversationId, busca, termo },
    });
  }

  invoices(serviceId) {
    return axios.get(`${this.url}/invoices`, {
      params: { service_id: serviceId },
    });
  }

  status() {
    return axios.get(`${this.url}/status`);
  }

  tickets(serviceId, { open = false } = {}) {
    return axios.get(`${this.url}/tickets`, {
      params: { service_id: serviceId, open },
    });
  }

  ticketTypes() {
    return axios.get(`${this.url}/ticket_types`);
  }

  // Rewrites an open atendimento's description, closing it when asked
  updateTicket({ conversationId, ticketId, description, close }) {
    return axios.post(`${this.url}/update_ticket`, {
      conversation_id: conversationId,
      ticket_id: ticketId,
      description,
      close,
    });
  }

  // The AI's description of the whole conversation, in sections, for the HubSoft record
  ticketSummary(conversationId) {
    return axios.post(`${this.url}/ticket_summary`, {
      conversation_id: conversationId,
    });
  }

  createTicket({
    serviceId,
    ticketTypeId,
    description,
    closingDescription,
    openOrder,
    closed,
    skipPending,
    conversationId,
  }) {
    return axios.post(`${this.url}/create_ticket`, {
      service_id: serviceId,
      ticket_type_id: ticketTypeId,
      description,
      closing_description: closingDescription,
      open_order: openOrder,
      closed,
      skip_pending: skipPending,
      conversation_id: conversationId,
    });
  }

  // Lookups of the side tabs (Api::V1::Accounts::HubsoftReportsController)
  connectionLog(login) {
    return axios.get(`${this.reportsUrl}/connection_log`, {
      params: { login },
    });
  }

  paidInvoices(serviceId) {
    return axios.get(`${this.reportsUrl}/paid_invoices`, {
      params: { service_id: serviceId },
    });
  }

  // { address: { endereco, numero, bairro, cidade, estado } } or { latitude, longitude }
  viability(query) {
    return axios.post(`${this.reportsUrl}/viability`, query);
  }

  get reportsUrl() {
    return this.url.replace(/hubsoft$/, 'hubsoft_reports');
  }

  sendInvoicePdf({ serviceId, invoiceId, conversationId, caption }) {
    return axios.post(`${this.url}/send_invoice_pdf`, {
      service_id: serviceId,
      invoice_id: invoiceId,
      conversation_id: conversationId,
      caption,
    });
  }

  rebootCpe({ serviceId, conversationId }) {
    return axios.post(`${this.url}/reboot_cpe`, {
      service_id: serviceId,
      conversation_id: conversationId,
    });
  }

  trustUnlock({ serviceId, days, conversationId }) {
    return axios.post(`${this.url}/trust_unlock`, {
      service_id: serviceId,
      days,
      conversation_id: conversationId,
    });
  }
}

export default new HubsoftAPI();
