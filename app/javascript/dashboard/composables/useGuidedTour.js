import { computed, ref } from 'vue';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { TOUR_DONE_KEY } from 'dashboard/helper/painel';

// Steps of the first-access tour. A step without a target, or whose target isn't on the
// screen, is shown in the middle of the page.
export const TOUR_STEPS = [
  { key: 'WELCOME' },
  { key: 'HOME', target: 'aside a[href*="/inicio"]' },
  { key: 'CONVERSATIONS', target: 'aside a[href*="/dashboard"]' },
  { key: 'PAUSE', target: '[data-tour="pause"]' },
  { key: 'INTERNAL_CHAT', target: '[data-internal-chat-toggle]' },
  { key: 'PAINEL', target: 'aside a[href*="/painel"]' },
  { key: 'DONE' },
];

const isOpen = ref(false);
const stepIndex = ref(0);

export function useGuidedTour() {
  const { uiSettings, updateUISettings } = useUISettings();

  const step = computed(() => TOUR_STEPS[stepIndex.value]);
  const isFirstStep = computed(() => stepIndex.value === 0);
  const isLastStep = computed(() => stepIndex.value === TOUR_STEPS.length - 1);
  const hasSeenTour = computed(() => uiSettings.value?.[TOUR_DONE_KEY] === true);

  const startTour = () => {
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
