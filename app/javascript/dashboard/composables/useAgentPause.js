import { computed, ref } from 'vue';
import { useStore } from 'dashboard/composables/store';
import AgentPausesAPI from 'dashboard/api/agentPauses';
import PauseReasonsAPI from 'dashboard/api/pauseReasons';

// Shared across the sidebar menu item and the global pause overlay
const currentPause = ref(null);
const pauseReasons = ref([]);
const isStartDialogOpen = ref(false);
const isSubmitting = ref(false);

export function useAgentPause() {
  const store = useStore();

  const isPaused = computed(() => !!currentPause.value);

  const syncAvailability = availability => {
    const userId = store.getters.getCurrentUserID;
    store.dispatch('setCurrentUserAvailability', { [userId]: availability });
  };

  const fetchCurrentPause = async () => {
    const response = await AgentPausesAPI.getCurrent();
    currentPause.value = response.status === 204 ? null : response.data;
  };

  const fetchPauseReasons = async () => {
    const response = await PauseReasonsAPI.get();
    pauseReasons.value = response.data.payload.filter(reason => reason.active);
  };

  const openStartDialog = () => {
    isStartDialogOpen.value = true;
    fetchPauseReasons();
  };

  const closeStartDialog = () => {
    isStartDialogOpen.value = false;
  };

  const startPause = async pauseReasonId => {
    isSubmitting.value = true;
    try {
      const response = await AgentPausesAPI.start(pauseReasonId);
      currentPause.value = response.data;
      isStartDialogOpen.value = false;
      syncAvailability('busy');
    } finally {
      isSubmitting.value = false;
    }
  };

  const finishPause = async () => {
    if (!currentPause.value) return;
    isSubmitting.value = true;
    try {
      await AgentPausesAPI.finish(currentPause.value.id);
      currentPause.value = null;
      syncAvailability('online');
    } finally {
      isSubmitting.value = false;
    }
  };

  return {
    currentPause,
    pauseReasons,
    isPaused,
    isStartDialogOpen,
    isSubmitting,
    fetchCurrentPause,
    openStartDialog,
    closeStartDialog,
    startPause,
    finishPause,
  };
}
