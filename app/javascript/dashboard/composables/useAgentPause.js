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
  // A pause for some teams keeps the agent working on the others, so it doesn't block the screen
  const isTeamPause = computed(() => !!currentPause.value?.team_ids?.length);
  const isFullPause = computed(() => isPaused.value && !isTeamPause.value);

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
    store.dispatch('teams/get');
  };

  const closeStartDialog = () => {
    isStartDialogOpen.value = false;
  };

  const startPause = async (
    pauseReasonId,
    teamIds = [],
    otherReason = null
  ) => {
    isSubmitting.value = true;
    try {
      const response = await AgentPausesAPI.start(
        pauseReasonId,
        teamIds,
        otherReason
      );
      currentPause.value = response.data;
      isStartDialogOpen.value = false;
      if (!teamIds.length) syncAvailability('busy');
    } finally {
      isSubmitting.value = false;
    }
  };

  const finishPause = async () => {
    if (!currentPause.value) return;
    isSubmitting.value = true;
    try {
      const wasFullPause = isFullPause.value;
      await AgentPausesAPI.finish(currentPause.value.id);
      currentPause.value = null;
      if (wasFullPause) syncAvailability('online');
    } finally {
      isSubmitting.value = false;
    }
  };

  return {
    currentPause,
    pauseReasons,
    isPaused,
    isTeamPause,
    isFullPause,
    isStartDialogOpen,
    isSubmitting,
    fetchCurrentPause,
    openStartDialog,
    closeStartDialog,
    startPause,
    finishPause,
  };
}
