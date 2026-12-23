<script setup>
import { onMounted, ref } from 'vue';

// A box to sign with the finger or the mouse; emits the drawing as a PNG data URL (empty
// when cleared)
const emit = defineEmits(['change']);

const LINE_WIDTH = 2.5;

const canvas = ref(null);
let context = null;
let drawing = false;
let hasInk = false;

const point = event => {
  const box = canvas.value.getBoundingClientRect();
  return {
    x: (event.clientX - box.left) * (canvas.value.width / box.width),
    y: (event.clientY - box.top) * (canvas.value.height / box.height),
  };
};

const start = event => {
  drawing = true;
  canvas.value.setPointerCapture(event.pointerId);
  const { x, y } = point(event);
  context.beginPath();
  context.moveTo(x, y);
};

const move = event => {
  if (!drawing) return;
  const { x, y } = point(event);
  context.lineTo(x, y);
  context.stroke();
  hasInk = true;
};

const stop = () => {
  if (!drawing) return;
  drawing = false;
  if (hasInk) emit('change', canvas.value.toDataURL('image/png'));
};

const clear = () => {
  context.clearRect(0, 0, canvas.value.width, canvas.value.height);
  hasInk = false;
  emit('change', '');
};

onMounted(() => {
  const ratio = window.devicePixelRatio || 1;
  canvas.value.width = canvas.value.clientWidth * ratio;
  canvas.value.height = canvas.value.clientHeight * ratio;
  context = canvas.value.getContext('2d');
  context.lineWidth = LINE_WIDTH * ratio;
  context.lineCap = 'round';
  context.lineJoin = 'round';
  context.strokeStyle = '#111827';
});

defineExpose({ clear });
</script>

<template>
  <div class="flex flex-col gap-2">
    <canvas
      ref="canvas"
      class="w-full h-40 bg-white border border-dashed rounded-lg touch-none border-n-slate-8"
      @pointerdown="start"
      @pointermove="move"
      @pointerup="stop"
      @pointerleave="stop"
    />
    <div class="flex items-center justify-between">
      <span class="text-label-small text-n-slate-11">
        {{ $t('SIGNATURE.DRAW_HINT') }}
      </span>
      <button
        type="button"
        class="text-label-small text-n-blue-11"
        @click="clear"
      >
        {{ $t('SIGNATURE.CLEAR') }}
      </button>
    </div>
  </div>
</template>
