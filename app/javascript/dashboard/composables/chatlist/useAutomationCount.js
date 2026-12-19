import { onBeforeUnmount, ref, watch } from 'vue';
import { debounce } from '@chatwoot/utils';
import ConversationApi from 'dashboard/api/inbox/conversation';

// Seconds to wait before counting again, so a burst of conversation updates asks once
const REFRESH_DELAY = 2000;

// How many conversations are in "Automação" (pending: with the AI or a bot), for the tab's
// counter while another tab is open. It counts again when the open tab's counts change,
// which happens on every conversation event of the account.
export function useAutomationCount({ filters, changes }) {
  const count = ref(null);

  const load = async () => {
    try {
      const { data } = await ConversationApi.meta({
        ...filters.value,
        status: 'pending',
        assigneeType: 'all',
      });
      count.value = data.meta.all_count;
    } catch {
      // Keeps the last count; the tab works without it
    }
  };
  const refresh = debounce(load, REFRESH_DELAY, false);

  watch(filters, load, { immediate: true, deep: true });
  watch(changes, refresh, { deep: true });
  onBeforeUnmount(() => refresh.cancel?.());

  return { count };
}
