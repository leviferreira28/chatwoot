import ApiClient from './ApiClient';

// Connection status of every channel of the account ("Canais / Sessões")
class ChannelSessionsAPI extends ApiClient {
  constructor() {
    super('channel_sessions', { accountScoped: true });
  }
}

export default new ChannelSessionsAPI();
