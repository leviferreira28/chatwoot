/* global axios */
import ApiClient from './ApiClient';

// "Times do canal" (administrators): the teams whose members attend the channel
class InboxTeamsAPI extends ApiClient {
  constructor() {
    super('inboxes', { accountScoped: true });
  }

  update(inboxId, teamIds) {
    return axios.patch(`${this.url}/${inboxId}/teams`, { team_ids: teamIds });
  }
}

export default new InboxTeamsAPI();
