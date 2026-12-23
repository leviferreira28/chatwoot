/* global axios */
import ApiClient from './ApiClient';

// "Arquivar caixa" / "Restaurar" (administrators)
class InboxArchiveAPI extends ApiClient {
  constructor() {
    super('inboxes', { accountScoped: true });
  }

  update(inboxId, archived) {
    return axios.patch(`${this.url}/${inboxId}/archive`, { archived });
  }
}

export default new InboxArchiveAPI();
