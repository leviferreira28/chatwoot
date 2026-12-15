import { computed } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';

// "Grupos de permissão": what the agent may do in this account. Administrators may do
// everything; the others what their group allows (or the defaults, with no group), which
// the user payload lists as kz_<key> beside the role.
export function useKzPermissions() {
  const currentAccount = useMapGetter('getCurrentAccount');

  const permissions = computed(() => currentAccount.value?.permissions || []);
  const hasGroup = computed(() =>
    Boolean(currentAccount.value?.permission_group_id)
  );

  const can = key =>
    permissions.value.includes('administrator') ||
    permissions.value.includes(`kz_${key}`);

  return { can, hasGroup };
}
