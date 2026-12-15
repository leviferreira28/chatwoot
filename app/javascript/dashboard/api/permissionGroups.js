import ApiClient from './ApiClient';

// "Grupos de permissão": groups, their permissions and members (administrators)
class PermissionGroupsAPI extends ApiClient {
  constructor() {
    super('permission_groups', { accountScoped: true });
  }
}

export default new PermissionGroupsAPI();
