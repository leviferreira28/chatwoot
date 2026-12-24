<script setup>
import { onBeforeUnmount, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import api from '../api';
import { fileToJpeg } from '../helpers/photo';
import CameraCapture from './CameraCapture.vue';

// The photos the contract asks for, one card each in order (document front, back, selfie):
// the camera with its frame, or for the document a photo from the gallery when the model
// allows. Each photo goes to the server as soon as it is taken. Emits updated with the
// contract's new state (which photos it already has).
const props = defineProps({
  photos: { type: Object, required: true },
});
const emit = defineEmits(['updated']);

const { t } = useI18n();

const camera = ref('');
const sending = ref('');
const errorMessage = ref('');
const previews = ref({});
const galleryInput = ref(null);
let galleryKind = '';

const isTaken = kind => props.photos.taken.includes(kind);
const allowsGallery = kind => props.photos.upload && kind !== 'selfie';

const send = async (kind, blob) => {
  camera.value = '';
  sending.value = kind;
  errorMessage.value = '';
  try {
    const { data } = await api.sendPhoto(kind, blob);
    if (previews.value[kind]) URL.revokeObjectURL(previews.value[kind]);
    previews.value = { ...previews.value, [kind]: URL.createObjectURL(blob) };
    emit('updated', data);
  } catch (error) {
    errorMessage.value = error?.response?.data?.error || t('SIGNATURE.ERROR');
  } finally {
    sending.value = '';
  }
};

const pickFromGallery = kind => {
  galleryKind = kind;
  galleryInput.value.click();
};

const fromGallery = async event => {
  const [file] = event.target.files;
  event.target.value = '';
  if (file) send(galleryKind, await fileToJpeg(file));
};

onBeforeUnmount(() =>
  Object.values(previews.value).forEach(URL.revokeObjectURL)
);
</script>

<template>
  <div class="flex flex-col gap-4">
    <h1 class="mb-0 text-xl font-semibold">
      {{ $t('SIGNATURE.PHOTO.TITLE') }}
    </h1>
    <p class="mb-0 text-body-main text-n-slate-11">
      {{ $t('SIGNATURE.PHOTO.WHY') }}
    </p>

    <section
      v-for="kind in photos.required"
      :key="kind"
      class="flex items-center gap-4 p-4 rounded-2xl outline outline-1"
      :class="
        isTaken(kind)
          ? 'outline-kzsign/40 bg-kzsign-soft'
          : 'outline-n-weak bg-n-solid-2'
      "
    >
      <div
        class="grid place-content-center shrink-0 overflow-hidden size-16 rounded-xl bg-n-alpha-2"
      >
        <img
          v-if="previews[kind]"
          :src="previews[kind]"
          alt=""
          class="object-cover size-16"
        />
        <span
          v-else
          class="size-7 text-n-slate-11"
          :class="kind === 'selfie' ? 'i-lucide-scan-face' : 'i-lucide-id-card'"
        />
      </div>
      <div class="flex flex-col flex-1 min-w-0 gap-2">
        <span class="flex items-center gap-2 text-body-main font-medium">
          <span
            v-if="isTaken(kind)"
            class="i-lucide-circle-check size-5 shrink-0 text-kzsign"
          />
          <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
          {{ $t(`SIGNATURE.PHOTO.${kind.toUpperCase()}`) }}
        </span>
        <span
          v-if="sending === kind"
          class="flex items-center gap-2 text-label-small text-n-slate-11"
        >
          <span class="i-lucide-loader-circle size-4 animate-spin" />
          {{ $t('SIGNATURE.PHOTO.SENDING') }}
        </span>
        <div v-else class="flex flex-wrap gap-2">
          <button
            type="button"
            class="flex items-center gap-1 px-3 py-2 rounded-lg text-label-small font-medium text-white bg-kzsign"
            @click="camera = kind"
          >
            <span class="i-lucide-camera size-4" />
            {{
              isTaken(kind)
                ? $t('SIGNATURE.PHOTO.RETAKE')
                : $t('SIGNATURE.PHOTO.TAKE')
            }}
          </button>
          <button
            v-if="allowsGallery(kind)"
            type="button"
            class="flex items-center gap-1 px-3 py-2 rounded-lg text-label-small bg-n-alpha-2 text-n-slate-12"
            @click="pickFromGallery(kind)"
          >
            <span class="i-lucide-image size-4" />
            {{ $t('SIGNATURE.PHOTO.GALLERY') }}
          </button>
        </div>
      </div>
    </section>

    <p v-if="errorMessage" class="mb-0 text-body-main text-n-ruby-11">
      {{ errorMessage }}
    </p>

    <input
      ref="galleryInput"
      type="file"
      accept="image/*"
      class="hidden"
      @change="fromGallery"
    />
    <CameraCapture
      v-if="camera"
      :kind="camera"
      @captured="send(camera, $event)"
      @close="camera = ''"
    />
  </div>
</template>
