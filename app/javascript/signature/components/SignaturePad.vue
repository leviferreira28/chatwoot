<script setup>
import { onBeforeUnmount, onMounted, ref } from 'vue';
import { SIGNATURE_INK } from '../constants';

// A box to sign with the finger or the mouse, as large as its place on the screen. It keeps
// its pixel size in step with the box (phones rotate, the address bar comes and goes) and
// redraws what was signed. Emits the drawing as a PNG data URL (empty when cleared). The white
// behind the ink is painted on a canvas of its own: browsers that darken sites (Chrome's or
// Samsung's dark mode) darken CSS backgrounds but not canvas pixels, so the box stays white.
const emit = defineEmits(['change']);

const LINE_WIDTH = 2.5;

const canvas = ref(null);
const paper = ref(null);
const hasInk = ref(false);
let context = null;
let drawing = false;
let lastImage = '';
let observer = null;

const point = event => {
  const box = canvas.value.getBoundingClientRect();
  return {
    x: (event.clientX - box.left) * (canvas.value.width / box.width),
    y: (event.clientY - box.top) * (canvas.value.height / box.height),
  };
};

const setPen = ratio => {
  context.lineWidth = LINE_WIDTH * ratio;
  context.lineCap = 'round';
  context.lineJoin = 'round';
  context.strokeStyle = SIGNATURE_INK;
};

const paintPaper = (width, height) => {
  paper.value.width = width;
  paper.value.height = height;
  const page = paper.value.getContext('2d');
  page.fillStyle = '#FFFFFF';
  page.fillRect(0, 0, width, height);
};

const resize = () => {
  const ratio = window.devicePixelRatio || 1;
  const width = Math.round(canvas.value.clientWidth * ratio);
  const height = Math.round(canvas.value.clientHeight * ratio);
  if (!width || !height) return;
  if (width === canvas.value.width && height === canvas.value.height) return;
  canvas.value.width = width;
  canvas.value.height = height;
  paintPaper(width, height);
  setPen(ratio);
  if (!lastImage) return;
  const image = new Image();
  image.onload = () => context.drawImage(image, 0, 0, width, height);
  image.src = lastImage;
};

const start = event => {
  event.preventDefault();
  drawing = true;
  canvas.value.setPointerCapture(event.pointerId);
  const { x, y } = point(event);
  context.beginPath();
  context.moveTo(x, y);
  // A tap leaves a dot
  context.lineTo(x + 0.1, y + 0.1);
  context.stroke();
};

const move = event => {
  if (!drawing) return;
  event.preventDefault();
  const { x, y } = point(event);
  context.lineTo(x, y);
  context.stroke();
  hasInk.value = true;
};

const stop = () => {
  if (!drawing) return;
  drawing = false;
  if (!hasInk.value) return;
  lastImage = canvas.value.toDataURL('image/png');
  emit('change', lastImage);
};

const clear = () => {
  context.clearRect(0, 0, canvas.value.width, canvas.value.height);
  hasInk.value = false;
  lastImage = '';
  emit('change', '');
};

onMounted(() => {
  context = canvas.value.getContext('2d');
  resize();
  observer = new ResizeObserver(resize);
  observer.observe(canvas.value);
});

onBeforeUnmount(() => observer?.disconnect());

defineExpose({ clear });
</script>

<template>
  <div
    class="relative w-full h-[45vh] min-h-56 max-h-96 rounded-xl border-2 border-dashed border-n-slate-7 bg-white"
  >
    <canvas
      ref="paper"
      class="absolute inset-0 w-full h-full rounded-xl pointer-events-none"
    />
    <canvas
      ref="canvas"
      class="absolute inset-0 w-full h-full rounded-xl touch-none select-none cursor-crosshair"
      @pointerdown="start"
      @pointermove="move"
      @pointerup="stop"
      @pointercancel="stop"
    />
    <div
      class="absolute inset-x-6 bottom-10 flex items-end gap-2 pointer-events-none"
    >
      <span class="i-lucide-pen-line size-5 shrink-0 text-kzsign" />
      <div class="flex-1 border-b-2 border-kzsign/60">
        <span
          v-if="!hasInk"
          class="block pb-1 text-center text-3xl font-kzsign-vibes text-n-slate-9"
        >
          {{ $t('SIGNATURE.SIGN_HERE') }}
        </span>
      </div>
    </div>
    <button
      v-if="hasInk"
      type="button"
      class="absolute top-2 end-2 px-3 py-1 rounded-lg text-label-small bg-n-alpha-2 text-n-slate-12"
      @click="clear"
    >
      {{ $t('SIGNATURE.CLEAR') }}
    </button>
  </div>
</template>
