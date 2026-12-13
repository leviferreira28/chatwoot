import { ref } from 'vue';

// "Devolver" asks the reason in one dialog for the whole dashboard (ReturnToQueueDialog,
// in Dashboard.vue): the queue bar, the ⋮ menu and the conversation list only request it
const pendingConversation = ref(null);

export function useReturnToQueue() {
  const requestReturn = conversation => {
    pendingConversation.value = conversation;
  };

  const clearRequest = () => {
    pendingConversation.value = null;
  };

  return { pendingConversation, requestReturn, clearRequest };
}
