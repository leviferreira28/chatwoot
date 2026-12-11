import { nextTick } from 'vue';
import { useStore } from 'dashboard/composables/store';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';

// Older pages loaded at most to reach a message: 20 pages of 20 messages
export const MAX_PAGES_TO_LOAD = 20;
export const HIGHLIGHT_CLASS = 'bg-n-alpha-2';
export const HIGHLIGHT_MS = 2000;

// Scrolls the conversation to a message and highlights it, like WhatsApp. A message not
// on screen yet (older than the loaded pages) is reached by loading the older pages first.
export function useJumpToMessage() {
  const store = useStore();

  const isLoaded = (conversationId, messageId) =>
    (store.getters.getConversationById(conversationId)?.messages || []).some(
      message => message.id === messageId
    );

  const loadUntil = async (conversationId, messageId) => {
    for (let page = 0; page < MAX_PAGES_TO_LOAD; page += 1) {
      if (isLoaded(conversationId, messageId)) return;
      const conversation = store.getters.getConversationById(conversationId);
      const oldest = conversation?.messages?.[0];
      if (!oldest || conversation.allMessagesLoaded) return;
      // eslint-disable-next-line no-await-in-loop
      await store.dispatch('fetchPreviousMessages', {
        conversationId,
        before: oldest.id,
      });
    }
  };

  const jumpToMessage = async (conversationId, messageId) => {
    await loadUntil(conversationId, messageId);
    await nextTick();
    emitter.emit(BUS_EVENTS.SCROLL_TO_MESSAGE, { messageId });
    const element = document.getElementById(`message${messageId}`);
    element?.classList.add(HIGHLIGHT_CLASS);
    setTimeout(() => element?.classList.remove(HIGHLIGHT_CLASS), HIGHLIGHT_MS);
    return isLoaded(conversationId, messageId);
  };

  return { jumpToMessage };
}
