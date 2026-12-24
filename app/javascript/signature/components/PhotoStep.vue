<script setup>
import { computed, nextTick, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import api from '../api';
import { fileToJpeg } from '../helpers/photo';
import CameraCapture from './CameraCapture.vue';

const props = defineProps({
  photos: { type: Object, required: true },
});
const emit = defineEmits(['updated']);
// The photos the contract asks for. The customer first says which document they have (CNH,
// new or old RG, digital CNH) and only its sides are asked for; then one card each in order
// (document front, back, selfie): the camera with its frame, or for the document a photo or
// PDF from the phone when the model allows (the digital CNH only from the phone). Each photo
// goes to the server as soon as it is taken. Emits updated with the contract's new state.
const DOCUMENT_ICONS = {
  cnh: 'i-lucide-id-card',
  cin: 'i-lucide-contact-round',
  rg: 'i-lucide-book-user',
  digital: 'i-lucide-file-text',
};
const PDF_TYPE = 'application/pdf';
// While the AI checks the photos: the contract is asked again every POLL_MS and the message
// under the spinner changes every STEP_MS, so the customer sees it working
const IDENTITY_POLL_MS = 2500;
const IDENTITY_STEP_MS = 1800;
const MAX_FILE_BYTES = 8 * 1024 * 1024;
const { t } = useI18n();

const camera = ref('');
const sending = ref('');
const errorMessage = ref('');
const previews = ref({});

const revoke = url => {
  if (url !== PDF_TYPE) URL.revokeObjectURL(url);
};
const galleryInput = ref(null);
let galleryKind = '';

const choosing = ref(false);
const askDocument = computed(
  () => props.photos.document && (!props.photos.document_type || choosing.value)
);
const isDigital = computed(() => props.photos.document_type === 'digital');
const cards = computed(() => (askDocument.value ? [] : props.photos.required));

const identity = computed(() => props.photos.identity || 'none');
const isLocked = computed(() => identity.value === 'locked');
const checkingSteps = computed(() =>
  t('SIGNATURE.PHOTO.IDENTITY.CHECKING_STEPS').split('\n')
);
const checkingStep = ref(0);
const identityPanel = ref(null);
let identityPoll = null;
let stepTimer = null;

const stopChecking = () => {
  clearInterval(stepTimer);
  stepTimer = null;
};

const stopPolling = () => {
  clearInterval(identityPoll);
  identityPoll = null;
};

const startChecking = () => {
  if (stepTimer) return;
  checkingStep.value = 0;
  stepTimer = setInterval(() => {
    checkingStep.value = Math.min(
      checkingStep.value + 1,
      checkingSteps.value.length - 1
    );
  }, IDENTITY_STEP_MS);
};

// While the check runs, and while it holds the signature (the team may approve it), the
// contract is asked again, so the page moves on by itself
const startPolling = () => {
  if (identityPoll) return;
  identityPoll = setInterval(async () => {
    try {
      const { data } = await api.show();
      emit('updated', data);
    } catch (error) {
      // the next try asks again
    }
  }, IDENTITY_POLL_MS);
};

// The check and its answer come into view, below the photo cards
const showIdentity = async () => {
  await nextTick();
  identityPanel.value?.scrollIntoView({ behavior: 'smooth', block: 'center' });
};

watch(
  identity,
  value => {
    if (value === 'checking') startChecking();
    else stopChecking();
    if (['checking', 'mismatch', 'locked'].includes(value)) startPolling();
    else stopPolling();
    // a mismatch asks for all the photos again: the old ones leave the cards
    if (value === 'mismatch') {
      Object.values(previews.value).forEach(revoke);
      previews.value = {};
    }
    if (value !== 'none') showIdentity();
  },
  { immediate: true }
);

const isTaken = kind => props.photos.taken.includes(kind);
const allowsGallery = kind => props.photos.upload && kind !== 'selfie';
const allowsCamera = kind => kind === 'selfie' || !isDigital.value;

const label = kind => {
  if (kind === 'selfie') return 'SIGNATURE.PHOTO.SELFIE';
  if (isDigital.value) return 'SIGNATURE.PHOTO.DOCUMENT_FILE';
  if (props.photos.document_type === 'rg')
    return `SIGNATURE.PHOTO.${kind.toUpperCase()}`;
  return 'SIGNATURE.PHOTO.DOCUMENT_ONE';
};

const chooseDocument = async type => {
  sending.value = 'document';
  errorMessage.value = '';
  try {
    const { data } = await api.chooseDocument(type);
    choosing.value = false;
    emit('updated', data);
  } catch (error) {
    errorMessage.value = error?.response?.data?.error || t('SIGNATURE.ERROR');
  } finally {
    sending.value = '';
  }
};

const send = async (kind, blob) => {
  camera.value = '';
  sending.value = kind;
  errorMessage.value = '';
  try {
    const { data } = await api.sendPhoto(kind, blob);
    if (previews.value[kind]) revoke(previews.value[kind]);
    previews.value = {
      ...previews.value,
      [kind]: blob.type === PDF_TYPE ? PDF_TYPE : URL.createObjectURL(blob),
    };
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
  if (!file) return;
  if (file.type !== PDF_TYPE) {
    send(galleryKind, await fileToJpeg(file));
    return;
  }
  if (file.size > MAX_FILE_BYTES)
    errorMessage.value = t('SIGNATURE.PHOTO.TOO_BIG');
  else send(galleryKind, file);
};

onBeforeUnmount(() => {
  stopChecking();
  stopPolling();
  Object.values(previews.value).forEach(revoke);
});
</script>

<template>
  <div class="flex flex-col gap-4">
    <h1 class="mb-0 text-xl font-semibold">
      {{ $t('SIGNATURE.PHOTO.TITLE') }}
    </h1>
    <p class="mb-0 text-body-main text-n-slate-11">
      {{ $t('SIGNATURE.PHOTO.WHY') }}
    </p>
    <p
      v-if="photos.ai_check"
      class="flex gap-2 mb-0 p-3 rounded-xl text-label-small text-n-slate-11 bg-n-alpha-2"
    >
      <span class="i-lucide-sparkles size-4 shrink-0 mt-0.5 text-kzsign" />
      {{ $t('SIGNATURE.PHOTO.AI_NOTICE') }}
    </p>

    <fieldset v-if="askDocument" class="flex flex-col gap-3">
      <legend class="mb-3 text-body-main font-medium">
        {{ $t('SIGNATURE.PHOTO.DOCUMENT.TITLE') }}
      </legend>
      <button
        v-for="type in photos.document_types"
        :key="type"
        type="button"
        class="flex items-center gap-4 p-4 text-start rounded-2xl outline outline-1 disabled:opacity-60"
        :class="
          photos.document_type === type
            ? 'outline-kzsign bg-kzsign-soft'
            : 'outline-n-weak bg-n-solid-2'
        "
        :disabled="sending === 'document'"
        @click="chooseDocument(type)"
      >
        <span
          class="grid place-content-center shrink-0 size-12 rounded-xl bg-n-alpha-2"
        >
          <span class="size-6 text-kzsign" :class="DOCUMENT_ICONS[type]" />
        </span>
        <span class="flex flex-col gap-1 min-w-0">
          <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
          <span class="text-body-main font-medium">{{
            $t(`SIGNATURE.PHOTO.DOCUMENT.${type.toUpperCase()}.TITLE`)
          }}</span>
          <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
          <span class="text-label-small text-n-slate-11">{{
            $t(`SIGNATURE.PHOTO.DOCUMENT.${type.toUpperCase()}.TEXT`)
          }}</span>
        </span>
      </button>
    </fieldset>

    <div
      v-else-if="photos.document"
      class="flex items-center justify-between gap-3 px-4 py-3 rounded-xl bg-n-alpha-2"
    >
      <span class="flex items-center gap-2 text-body-main font-medium">
        <span
          class="size-5 text-kzsign"
          :class="DOCUMENT_ICONS[photos.document_type]"
        />
        <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
        {{
          $t(
            `SIGNATURE.PHOTO.DOCUMENT.${photos.document_type.toUpperCase()}.TITLE`
          )
        }}
      </span>
      <button
        type="button"
        class="text-label-small font-medium text-kzsign"
        @click="choosing = true"
      >
        {{ $t('SIGNATURE.PHOTO.DOCUMENT.CHANGE') }}
      </button>
    </div>

    <section
      v-for="kind in cards"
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
        <span
          v-if="previews[kind] === PDF_TYPE"
          class="flex flex-col items-center text-label-small font-medium text-n-slate-11"
        >
          <span class="i-lucide-file-text size-7" />
          {{ $t('SIGNATURE.PHOTO.PDF_SENT') }}
        </span>
        <img
          v-else-if="previews[kind]"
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
          {{ $t(label(kind)) }}
        </span>
        <span
          v-if="sending === kind"
          class="flex items-center gap-2 text-label-small text-n-slate-11"
        >
          <span class="i-lucide-loader-circle size-4 animate-spin" />
          {{ $t('SIGNATURE.PHOTO.SENDING') }}
        </span>
        <div v-else-if="!isLocked" class="flex flex-wrap gap-2">
          <button
            v-if="allowsCamera(kind)"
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
            class="flex items-center gap-1 px-3 py-2 rounded-lg text-label-small"
            :class="
              allowsCamera(kind)
                ? 'bg-n-alpha-2 text-n-slate-12'
                : 'font-medium text-white bg-kzsign'
            "
            @click="pickFromGallery(kind)"
          >
            <span
              class="size-4"
              :class="allowsCamera(kind) ? 'i-lucide-image' : 'i-lucide-upload'"
            />
            {{
              allowsCamera(kind)
                ? $t('SIGNATURE.PHOTO.GALLERY')
                : $t('SIGNATURE.PHOTO.FILE')
            }}
          </button>
        </div>
      </div>
    </section>

    <div ref="identityPanel">
      <section
        v-if="identity === 'checking'"
        class="flex flex-col items-center gap-3 p-5 text-center rounded-2xl bg-kzsign-soft outline outline-1 outline-kzsign/30"
        aria-live="polite"
      >
        <span class="relative grid place-content-center size-14">
          <span
            class="absolute inset-0 rounded-full border-4 border-kzsign/20 border-t-kzsign animate-spin"
          />
          <span class="i-lucide-scan-face size-6 text-kzsign" />
        </span>
        <span class="text-body-main font-semibold">
          {{ $t('SIGNATURE.PHOTO.IDENTITY.CHECKING_TITLE') }}
        </span>
        <Transition
          mode="out-in"
          enter-active-class="transition duration-300"
          enter-from-class="opacity-0 translate-y-1"
          leave-active-class="transition duration-200"
          leave-to-class="opacity-0 -translate-y-1"
        >
          <span :key="checkingStep" class="text-label-small text-n-slate-11">
            {{ checkingSteps[checkingStep] }}
          </span>
        </Transition>
        <span class="flex gap-1.5">
          <span
            v-for="(item, index) in checkingSteps"
            :key="item"
            class="h-1.5 rounded-full transition-all duration-300"
            :class="
              index <= checkingStep ? 'w-6 bg-kzsign' : 'w-1.5 bg-kzsign/25'
            "
          />
        </span>
        <span class="text-label-small text-n-slate-10">
          {{ $t('SIGNATURE.PHOTO.IDENTITY.CHECKING_HINT') }}
        </span>
      </section>
      <p
        v-else-if="identity === 'ok' && photos.ai_check"
        class="flex items-center gap-2 mb-0 text-body-main text-kzsign"
      >
        <span class="i-lucide-shield-check size-5" />
        {{ $t('SIGNATURE.PHOTO.IDENTITY.OK') }}
      </p>
      <p
        v-else-if="identity === 'mismatch' || isLocked"
        class="flex gap-2 mb-0 p-4 rounded-2xl text-body-main text-n-ruby-11 bg-n-ruby-3"
        role="alert"
      >
        <span class="i-lucide-shield-alert size-5 shrink-0 mt-0.5" />
        {{
          isLocked
            ? $t('SIGNATURE.PHOTO.IDENTITY.LOCKED')
            : $t('SIGNATURE.PHOTO.IDENTITY.MISMATCH')
        }}
      </p>
    </div>

    <p v-if="errorMessage" class="mb-0 text-body-main text-n-ruby-11">
      {{ errorMessage }}
    </p>

    <input
      ref="galleryInput"
      type="file"
      accept="image/*,application/pdf"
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
