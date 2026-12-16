/* global axios */
import ApiClient from './ApiClient';

// "Servidores MCP": outside tools for the agent's assistant
class McpServersAPI extends ApiClient {
  constructor() {
    super('mcp_servers', { accountScoped: true });
  }

  sync(id) {
    return axios.post(`${this.url}/${id}/sync`);
  }
}

export default new McpServersAPI();
