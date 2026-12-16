<script setup>
import { onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { assistantProfile } from 'dashboard/composables/useAssistant';

// The mascot of the assistant's chat: big on the welcome screen, small above the message box
// afterwards. It floats while idle, bounces while thinking, hops when an answer arrives and
// tilts when the agent points at it. Animated with the Web Animations API, so no CSS is added.
const props = defineProps({
  size: { type: String, default: 'size-28' },
  isThinking: { type: Boolean, default: false },
  // Changes with every new answer, to make it hop
  answerCount: { type: Number, default: 0 },
});

const FLOAT = {
  keyframes: [
    { transform: 'translateY(0) rotate(0deg)' },
    { transform: 'translateY(-6%) rotate(-2deg)' },
    { transform: 'translateY(0) rotate(0deg)' },
    { transform: 'translateY(-4%) rotate(2deg)' },
    { transform: 'translateY(0) rotate(0deg)' },
  ],
  options: { duration: 4000, iterations: Infinity, easing: 'ease-in-out' },
};
const THINK = {
  keyframes: [
    { transform: 'translateY(0) rotate(0deg)' },
    { transform: 'translateY(-10%) rotate(-6deg)' },
    { transform: 'translateY(0) rotate(0deg)' },
    { transform: 'translateY(-10%) rotate(6deg)' },
    { transform: 'translateY(0) rotate(0deg)' },
  ],
  options: { duration: 900, iterations: Infinity, easing: 'ease-in-out' },
};
const HOP = {
  keyframes: [
    { transform: 'translateY(0) scale(1)' },
    { transform: 'translateY(-22%) scale(1.06)' },
    { transform: 'translateY(0) scale(0.96, 1.04)' },
    { transform: 'translateY(0) scale(1)' },
  ],
  options: { duration: 600, easing: 'ease-out' },
};
const TILT = {
  keyframes: [
    { transform: 'rotate(0deg)' },
    { transform: 'rotate(-12deg)' },
    { transform: 'rotate(10deg)' },
    { transform: 'rotate(-6deg)' },
    { transform: 'rotate(0deg)' },
  ],
  options: { duration: 700, easing: 'ease-in-out' },
};

const mascotRef = ref(null);
let loop = null;
const reducedMotion = window.matchMedia?.(
  '(prefers-reduced-motion: reduce)'
).matches;

const play = ({ keyframes, options }) =>
  mascotRef.value?.animate?.(keyframes, options);

const startLoop = () => {
  if (reducedMotion) return;
  loop?.cancel();
  loop = play(props.isThinking ? THINK : FLOAT);
};

// A one-off move over the loop, which comes back when it ends
const gesture = move => {
  if (reducedMotion) return;
  loop?.pause();
  const animation = play(move);
  if (animation) animation.onfinish = () => loop?.play();
};

watch(() => props.isThinking, startLoop);
watch(
  () => props.answerCount,
  (count, previous) => {
    if (count > previous) gesture(HOP);
  }
);

onMounted(startLoop);
onBeforeUnmount(() => loop?.cancel());
</script>

<template>
  <button
    type="button"
    class="shrink-0 cursor-pointer"
    :class="size"
    :aria-label="assistantProfile.name"
    @mouseenter="gesture(TILT)"
    @click="gesture(HOP)"
  >
    <img
      v-if="assistantProfile.avatarUrl"
      ref="mascotRef"
      :src="assistantProfile.avatarUrl"
      alt=""
      class="object-contain size-full drop-shadow-md"
    />
    <span
      v-else
      ref="mascotRef"
      class="grid place-content-center size-full rounded-full bg-n-iris-3 text-n-iris-11"
    >
      <span class="i-lucide-sparkles size-1/2" />
    </span>
  </button>
</template>
