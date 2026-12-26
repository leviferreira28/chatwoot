import { computed, ref } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import { useAdmin } from 'dashboard/composables/useAdmin';

// "Ver todos" of the conversation list: kept for the page visit only, so it starts off on
// every login or reload
export const showTeamConversations = ref(false);

// Only administrators and team supervisors ("Monitorar setor") may turn it on
export function useTeamView() {
  const { isAdmin } = useAdmin();
  const currentUser = useMapGetter('getCurrentUser');
  const accountId = useMapGetter('getCurrentAccountId');

  const canSeeTeamView = computed(
    () =>
      isAdmin.value ||
      Boolean(
        currentUser.value?.accounts?.find(
          account => account.id === accountId.value
        )?.team_supervisor
      )
  );

  return { canSeeTeamView, showTeamConversations };
}
