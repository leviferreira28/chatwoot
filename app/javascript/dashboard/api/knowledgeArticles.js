/* global axios */
import ApiClient from './ApiClient';

// "Base de conhecimento": articles typed, read from files or from web pages
class KnowledgeArticlesAPI extends ApiClient {
  constructor() {
    super('knowledge_articles', { accountScoped: true });
  }

  uploadFile({ file, title }) {
    const data = new FormData();
    data.append('source', 'file');
    data.append('file', file);
    if (title) data.append('title', title);
    return axios.post(this.url, data);
  }

  importJson(file) {
    const data = new FormData();
    data.append('file', file);
    return axios.post(`${this.url}/import`, data);
  }

  bulkDelete(ids) {
    return axios.post(`${this.url}/bulk_delete`, { ids });
  }

  refresh(id) {
    return axios.post(`${this.url}/${id}/refresh`);
  }
}

export default new KnowledgeArticlesAPI();
