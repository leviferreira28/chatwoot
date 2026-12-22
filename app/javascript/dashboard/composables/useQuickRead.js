import { ref } from 'vue';

// "Leitura rápida": the conversation (id and, when known, a title) shown read-only in the
// dialog mounted once in the dashboard (QuickReadDialog.vue)
export const quickReadConversation = ref(null);

export const openQuickRead = ({ id, title = '' }) => {
  quickReadConversation.value = { id, title, openedAt: Date.now() };
};
