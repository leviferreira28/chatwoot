/* global axios */
import ApiClient from './ApiClient';

class MediaBackupSettingAPI extends ApiClient {
  constructor() {
    super('media_backup_setting', { accountScoped: false });
  }

  show() {
    return axios.get(this.url);
  }

  save(setting) {
    return axios.patch(this.url, { media_backup_setting: setting });
  }

  test() {
    return axios.post(`${this.url}/test`);
  }

  run() {
    return axios.post(`${this.url}/run`);
  }
}

export default new MediaBackupSettingAPI();
