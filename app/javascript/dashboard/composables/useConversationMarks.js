import { computed } from 'vue';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { useMapGetter } from 'dashboard/composables/store';

// Like WhatsApp, a few conversations can be pinned to the top of the list
export const MAX_PINNED_CONVERSATIONS = 5;
const MAX_STARRED_CONVERSATIONS = 200;

// Conversations an agent pinned to the top of the list or starred, kept in their own UI
// settings per account (conversation numbers repeat across accounts)
export function useConversationMarks() {
  const { uiSettings, updateUISettings } = useUISettings();
  const accountId = useMapGetter('getCurrentAccountId');

  const keyFor = kind => `${kind}_conversations_${accountId.value}`;
  const read = kind => uiSettings.value[keyFor(kind)] || [];

  const pinnedIds = computed(() => read('pinned'));
  const starredIds = computed(() => read('starred'));

  const isPinned = id => pinnedIds.value.includes(id);
  const isStarred = id => starredIds.value.includes(id);

  // Returns false when the pin limit is reached
  const togglePin = id => {
    if (isPinned(id)) {
      updateUISettings({
        [keyFor('pinned')]: pinnedIds.value.filter(item => item !== id),
      });
      return true;
    }
    if (pinnedIds.value.length >= MAX_PINNED_CONVERSATIONS) return false;
    updateUISettings({ [keyFor('pinned')]: [id, ...pinnedIds.value] });
    return true;
  };

  const toggleStar = id => {
    const next = isStarred(id)
      ? starredIds.value.filter(item => item !== id)
      : [id, ...starredIds.value].slice(0, MAX_STARRED_CONVERSATIONS);
    updateUISettings({ [keyFor('starred')]: next });
  };

  return {
    pinnedIds,
    starredIds,
    isPinned,
    isStarred,
    togglePin,
    toggleStar,
  };
}

// Pinned conversations first, in the order they were pinned (newest pin on top); the
// rest keep their order
export const sortPinnedFirst = (conversations, pinnedIds) => {
  if (!pinnedIds.length) return conversations;
  const rank = id => {
    const index = pinnedIds.indexOf(id);
    return index === -1 ? pinnedIds.length : index;
  };
  return conversations
    .map((conversation, position) => ({ conversation, position }))
    .sort(
      (first, second) =>
        rank(first.conversation.id) - rank(second.conversation.id) ||
        first.position - second.position
    )
    .map(item => item.conversation);
};
