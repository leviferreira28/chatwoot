import ApiClient from './ApiClient';

// "Filtros de mensagens": customer messages that never reach the AI agents
class AiAgentFiltersAPI extends ApiClient {
  constructor() {
    super('ai_agent_filters', { accountScoped: true });
  }
}

export default new AiAgentFiltersAPI();
