<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useEventListener, useRafFn } from '@vueuse/core';
import { accountAppearance } from 'dashboard/composables/useAccountAppearance';
import { assistantProfile } from 'dashboard/composables/useAssistant';
import mascotBase from 'dashboard/assets/images/kz-mascot-base.webp';
import {
  EXPRESSIONS,
  FACE_COLOR,
  LEFT_EYE,
  MASCOT_FRAMES,
  MASCOT_SIZE,
  frameViewBox,
  MOUTH,
  RIGHT_EYE,
  browPath,
  eyeLinePath,
  mouthPath,
} from 'dashboard/helper/mascotFace';

// K-Zé in the assistant's chat: big on the welcome screen, small above the message box. Its
// face lives on its screen: it blinks and looks around while idle, looks up while thinking,
// smiles when an answer arrives, winks at the mouse and is surprised by a click. The body
// floats and hops (Web Animations API, so no CSS is added). Framed as head and chest (bust), or only the head, with the
// cut fading out. Its eyes and head follow the mouse, like a colleague looking at the agent.
const props = defineProps({
  size: { type: String, default: 'size-28' },
  frame: {
    type: String,
    default: 'bust',
    validator: value => Object.keys(MASCOT_FRAMES).includes(value),
  },
  isThinking: { type: Boolean, default: false },
  // Changes with every new answer
  answerCount: { type: Number, default: 0 },
  // A still picture (login page): no floating, blinking, glances or mouse following
  still: { type: Boolean, default: false },
  // The sign-in page's own mascot (Super Admin › Tela de login), over the account's
  glowColor: { type: String, default: '' },
  imageUrl: { type: String, default: '' },
});

const BLINK_MS = 140;
// Following the mouse: how far the pupils and the head go, and how soon it stops looking
const FOLLOW_GAZE = { x: 12, y: 9 };
const FOLLOW_TILT_DEG = 7;
const FOLLOW_SHIFT = 14;
const FOLLOW_REACH_PX = 500;
const FOLLOW_IDLE_MS = 2500;
const HEAD_CENTER = { x: 434, y: 360 };
const GLANCE_RANGE = 8;
const THINKING_GAZE = { x: 9, y: -11 };
const MOODS = { happy: 1800, wink: 800, surprised: 900 };

const FLOAT = {
  keyframes: [
    { transform: 'translateY(0) rotate(0deg)' },
    { transform: 'translateY(-4%) rotate(-2deg)' },
    { transform: 'translateY(0) rotate(0deg)' },
    { transform: 'translateY(-3%) rotate(2deg)' },
    { transform: 'translateY(0) rotate(0deg)' },
  ],
  options: { duration: 4000, iterations: Infinity, easing: 'ease-in-out' },
};
const THINK = {
  keyframes: [
    { transform: 'rotate(0deg)' },
    { transform: 'rotate(-4deg)' },
    { transform: 'rotate(0deg)' },
    { transform: 'rotate(4deg)' },
    { transform: 'rotate(0deg)' },
  ],
  options: { duration: 1400, iterations: Infinity, easing: 'ease-in-out' },
};
const HOP = {
  keyframes: [
    { transform: 'translateY(0) scale(1)' },
    { transform: 'translateY(-14%) scale(1.04)' },
    { transform: 'translateY(0) scale(0.97, 1.03)' },
    { transform: 'translateY(0) scale(1)' },
  ],
  options: { duration: 600, easing: 'ease-out' },
};

const reducedMotion = window.matchMedia?.(
  '(prefers-reduced-motion: reduce)'
).matches;
const isStill = reducedMotion || props.still;

const bodyRef = ref(null);
const mood = ref(null);
const isBlinking = ref(false);
const glance = ref({ x: 0, y: 0 });
let loop = null;
let blinkTimer = null;
let glanceTimer = null;
let moodTimer = null;

const frameBox = computed(() => MASCOT_FRAMES[props.frame]);
// Aparência (KzNet support): the glow color of the eyes and mouth, or a picture of their
// own in place of K-Zé (a still image: the face is drawn only over K-Zé)
const faceColor = computed(
  () => props.glowColor || accountAppearance.value.mascot_color || FACE_COLOR
);
const customImage = computed(
  () => props.imageUrl || accountAppearance.value.mascot_image_url
);
// Unique ids, as the chat column and the top bar panel may both show it
const uid = Math.random().toString(36).slice(2, 8);
const glowId = `kz-mascot-glow-${uid}`;
const fadeId = `kz-mascot-fade-${uid}`;
const glow = `url(#${glowId})`;

// Where the mouse is, relative to the mascot (-1 to 1 on each axis), while it moves
const pointer = ref(null);
const lastPointerAt = ref(0);
let pendingPointer = null;

useEventListener(window, 'pointermove', event => {
  pendingPointer = { x: event.clientX, y: event.clientY };
});

useRafFn(() => {
  if (!pendingPointer || !bodyRef.value || isStill) return;
  const box = bodyRef.value.getBoundingClientRect();
  const centerX = box.left + box.width / 2;
  const centerY = box.top + box.height * 0.4;
  const clamp = value => Math.max(-1, Math.min(1, value));
  pointer.value = {
    x: clamp((pendingPointer.x - centerX) / FOLLOW_REACH_PX),
    y: clamp((pendingPointer.y - centerY) / FOLLOW_REACH_PX),
  };
  lastPointerAt.value = Date.now();
  pendingPointer = null;
});

const isFollowing = () =>
  pointer.value && Date.now() - lastPointerAt.value < FOLLOW_IDLE_MS;

// The head turns a little towards the mouse
const headTransform = computed(() => {
  // lastPointerAt makes it settle back once the mouse stops
  if (!lastPointerAt.value || !isFollowing()) return '';
  const { x, y } = pointer.value;
  return `translate(${x * FOLLOW_SHIFT} ${y * FOLLOW_SHIFT * 0.5}) rotate(${x * FOLLOW_TILT_DEG} ${HEAD_CENTER.x} ${HEAD_CENTER.y})`;
});

const expression = computed(() => {
  if (mood.value) return EXPRESSIONS[mood.value];
  if (isBlinking.value) return EXPRESSIONS.blink;
  if (props.isThinking) return EXPRESSIONS.thinking;
  return EXPRESSIONS.normal;
});
const gaze = computed(() => {
  if (props.isThinking && !mood.value) return THINKING_GAZE;
  if (lastPointerAt.value && isFollowing()) {
    return {
      x: pointer.value.x * FOLLOW_GAZE.x,
      y: pointer.value.y * FOLLOW_GAZE.y,
    };
  }
  return glance.value;
});

const play = ({ keyframes, options }) =>
  bodyRef.value?.animate?.(keyframes, options);

const startLoop = () => {
  if (isStill) return;
  loop?.cancel();
  loop = play(props.isThinking ? THINK : FLOAT);
};

const hop = () => {
  if (isStill) return;
  loop?.pause();
  const animation = play(HOP);
  if (animation) animation.onfinish = () => loop?.play();
};

const showMood = name => {
  clearTimeout(moodTimer);
  mood.value = name;
  moodTimer = setTimeout(() => {
    mood.value = null;
  }, MOODS[name]);
};

const randomBetween = (min, max) => min + Math.random() * (max - min);

const scheduleBlink = () => {
  blinkTimer = setTimeout(
    () => {
      isBlinking.value = true;
      setTimeout(() => {
        isBlinking.value = false;
        scheduleBlink();
      }, BLINK_MS);
    },
    randomBetween(2500, 5500)
  );
};

const scheduleGlance = () => {
  glanceTimer = setTimeout(
    () => {
      if (!isFollowing()) lastPointerAt.value = 0;
      const centered = Math.random() < 0.4;
      glance.value = centered
        ? { x: 0, y: 0 }
        : {
            x: randomBetween(-GLANCE_RANGE, GLANCE_RANGE),
            y: randomBetween(-GLANCE_RANGE / 2, GLANCE_RANGE / 2),
          };
      scheduleGlance();
    },
    randomBetween(2000, 4500)
  );
};

const onHover = () => {
  if (!props.isThinking && !isStill) showMood('wink');
};
const onClick = () => {
  if (isStill) return;
  showMood('surprised');
  hop();
};

watch(() => props.isThinking, startLoop);
watch(
  () => props.answerCount,
  (count, previous) => {
    if (count <= previous) return;
    showMood('happy');
    hop();
  }
);

onMounted(() => {
  startLoop();
  if (isStill) return;
  scheduleBlink();
  scheduleGlance();
});
onBeforeUnmount(() => {
  loop?.cancel();
  clearTimeout(blinkTimer);
  clearTimeout(glanceTimer);
  clearTimeout(moodTimer);
});
</script>

<template>
  <button
    type="button"
    class="shrink-0 cursor-pointer"
    :class="size"
    :aria-label="assistantProfile.name"
    @mouseenter="onHover"
    @click="onClick"
  >
    <img
      v-if="customImage"
      :src="customImage"
      alt=""
      class="size-full object-contain drop-shadow-md"
    />
    <svg
      v-else
      ref="bodyRef"
      :viewBox="frameViewBox(frame)"
      class="size-full drop-shadow-md"
      xmlns="http://www.w3.org/2000/svg"
      aria-hidden="true"
    >
      <defs>
        <filter
          id="kz-mascot-glow"
          x="-50%"
          y="-50%"
          width="200%"
          height="200%"
        >
          <feGaussianBlur stdDeviation="5" result="blur" />
          <feMerge>
            <feMergeNode in="blur" />
            <feMergeNode in="SourceGraphic" />
          </feMerge>
        </filter>
        <linearGradient :id="fadeId" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0.82" stop-color="#fff" />
          <stop offset="1" stop-color="#fff" stop-opacity="0" />
        </linearGradient>
        <mask :id="`${fadeId}-mask`">
          <rect
            :x="frameBox.x"
            :y="frameBox.y"
            :width="frameBox.width"
            :height="frameBox.height"
            :fill="`url(#${fadeId})`"
          />
        </mask>
      </defs>
      <g :transform="headTransform">
        <image
          :href="mascotBase"
          :width="MASCOT_SIZE.width"
          :height="MASCOT_SIZE.height"
          :mask="`url(#${fadeId}-mask)`"
        />
        <g
          fill="none"
          :stroke="faceColor"
          stroke-linecap="round"
          :filter="glow"
        >
          <path :d="browPath(LEFT_EYE, expression.brow)" stroke-width="9" />
          <path :d="browPath(RIGHT_EYE, expression.brow)" stroke-width="9" />
        </g>
        <template
          v-for="[eye, kind] in [
            [LEFT_EYE, expression.left],
            [RIGHT_EYE, expression.right],
          ]"
          :key="eye.x"
        >
          <path
            v-if="kind === 'closed' || kind === 'happy'"
            :d="eyeLinePath(eye, kind)"
            fill="none"
            :stroke="faceColor"
            stroke-width="13"
            stroke-linecap="round"
            :filter="glow"
          />
          <g
            v-else
            :transform="`translate(${eye.x} ${eye.y}) scale(${kind === 'wide' ? 1.18 : 1})`"
          >
            <ellipse rx="44" ry="48" :fill="faceColor" :filter="glow" />
            <ellipse rx="34" ry="38" fill="#0a5b86" />
            <g :transform="`translate(${gaze.x} ${gaze.y})`">
              <circle r="24" fill="#03162c" />
              <circle cx="-9" cy="-11" r="8" fill="#ffffff" />
              <circle cx="9" cy="9" r="3.5" fill="#bff3ff" />
            </g>
          </g>
        </template>
        <ellipse
          v-if="expression.mouth === 'o'"
          :cx="MOUTH.x"
          :cy="MOUTH.y + 6"
          rx="18"
          ry="22"
          fill="#03162c"
          :stroke="faceColor"
          stroke-width="10"
          :filter="glow"
        />
        <path
          v-else-if="expression.mouth === 'big'"
          :d="mouthPath('big')"
          :fill="faceColor"
          :filter="glow"
        />
        <path
          v-else
          :d="mouthPath(expression.mouth)"
          fill="none"
          :stroke="faceColor"
          stroke-width="13"
          stroke-linecap="round"
          :filter="glow"
        />
      </g>
    </svg>
  </button>
</template>
