<script setup>
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue';
import { drawPart, fileToJpeg, frameOfVideo } from '../helpers/photo';
import {
  HINTS,
  faceHint,
  findFaces,
  loadFaceDetector,
} from '../helpers/faceGuide';

// The camera on the whole screen with a frame to fit what is photographed: an oval for the
// face (front camera, shown like a mirror) or a card for the document (back camera), the
// tips around it, then the photo to check before using it. The photo is the part inside the
// frame. When the browser can't open the camera here, the phone's own camera opens instead.
// The selfie takes itself once the face fills the oval and stays still for a moment (a face
// detector on the phone says what to adjust); the button still works for those who prefer it.
const props = defineProps({
  kind: { type: String, required: true },
});
const emit = defineEmits(['captured', 'close']);

const video = ref(null);
const frame = ref(null);
const nativeInput = ref(null);
const stream = ref(null);
const preview = ref('');
const photo = ref(null);
const failed = ref(false);
const hint = ref('');

// A look at the camera every CHECK_MS; the photo once the face is right STEADY_CHECKS in a row
const CHECK_MS = 200;
const STEADY_CHECKS = 5;
let detector = null;
let detectorLoading = null;
let timer = null;
let steady = 0;
let closed = false;

const isSelfie = computed(() => props.kind === 'selfie');
const tips = computed(() =>
  isSelfie.value
    ? 'SIGNATURE.PHOTO.SELFIE_TIPS'
    : 'SIGNATURE.PHOTO.DOCUMENT_TIPS'
);

const stopGuide = () => {
  clearTimeout(timer);
  timer = null;
  steady = 0;
  hint.value = '';
};

const stop = () => {
  stopGuide();
  stream.value?.getTracks().forEach(track => track.stop());
  stream.value = null;
};

const show = blob => {
  photo.value = blob;
  preview.value = URL.createObjectURL(blob);
};

const shoot = async () => {
  show(await drawPart(video.value, frameOfVideo(video.value, frame.value)));
  stop();
};

const check = () => {
  timer = null;
  if (!stream.value || preview.value) return;
  if (!(video.value?.readyState >= 2 && frame.value)) {
    timer = setTimeout(check, CHECK_MS);
    return;
  }

  let found = HINTS.NO_FACE;
  try {
    const area = frameOfVideo(video.value, frame.value);
    found = faceHint(findFaces(detector, video.value), area);
  } catch (error) {
    stopGuide();
    return;
  }
  hint.value = found;
  steady = found === HINTS.HOLD ? steady + 1 : 0;
  if (steady >= STEADY_CHECKS) shoot();
  else timer = setTimeout(check, CHECK_MS);
};

const startGuide = async () => {
  detectorLoading = detectorLoading || loadFaceDetector();
  detector = await detectorLoading;
  if (closed) detector?.close();
  else if (detector && stream.value && !timer)
    timer = setTimeout(check, CHECK_MS);
};

const start = async () => {
  try {
    stream.value = await navigator.mediaDevices.getUserMedia({
      audio: false,
      video: {
        facingMode: isSelfie.value ? 'user' : 'environment',
        width: { ideal: 1920 },
        height: { ideal: 1080 },
      },
    });
    await nextTick();
    video.value.srcObject = stream.value;
    await video.value.play();
    if (isSelfie.value) startGuide();
  } catch (error) {
    failed.value = true;
  }
};

const retake = () => {
  URL.revokeObjectURL(preview.value);
  preview.value = '';
  photo.value = null;
  if (failed.value) nativeInput.value.click();
  else start();
};

const fromNativeCamera = async event => {
  const [file] = event.target.files;
  event.target.value = '';
  if (file) show(await fileToJpeg(file));
};

const use = () => emit('captured', photo.value);

const close = () => {
  stop();
  emit('close');
};

onMounted(start);
onBeforeUnmount(() => {
  closed = true;
  stop();
  detector?.close();
  if (preview.value) URL.revokeObjectURL(preview.value);
});
</script>

<template>
  <div class="fixed inset-0 z-50 flex flex-col bg-[#000] text-white">
    <div
      class="relative z-10 flex items-center gap-3 px-4 pt-[max(env(safe-area-inset-top),1rem)] pb-3"
    >
      <button
        type="button"
        class="grid place-content-center size-10 rounded-full bg-white/10"
        :aria-label="$t('SIGNATURE.BACK')"
        @click="close"
      >
        <span class="i-lucide-x size-5" />
      </button>
      <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
      <span class="text-body-main font-medium">{{
        $t(`SIGNATURE.PHOTO.${kind.toUpperCase()}`)
      }}</span>
    </div>

    <div class="relative flex-1 overflow-hidden">
      <img
        v-if="preview"
        :src="preview"
        alt=""
        class="absolute inset-0 object-contain w-full h-full"
      />
      <template v-else-if="!failed">
        <video
          ref="video"
          playsinline
          muted
          class="absolute inset-0 object-cover w-full h-full"
          :class="{ '-scale-x-100': isSelfie }"
        />
        <div
          class="absolute inset-0 grid place-items-center pointer-events-none"
        >
          <div
            ref="frame"
            class="shadow-[0_0_0_100vmax_rgba(0,0,0,0.55)] transition-colors"
            :class="[
              isSelfie
                ? 'w-[68vw] max-w-xs aspect-[3/4] rounded-[50%]'
                : 'w-[88vw] max-w-md aspect-[1.586] rounded-2xl',
              hint === HINTS.HOLD
                ? 'border-4 border-[#22C55E]'
                : 'border-2 border-white',
            ]"
          />
        </div>
        <p
          v-if="hint"
          class="absolute inset-x-0 top-4 mx-auto mb-0 w-fit max-w-[90vw] px-4 py-2 rounded-full text-center text-body-main font-medium bg-[#000]/70"
          aria-live="polite"
        >
          <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
          {{ $t(`SIGNATURE.PHOTO.GUIDE.${hint}`) }}
        </p>
      </template>
      <div
        v-else
        class="absolute inset-0 flex flex-col items-center justify-center gap-4 px-8 text-center"
      >
        <span class="i-lucide-camera-off size-12 text-white/70" />
        <p class="mb-0 text-body-main">{{ $t('SIGNATURE.PHOTO.NO_CAMERA') }}</p>
        <button
          type="button"
          class="px-6 py-3 rounded-xl text-body-main font-medium bg-kzsign"
          @click="nativeInput.click()"
        >
          {{ $t('SIGNATURE.PHOTO.OPEN_CAMERA') }}
        </button>
      </div>
    </div>

    <div
      class="relative z-10 flex flex-col gap-4 px-4 pt-4 pb-[max(env(safe-area-inset-bottom),1rem)]"
    >
      <template v-if="preview">
        <p class="mb-0 text-center text-label-small text-white/80">
          {{
            isSelfie
              ? $t('SIGNATURE.PHOTO.CHECK_SELFIE')
              : $t('SIGNATURE.PHOTO.CHECK_DOCUMENT')
          }}
        </p>
        <div class="flex gap-3">
          <button
            type="button"
            class="flex-1 py-3 rounded-xl text-body-main bg-white/10"
            @click="retake"
          >
            {{ $t('SIGNATURE.PHOTO.RETAKE') }}
          </button>
          <button
            type="button"
            class="flex-1 py-3 rounded-xl text-body-main font-medium bg-kzsign"
            @click="use"
          >
            {{ $t('SIGNATURE.PHOTO.USE') }}
          </button>
        </div>
      </template>
      <template v-else-if="!failed">
        <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
        <ul
          class="flex flex-col gap-1 ps-5 mb-0 list-disc text-label-small text-white/80"
        >
          <li v-for="line in $t(tips).split('\n')" :key="line">{{ line }}</li>
        </ul>
        <button
          type="button"
          class="self-center grid place-content-center rounded-full size-[4.5rem] bg-white ring-4 ring-white/30"
          :aria-label="$t('SIGNATURE.PHOTO.SHOOT')"
          @click="shoot"
        >
          <span class="size-14 rounded-full border-2 border-black/20" />
        </button>
      </template>
    </div>

    <input
      ref="nativeInput"
      type="file"
      accept="image/*"
      :capture="isSelfie ? 'user' : 'environment'"
      class="hidden"
      @change="fromNativeCamera"
    />
  </div>
</template>
