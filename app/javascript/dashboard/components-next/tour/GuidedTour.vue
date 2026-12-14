<script setup>
import { computed, nextTick, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useEventListener } from '@vueuse/core';
import { useMapGetter } from 'dashboard/composables/store';
import { useGuidedTour } from 'dashboard/composables/useGuidedTour';
import { useTourVoice } from 'dashboard/composables/useTourVoice';
import Button from 'dashboard/components-next/button/Button.vue';

// Tour of the main functions: dims the page, highlights one part of the screen and
// explains it, also out loud unless the agent mutes the voice. It starts by itself once
// per user and can be replayed from the top bar and the home page.
const POPOVER_WIDTH_REM = 20;
const GAP_PX = 12;
const POPOVER_HEIGHT_PX = 240;

const {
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
} = useGuidedTour();
const currentUser = useMapGetter('getCurrentUser');
const { t } = useI18n();
const voice = useTourVoice();

const stepTitle = computed(() =>
  t(`TOUR.STEPS.${step.value.key}.TITLE`, { name: currentUser.value.name })
);
const stepDescription = computed(() =>
  t(`TOUR.STEPS.${step.value.key}.DESCRIPTION`)
);

const targetRect = ref(null);

const measure = () => {
  const element =
    step.value.target && document.querySelector(step.value.target);
  const rect = element?.getBoundingClientRect();
  targetRect.value = rect && rect.width > 0 && rect.height > 0 ? rect : null;
};

const highlightStyle = computed(() => {
  const rect = targetRect.value;
  if (!rect) return null;
  return {
    top: `${rect.top - 4}px`,
    left: `${rect.left - 4}px`,
    width: `${rect.width + 8}px`,
    height: `${rect.height + 8}px`,
  };
});

// Beside the target when there is room on the right, otherwise below it, above it
// (the reply box sits at the bottom) or, failing both, at the bottom of the screen over
// the target, so the buttons never fall off the screen
const popoverStyle = computed(() => {
  const rect = targetRect.value;
  if (!rect) return null;
  const width = POPOVER_WIDTH_REM * 16;
  const fitsRight = rect.right + GAP_PX + width < window.innerWidth;
  if (fitsRight) {
    return {
      top: `${Math.max(GAP_PX, Math.min(rect.top, window.innerHeight - POPOVER_HEIGHT_PX))}px`,
      left: `${rect.right + GAP_PX}px`,
    };
  }
  const left = `${Math.max(GAP_PX, Math.min(rect.left, window.innerWidth - width - GAP_PX))}px`;
  if (rect.bottom + GAP_PX + POPOVER_HEIGHT_PX < window.innerHeight) {
    return { top: `${rect.bottom + GAP_PX}px`, left };
  }
  if (rect.top - GAP_PX - POPOVER_HEIGHT_PX > 0) {
    return { bottom: `${window.innerHeight - rect.top + GAP_PX}px`, left };
  }
  return { bottom: `${GAP_PX}px`, left };
});

watch([isOpen, stepIndex], async () => {
  if (!isOpen.value) {
    voice.stop();
    return;
  }
  await nextTick();
  measure();
  voice.speak(`${stepTitle.value}. ${stepDescription.value}`);
});
onBeforeUnmount(voice.stop);

const toggleVoice = () => {
  const wasMuted = voice.isMuted.value;
  voice.toggleMute();
  if (wasMuted) voice.speak(`${stepTitle.value}. ${stepDescription.value}`);
};
useEventListener(window, 'resize', () => isOpen.value && measure());
useEventListener(window, 'keydown', event => {
  if (isOpen.value && event.key === 'Escape') finishTour();
});

// Waits for the user's settings before deciding whether this is the first access
let hasChecked = false;
watch(
  () => currentUser.value?.ui_settings,
  settings => {
    if (hasChecked || !settings) return;
    hasChecked = true;
    if (!hasSeenTour.value) startTour();
  },
  { immediate: true }
);
</script>

<template>
  <div v-if="isOpen" class="fixed inset-0 z-[60]">
    <div
      v-if="highlightStyle"
      class="fixed rounded-xl ring-2 ring-n-brand shadow-[0_0_0_9999px_rgba(0,0,0,0.55)] transition-all duration-200 pointer-events-none"
      :style="highlightStyle"
    />
    <div v-else class="fixed inset-0 bg-black/55" />

    <div
      class="fixed flex flex-col gap-3 p-5 rounded-2xl bg-n-solid-2 outline outline-1 -outline-offset-1 outline-n-weak shadow-xl w-[20rem] max-w-[calc(100vw-1.5rem)]"
      :class="
        popoverStyle ? '' : 'top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2'
      "
      :style="popoverStyle"
      role="dialog"
      aria-modal="true"
    >
      <div class="flex items-center justify-between gap-2">
        <span class="text-xs text-n-slate-11">
          {{
            $t('TOUR.PROGRESS', {
              current: stepIndex + 1,
              total: steps.length,
            })
          }}
        </span>
        <div class="flex items-center gap-3">
          <button
            v-if="voice.isSupported"
            v-tooltip.top="
              voice.isMuted.value ? $t('TOUR.VOICE_ON') : $t('TOUR.VOICE_OFF')
            "
            type="button"
            class="size-4 text-n-slate-11 hover:text-n-slate-12"
            :class="
              voice.isMuted.value ? 'i-lucide-volume-x' : 'i-lucide-volume-2'
            "
            :aria-label="
              voice.isMuted.value ? $t('TOUR.VOICE_ON') : $t('TOUR.VOICE_OFF')
            "
            @click="toggleVoice"
          />
          <button
            type="button"
            class="text-xs text-n-slate-11 hover:text-n-slate-12"
            @click="finishTour"
          >
            {{ $t('TOUR.SKIP') }}
          </button>
        </div>
      </div>
      <h3 class="text-heading-3 text-n-slate-12">
        {{ stepTitle }}
      </h3>
      <p class="mb-0 text-body-main text-n-slate-11">
        {{ stepDescription }}
      </p>
      <div class="flex items-center justify-between gap-2">
        <div class="flex gap-1">
          <span
            v-for="(item, index) in steps"
            :key="item.key"
            class="size-1.5 rounded-full"
            :class="index === stepIndex ? 'bg-n-brand' : 'bg-n-slate-6'"
          />
        </div>
        <div class="flex gap-2">
          <Button
            v-if="!isFirstStep"
            :label="$t('TOUR.BACK')"
            slate
            faded
            sm
            @click="back"
          />
          <Button
            :label="isLastStep ? $t('TOUR.FINISH') : $t('TOUR.NEXT')"
            sm
            @click="next"
          />
        </div>
      </div>
    </div>
  </div>
</template>
