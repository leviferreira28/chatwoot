import { computed, ref } from 'vue';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { TOUR_DONE_KEY } from 'dashboard/helper/painel';

// Steps of the tour, in screen order, one per function. A step without a target is shown
// in the middle of the page; a step whose target isn't on the screen is left out (the
// conversation tools only appear with a conversation open).
export const TOUR_STEPS = [
  { key: 'WELCOME' },
  { key: 'HOME', target: 'aside a[href*="/inicio"]' },
  { key: 'CONVERSATIONS', target: 'aside a[href*="/dashboard"]' },
  { key: 'QUEUE_TABS', target: '[data-tour="queue-tabs"]' },
  { key: 'CONVERSATION_CARD', target: '[data-tour="conversation-card"]' },
  { key: 'HEADER_ACTIONS', target: '[data-tour="header-actions"]' },
  { key: 'RESOLVE', target: '[data-tour="resolve"]' },
  { key: 'REPLY_BOX', target: '[data-tour="reply-box"]' },
  { key: 'SIDE_RAIL', target: '[data-tour="side-rail"]' },
  { key: 'NEW_BY_NUMBER', target: '[data-tour="new-by-number"]' },
  { key: 'PAUSE', target: '[data-tour="pause"]' },
  { key: 'PHONE', target: '[data-tour="phone"]' },
  { key: 'INTERNAL_CHAT', target: '[data-internal-chat-toggle]' },
  { key: 'PAINEL', target: 'aside a[href*="/painel"]' },
  { key: 'DONE' },
];

export const isTargetVisible = selector => {
  const rect = document.querySelector(selector)?.getBoundingClientRect();
  return !!rect && rect.width > 0 && rect.height > 0;
};

const isOpen = ref(false);
const stepIndex = ref(0);
const steps = ref(TOUR_STEPS);

export function useGuidedTour() {
  const { uiSettings, updateUISettings } = useUISettings();

  const step = computed(() => steps.value[stepIndex.value]);
  const isFirstStep = computed(() => stepIndex.value === 0);
  const isLastStep = computed(() => stepIndex.value === steps.value.length - 1);
  const hasSeenTour = computed(
    () => uiSettings.value?.[TOUR_DONE_KEY] === true
  );

  const startTour = () => {
    steps.value = TOUR_STEPS.filter(
      item => !item.target || isTargetVisible(item.target)
    );
    stepIndex.value = 0;
    isOpen.value = true;
  };

  const finishTour = () => {
    isOpen.value = false;
    if (!hasSeenTour.value) updateUISettings({ [TOUR_DONE_KEY]: true });
  };

  const next = () => {
    if (isLastStep.value) {
      finishTour();
      return;
    }
    stepIndex.value += 1;
  };

  const back = () => {
    if (!isFirstStep.value) stepIndex.value -= 1;
  };

  return {
    isOpen,
    steps,
    step,
    stepIndex,
    isFirstStep,
    isLastStep,
    hasSeenTour,
    startTour,
    finishTour,
    next,
    back,
  };
}
