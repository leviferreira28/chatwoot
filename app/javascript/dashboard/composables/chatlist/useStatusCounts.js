import { onBeforeUnmount, ref, watch } from 'vue';
import { debounce } from '@chatwoot/utils';
import ConversationApi from 'dashboard/api/inbox/conversation';

// Milliseconds to wait before counting again, so a burst of conversation updates asks once
const REFRESH_DELAY = 2000;

// The counts of one conversation status (mine, unassigned, all) for the tabs of another
// status: "Automação" (pending) while Andamento is open, and Andamento/Espera (open) while
// Automação or Fechados is open. They count again when the open tab's counts change, which
// happens on every conversation event of the account.
export function useStatusCounts({ status, filters, changes }) {
  const counts = ref({ mineCount: 0, unAssignedCount: 0, allCount: null });

  const load = async () => {
    try {
      const { data } = await ConversationApi.meta({
        ...filters.value,
        status,
        assigneeType: 'all',
      });
      counts.value = {
        mineCount: data.meta.mine_count,
        unAssignedCount: data.meta.unassigned_count,
        allCount: data.meta.all_count,
      };
    } catch {
      // Keeps the last counts; the tabs work without them
    }
  };
  const refresh = debounce(load, REFRESH_DELAY, false);

  watch(filters, load, { immediate: true, deep: true });
  watch(changes, refresh, { deep: true });
  onBeforeUnmount(() => refresh.cancel?.());

  return { counts };
}
