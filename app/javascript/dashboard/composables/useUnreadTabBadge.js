import { computed, watch } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import {
  setUnreadFaviconCount,
  titleWithCount,
} from 'dashboard/helper/AudioAlerts/faviconHelper';

const ACTIVE_STATUSES = ['open', 'pending'];

export const unreadConversationCount = conversations =>
  conversations.filter(
    conversation =>
      ACTIVE_STATUSES.includes(conversation.status) &&
      conversation.unread_count > 0
  ).length;

// Shows how many conversations have unread messages on the browser tab, in the title
// and on the favicon, as WhatsApp Web does
export function useUnreadTabBadge() {
  const conversations = useMapGetter('getAllConversations');
  const count = computed(() =>
    unreadConversationCount(conversations.value || [])
  );

  watch(
    count,
    value => {
      document.title = titleWithCount(document.title, value);
      setUnreadFaviconCount(value);
    },
    { immediate: true }
  );
}
