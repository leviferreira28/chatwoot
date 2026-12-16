/* global axios */
import ApiClient from './ApiClient';

// The agent's assistant: a question with the panel's history, and confirmed actions
class AssistantAPI extends ApiClient {
  constructor() {
    super('assistant', { accountScoped: true });
  }

  status() {
    return axios.get(`${this.url}/status`);
  }

  chat({ messages, conversationId }) {
    return axios.post(`${this.url}/chat`, {
      messages,
      conversation_id: conversationId || undefined,
    });
  }

  execute({ tool, args, conversationId }) {
    return axios.post(`${this.url}/execute`, {
      tool,
      arguments: args,
      conversation_id: conversationId || undefined,
    });
  }

  tools() {
    return axios.get(`${this.url}/tools`);
  }
}

export default new AssistantAPI();
