/* global axios */
import ApiClient from './ApiClient';

// Transfer to another inbox, scheduled messages, forwarding, the AI log and conversations
// started from a phone number
class ConversationToolsAPI extends ApiClient {
  constructor() {
    super('conversations', { accountScoped: true });
  }

  transferInbox(conversationId, inboxId) {
    return axios.post(`${this.url}/${conversationId}/inbox_transfer`, {
      inbox_id: inboxId,
    });
  }

  scheduledMessages(conversationId) {
    return axios.get(`${this.url}/${conversationId}/scheduled_messages`);
  }

  scheduleMessage(conversationId, { content, sendAt }) {
    return axios.post(`${this.url}/${conversationId}/scheduled_messages`, {
      content,
      send_at: sendAt,
    });
  }

  cancelScheduledMessage(conversationId, id) {
    return axios.delete(
      `${this.url}/${conversationId}/scheduled_messages/${id}`
    );
  }

  forward(conversationId, { messageIds, contactIds, inboxId }) {
    return axios.post(`${this.url}/${conversationId}/forward`, {
      message_ids: messageIds,
      contact_ids: contactIds,
      inbox_id: inboxId,
    });
  }

  sendInteractive(conversationId, { content, contentType, contentAttributes }) {
    return axios.post(`${this.url}/${conversationId}/messages`, {
      content,
      content_type: contentType,
      content_attributes: contentAttributes,
    });
  }

  askAi(conversationId, { messageId, question }) {
    return axios.post(`${this.url}/${conversationId}/ask_ai`, {
      message_id: messageId,
      question,
    });
  }

  markMessage(conversationId, { messageId, kind, active }) {
    return axios.post(`${this.url}/${conversationId}/message_marks`, {
      message_id: messageId,
      kind,
      active,
    });
  }

  aiLogs(conversationId) {
    return axios.get(`${this.url}/${conversationId}/ai_logs`);
  }

  quickStart({
    inboxId,
    phoneNumber,
    name,
    teamId,
    message,
    status,
    keepNumber,
  }) {
    return axios.post(`${this.baseUrl()}/quick_conversations`, {
      inbox_id: inboxId,
      phone_number: phoneNumber,
      name,
      team_id: teamId,
      message,
      status,
      keep_number: keepNumber,
    });
  }

  searchMessages(conversationId, query) {
    return axios.get(`${this.url}/${conversationId}/message_search`, {
      params: { q: query },
    });
  }

  // Other conversations of the same phone number in the last days, and of the other
  // phones of the selected HubSoft customer; with serviceId, only those about that service
  recurrence(conversationId, days, { phones = [], serviceId = null } = {}) {
    return axios.get(`${this.url}/${conversationId}/recurrence`, {
      params: { days, phones, service_id: serviceId || undefined },
    });
  }

  // Back to the queue (Espera) of the team the conversation first came to
  returnToQueue(conversationId, reason) {
    return axios.post(`${this.url}/${conversationId}/queue_return`, { reason });
  }

  // "Iniciar atendimento" of a conversation that came by distribution or transfer
  accept(conversationId) {
    return axios.post(`${this.url}/${conversationId}/acceptance`);
  }

  // "Fidelizar cliente": keep the customer for the conversation's agent when it closes
  markLoyalty(conversationId) {
    return axios.post(`${this.url}/${conversationId}/loyalty_mark`);
  }

  unmarkLoyalty(conversationId) {
    return axios.delete(`${this.url}/${conversationId}/loyalty_mark`);
  }

  hold(conversationId, reason) {
    return axios.post(`${this.url}/${conversationId}/hold`, { reason });
  }

  releaseHold(conversationId) {
    return axios.delete(`${this.url}/${conversationId}/hold`);
  }

  flagCallback(conversationId, note) {
    return axios.post(`${this.url}/${conversationId}/callback`, { note });
  }

  clearCallback(conversationId) {
    return axios.delete(`${this.url}/${conversationId}/callback`);
  }
}

export default new ConversationToolsAPI();
