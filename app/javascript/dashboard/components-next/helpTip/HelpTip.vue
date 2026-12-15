<script setup>
import { nextTick, ref } from 'vue';
import { onClickOutside, useEventListener } from '@vueuse/core';

// Small "?" next to a function: a click opens a short explanation of what it does.
// The balloon is drawn over the page, so side panels with scroll don't cut it. Inside a
// dialog it goes into the dialog's content instead: an open dialog sits above everything
// else on the page, and a click on the balloon must not count as a click outside it.
defineProps({
  title: {
    type: String,
    default: '',
  },
  text: {
    type: String,
    required: true,
  },
});

const BALLOON_WIDTH_PX = 256;
const GAP_PX = 6;
const EDGE_PX = 8;

const triggerRef = ref(null);
const balloonRef = ref(null);
const isOpen = ref(false);
const position = ref({});
const container = ref('body');
const insideDialog = ref(false);

// Viewport coordinates; inside a dialog they count from its content box instead
const place = () => {
  const rect = triggerRef.value.getBoundingClientRect();
  const left = Math.min(
    Math.max(EDGE_PX, rect.left + rect.width / 2 - BALLOON_WIDTH_PX / 2),
    window.innerWidth - BALLOON_WIDTH_PX - EDGE_PX
  );
  const opensUp = rect.bottom + 160 > window.innerHeight;
  const top = opensUp ? null : rect.bottom + GAP_PX;
  const bottom = opensUp ? window.innerHeight - rect.top + GAP_PX : null;
  if (!insideDialog.value) {
    position.value = opensUp
      ? { left: `${left}px`, bottom: `${bottom}px` }
      : { left: `${left}px`, top: `${top}px` };
    return;
  }
  const box = container.value.getBoundingClientRect();
  position.value = opensUp
    ? {
        left: `${left - box.left}px`,
        bottom: `${box.bottom - rect.top + GAP_PX}px`,
      }
    : { left: `${left - box.left}px`, top: `${top - box.top}px` };
};

const toggle = async () => {
  isOpen.value = !isOpen.value;
  if (!isOpen.value) return;
  const dialogContent = triggerRef.value.closest('dialog[open] form');
  insideDialog.value = Boolean(dialogContent);
  container.value = dialogContent || 'body';
  await nextTick();
  place();
};

onClickOutside(
  balloonRef,
  () => {
    isOpen.value = false;
  },
  { ignore: [triggerRef] }
);
useEventListener(window, 'resize', () => {
  isOpen.value = false;
});
useEventListener(
  window,
  'scroll',
  () => {
    isOpen.value = false;
  },
  { capture: true, passive: true }
);
</script>

<template>
  <span class="inline-flex">
    <button
      ref="triggerRef"
      type="button"
      class="inline-grid place-content-center size-4 shrink-0 rounded-full text-n-slate-10 hover:text-n-brand"
      :class="{ 'text-n-brand': isOpen }"
      :aria-label="title || $t('HELP_TIP.LABEL')"
      :aria-expanded="isOpen"
      @click.stop="toggle"
    >
      <span class="i-lucide-circle-help size-3.5" />
    </button>
    <Teleport :to="container">
      <div
        v-if="isOpen"
        ref="balloonRef"
        role="tooltip"
        class="z-[70] flex flex-col gap-1 w-64 p-3 rounded-xl bg-n-solid-2 outline outline-1 -outline-offset-1 outline-n-weak shadow-lg text-start"
        :class="insideDialog ? 'absolute' : 'fixed'"
        :style="position"
        @click.stop
      >
        <span v-if="title" class="text-label-small font-medium text-n-slate-12">
          {{ title }}
        </span>
        <span class="text-label-small text-n-slate-11 whitespace-pre-line">
          {{ text }}
        </span>
      </div>
    </Teleport>
  </span>
</template>
