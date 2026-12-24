<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import api from './api';
import { POLL_MS, STEPS } from './constants';
import logo from './assets/kzsign-logo.png';
import DocumentViewer from './components/DocumentViewer.vue';
import LocationBlock from './components/LocationBlock.vue';
import SignatureInput from './components/SignatureInput.vue';
import CodeStep from './components/CodeStep.vue';
import PhotoStep from './components/PhotoStep.vue';

// The customer's KzSign page, made for the phone and always light (even in dark mode), one
// step per screen with the button at the bottom: read the contract → confirm the details (and
// turn on the location when the contract requires it) → the document and selfie photos it asks
// for → sign, drawn or typed → the confirmation codes (WhatsApp and/or e-mail), which also
// confirm the act of signing → signed, with the sealed PDF. The contract can be refused from
// the first step.
const { t, locale } = useI18n();

const contract = ref(null);
const notFound = ref(false);
const step = ref(STEPS.READ);
const accepted = ref(false);
const location = ref(null);
const signatureReady = ref(false);
const signatureInput = ref(null);
const signature = ref(null);
const isBusy = ref(false);
const errorMessage = ref('');
const isRefusing = ref(false);
const refuseReason = ref('');
let poller = null;

const status = computed(() => contract.value?.status);
const pendingCode = computed(() =>
  contract.value?.codes.find(code => !code.done)
);
const expiresAt = computed(() =>
  contract.value
    ? new Date(contract.value.expires_at).toLocaleString(
        locale.value.replace('_', '-'),
        { dateStyle: 'short', timeStyle: 'short' }
      )
    : ''
);
// The AI check of the photos holds the next step while it runs or says they don't match
const IDENTITY_HOLDING = ['checking', 'mismatch', 'locked'];
const needsPhotos = computed(() => contract.value?.photos.required.length > 0);
const photosDone = computed(
  () =>
    contract.value?.photos.taken.length ===
    contract.value?.photos.required.length
);
const identityDone = computed(
  () => accepted.value && (!contract.value?.location_required || location.value)
);
const STATUS_ICONS = {
  signing: 'i-lucide-loader-circle animate-spin text-n-blue-11',
  signed: 'i-lucide-circle-check-big text-kzsign',
  refused: 'i-lucide-circle-x text-n-ruby-11',
  expired: 'i-lucide-clock-alert text-n-amber-11',
  canceled: 'i-lucide-ban text-n-slate-11',
  failed: 'i-lucide-circle-alert text-n-ruby-11',
};
const STATUS_TEXTS = {
  signing: 'SIGNATURE.SIGNING',
  signed: 'SIGNATURE.SIGNED',
  refused: 'SIGNATURE.REFUSED',
  expired: 'SIGNATURE.EXPIRED',
  canceled: 'SIGNATURE.CANCELED',
  failed: 'SIGNATURE.FAILED',
};

const errorOf = error => error?.response?.data?.error || t('SIGNATURE.ERROR');

const stopPolling = () => {
  clearInterval(poller);
  poller = null;
};

const load = async () => {
  try {
    const { data } = await api.show();
    contract.value = data;
    if (data.status !== 'pending') step.value = STEPS.DONE;
    if (data.status !== 'signing') stopPolling();
  } catch (error) {
    notFound.value = true;
    stopPolling();
  }
};

const goTo = next => {
  errorMessage.value = '';
  step.value = next;
  window.scrollTo({ top: 0 });
};

const submit = async () => {
  isBusy.value = true;
  errorMessage.value = '';
  try {
    const { data } = await api.sign({
      accepted: true,
      ...signature.value,
      location: location.value || undefined,
    });
    contract.value = data;
    goTo(STEPS.DONE);
    poller = setInterval(load, POLL_MS);
  } catch (error) {
    errorMessage.value = errorOf(error);
  } finally {
    isBusy.value = false;
  }
};

const finishSignature = async () => {
  signature.value = await signatureInput.value.capture();
  if (pendingCode.value) {
    goTo(STEPS.CODE);
  } else {
    submit();
  }
};

const codeVerified = data => {
  contract.value = data;
  if (!pendingCode.value) submit();
};

const next = () => {
  if (step.value === STEPS.READ) goTo(STEPS.IDENTITY);
  else if (step.value === STEPS.IDENTITY)
    goTo(needsPhotos.value ? STEPS.PHOTOS : STEPS.SIGN);
  else if (step.value === STEPS.PHOTOS) goTo(STEPS.SIGN);
  else if (step.value === STEPS.SIGN) finishSignature();
};

const back = () => {
  const previous = {
    [STEPS.IDENTITY]: STEPS.READ,
    [STEPS.PHOTOS]: STEPS.IDENTITY,
    [STEPS.SIGN]: needsPhotos.value ? STEPS.PHOTOS : STEPS.IDENTITY,
    [STEPS.CODE]: STEPS.SIGN,
  };
  goTo(previous[step.value]);
};

const nextDisabled = computed(
  () =>
    isBusy.value ||
    (step.value === STEPS.IDENTITY && !identityDone.value) ||
    (step.value === STEPS.PHOTOS &&
      (!photosDone.value ||
        IDENTITY_HOLDING.includes(contract.value?.photos.identity))) ||
    (step.value === STEPS.SIGN && !signatureReady.value)
);
const nextLabel = computed(() =>
  step.value === STEPS.SIGN ? t('SIGNATURE.FINISH') : t('SIGNATURE.CONTINUE')
);

const refuse = async () => {
  isBusy.value = true;
  try {
    const { data } = await api.refuse(refuseReason.value.trim());
    contract.value = data;
    isRefusing.value = false;
    goTo(STEPS.DONE);
  } catch (error) {
    errorMessage.value = errorOf(error);
  } finally {
    isBusy.value = false;
  }
};

// Saved as a file: opening a new window after the request would be blocked on phones
const download = async () => {
  try {
    const link = document.createElement('a');
    link.href = await api.documentBlobUrl();
    link.download = `${contract.value.name}.pdf`;
    link.click();
  } catch (error) {
    errorMessage.value = errorOf(error);
  }
};

onMounted(async () => {
  if (!api.hasToken) {
    notFound.value = true;
    return;
  }
  await load();
  if (status.value === 'signing') poller = setInterval(load, POLL_MS);
});

onBeforeUnmount(stopPolling);
</script>

<template>
  <div class="flex flex-col min-h-dvh bg-n-background text-n-slate-12">
    <header
      class="sticky top-0 z-10 flex items-center gap-3 px-4 py-3 border-b bg-n-solid-1 border-n-weak"
    >
      <img :src="logo" alt="KzSign" class="h-7 w-auto" />
      <template v-if="contract">
        <span
          class="ms-auto text-label-small text-n-slate-11 whitespace-nowrap"
        >
          {{
            $t('SIGNATURE.SIGNATURES', { done: status === 'signed' ? 1 : 0 })
          }}
        </span>
        <button
          type="button"
          class="grid place-content-center size-10 rounded-full text-n-slate-12 hover:bg-n-alpha-2"
          :aria-label="$t('SIGNATURE.DOWNLOAD')"
          :title="$t('SIGNATURE.DOWNLOAD')"
          @click="download"
        >
          <span class="i-lucide-download size-5" />
        </button>
      </template>
    </header>

    <main class="flex-1 w-full max-w-2xl px-4 pt-5 pb-32 mx-auto">
      <p v-if="notFound" class="py-16 text-center text-body-main">
        {{ $t('SIGNATURE.NOT_FOUND') }}
      </p>
      <p
        v-else-if="!contract"
        class="py-16 text-center text-body-main text-n-slate-11"
      >
        {{ $t('SIGNATURE.LOADING') }}
      </p>

      <section
        v-else-if="step === STEPS.DONE"
        class="flex flex-col items-center gap-4 py-10 text-center"
      >
        <span class="size-16" :class="STATUS_ICONS[status]" />
        <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
        <p class="mb-0 text-xl font-semibold">{{ $t(STATUS_TEXTS[status]) }}</p>
        <p class="mb-0 text-body-main text-n-slate-11 break-words">
          {{ contract.name }}
        </p>
        <template v-if="status === 'signed'">
          <p class="mb-0 text-label-small text-n-slate-11">
            {{ $t('SIGNATURE.SIGNED_HINT') }}
          </p>
          <button
            type="button"
            class="flex items-center gap-2 px-6 py-3 rounded-xl text-body-main font-medium text-white bg-kzsign"
            @click="download"
          >
            <span class="i-lucide-download size-5" />
            {{ $t('SIGNATURE.DOWNLOAD') }}
          </button>
        </template>
      </section>

      <section v-else-if="step === STEPS.READ" class="flex flex-col gap-4">
        <div class="flex flex-col gap-1 min-w-0">
          <span class="text-label-small text-n-slate-11">
            {{ contract.company }}
          </span>
          <h1 class="mb-0 text-xl font-semibold break-words">
            {{ contract.name }}
          </h1>
          <span class="text-label-small text-n-slate-11">
            {{
              $t('SIGNATURE.READ_FOR', {
                name: contract.signer_name,
                date: expiresAt,
              })
            }}
          </span>
        </div>
        <DocumentViewer :url="api.documentUrl" :headers="api.documentHeaders" />
        <button
          v-if="!isRefusing"
          type="button"
          class="self-center py-2 text-label-small text-n-slate-11 underline"
          @click="isRefusing = true"
        >
          {{ $t('SIGNATURE.REFUSE') }}
        </button>
        <div
          v-else
          class="flex flex-col gap-3 p-4 rounded-2xl bg-n-solid-2 outline outline-1 outline-n-weak"
        >
          <span class="text-body-main font-medium">
            {{ $t('SIGNATURE.REFUSE_TITLE') }}
          </span>
          <textarea
            v-model="refuseReason"
            rows="3"
            maxlength="500"
            class="w-full px-3 py-2 rounded-xl bg-n-alpha-1 outline outline-1 outline-n-weak"
            :placeholder="$t('SIGNATURE.REFUSE_REASON')"
          />
          <div class="flex gap-2">
            <button
              type="button"
              class="flex-1 py-3 rounded-xl text-body-main bg-n-alpha-2"
              @click="isRefusing = false"
            >
              {{ $t('SIGNATURE.BACK') }}
            </button>
            <button
              type="button"
              class="flex-1 py-3 rounded-xl text-body-main font-medium text-white bg-n-ruby-9 disabled:opacity-60"
              :disabled="isBusy"
              @click="refuse"
            >
              {{ $t('SIGNATURE.REFUSE_CONFIRM') }}
            </button>
          </div>
        </div>
      </section>

      <section v-else-if="step === STEPS.IDENTITY" class="flex flex-col gap-4">
        <h1 class="mb-1 text-xl font-semibold">
          {{ $t('SIGNATURE.IDENTITY_TITLE') }}
        </h1>
        <dl
          class="flex flex-col gap-3 p-4 mb-0 rounded-2xl bg-n-solid-2 outline outline-1 outline-n-weak"
        >
          <div class="flex flex-col">
            <dt class="text-label-small text-n-slate-11">
              {{ $t('SIGNATURE.NAME') }}
            </dt>
            <dd class="mb-0 text-body-main break-words">
              {{ contract.signer_name }}
            </dd>
          </div>
          <div v-for="code in contract.codes" :key="code.channel">
            <dt class="text-label-small text-n-slate-11">
              {{
                code.channel === 'email'
                  ? $t('SIGNATURE.EMAIL')
                  : $t('SIGNATURE.WHATSAPP')
              }}
            </dt>
            <dd class="mb-0 text-body-main break-all">
              {{ code.channel === 'email' ? code.to : `•••• ${code.to}` }}
            </dd>
          </div>
        </dl>
        <LocationBlock v-if="contract.location_required" v-model="location" />
        <label
          class="flex items-start gap-3 p-4 rounded-2xl cursor-pointer bg-n-solid-2 outline outline-1 outline-n-weak"
        >
          <input
            v-model="accepted"
            type="checkbox"
            class="mt-0.5 size-5 shrink-0 accent-kzsign"
          />
          <span class="text-body-main">{{ $t('SIGNATURE.ACCEPT') }}</span>
        </label>
      </section>

      <PhotoStep
        v-else-if="step === STEPS.PHOTOS"
        :photos="contract.photos"
        @updated="contract = $event"
      />

      <section v-else-if="step === STEPS.SIGN" class="flex flex-col gap-4">
        <h1 class="mb-0 text-xl font-semibold">
          {{ $t('SIGNATURE.SIGN_TITLE') }}
        </h1>
        <SignatureInput
          ref="signatureInput"
          :allow-draw="contract.draw"
          :allow-type="contract.type"
          :signer-name="contract.signer_name"
          @ready="signatureReady = $event"
        />
      </section>

      <section v-else-if="step === STEPS.CODE && pendingCode" class="py-4">
        <CodeStep
          :key="pendingCode.channel"
          :code="pendingCode"
          @verified="codeVerified"
        />
      </section>

      <p
        v-if="errorMessage"
        class="mt-4 mb-0 text-center text-body-main text-n-ruby-11"
      >
        {{ errorMessage }}
      </p>

      <p
        v-if="contract && step !== STEPS.DONE"
        class="flex items-start gap-2 mt-6 mb-0 text-label-small text-n-slate-10"
      >
        <span class="i-lucide-shield-check size-4 shrink-0 mt-0.5" />
        {{ $t('SIGNATURE.SECURITY') }}
      </p>
    </main>

    <footer
      v-if="contract && step !== STEPS.DONE"
      class="fixed inset-x-0 bottom-0 z-10 border-t bg-n-solid-1 border-n-weak pb-[env(safe-area-inset-bottom)]"
    >
      <div class="flex items-center w-full max-w-2xl gap-3 px-4 py-3 mx-auto">
        <button
          v-if="step !== STEPS.READ"
          type="button"
          class="grid place-content-center size-12 shrink-0 rounded-xl bg-n-alpha-2"
          :aria-label="$t('SIGNATURE.BACK')"
          @click="back"
        >
          <span class="i-lucide-arrow-left size-5 rtl:rotate-180" />
        </button>
        <button
          v-if="step !== STEPS.CODE"
          type="button"
          class="flex items-center justify-center flex-1 h-12 gap-2 rounded-xl text-body-main font-medium text-white bg-kzsign disabled:bg-n-slate-8 disabled:text-n-slate-11"
          :disabled="nextDisabled"
          @click="next"
        >
          <span
            v-if="isBusy"
            class="i-lucide-loader-circle size-5 animate-spin"
          />
          {{ nextLabel }}
        </button>
      </div>
    </footer>
  </div>
</template>

<style lang="scss">
@import './style.scss';
</style>
