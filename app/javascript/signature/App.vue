<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import api from './api';
import DocumentViewer from './components/DocumentViewer.vue';
import SignaturePad from './components/SignaturePad.vue';

// The customer's signing page: read the contract, confirm the code sent to their WhatsApp
// (when the contract asks for it), sign by drawing or typing the name and accept, or refuse.
// After signing it waits for the sealed PDF.
const { t, locale } = useI18n();

const RESEND_SECONDS = 60;
const POLL_MS = 3000;
const CODE_LENGTH = 6;

const contract = ref(null);
const notFound = ref(false);
const isBusy = ref(false);
const errorMessage = ref('');
const code = ref('');
const resendIn = ref(0);
const mode = ref('draw');
const drawing = ref('');
const typedName = ref('');
const accepted = ref(false);
const shareLocation = ref(false);
const isRefusing = ref(false);
const refuseReason = ref('');
let timer = null;
let poller = null;

const status = computed(() => contract.value?.status);
const needsCode = computed(
  () => contract.value?.otp_required && !contract.value?.otp_done
);
const signStep = computed(() => (contract.value?.otp_required ? 2 : 1));
const canSign = computed(
  () =>
    !needsCode.value &&
    accepted.value &&
    (mode.value === 'draw' ? drawing.value : typedName.value.trim())
);
const expiresAt = computed(() =>
  contract.value
    ? new Date(contract.value.expires_at).toLocaleString(
        locale.value.replace('_', '-')
      )
    : ''
);

const errorOf = error => error?.response?.data?.error || t('SIGNATURE.ERROR');

const startResendTimer = () => {
  resendIn.value = RESEND_SECONDS;
  clearInterval(timer);
  timer = setInterval(() => {
    resendIn.value -= 1;
    if (resendIn.value <= 0) clearInterval(timer);
  }, 1000);
};

const stopPolling = () => {
  clearInterval(poller);
  poller = null;
};

const load = async () => {
  try {
    const { data } = await api.show();
    contract.value = data;
    if (data.status !== 'signing') stopPolling();
  } catch (error) {
    notFound.value = true;
    stopPolling();
  }
};

const run = async action => {
  isBusy.value = true;
  errorMessage.value = '';
  try {
    const { data } = await action();
    contract.value = data;
    return true;
  } catch (error) {
    errorMessage.value = errorOf(error);
    return false;
  } finally {
    isBusy.value = false;
  }
};

const sendCode = async () => {
  if (await run(api.sendCode)) startResendTimer();
};

const verifyCode = () => run(() => api.verifyCode(code.value));

const currentLocation = () =>
  new Promise(resolve => {
    if (!shareLocation.value || !navigator.geolocation) {
      resolve(null);
      return;
    }
    navigator.geolocation.getCurrentPosition(
      ({ coords }) =>
        resolve({
          latitude: coords.latitude,
          longitude: coords.longitude,
          accuracy: coords.accuracy,
        }),
      () => resolve(null),
      { timeout: 10000 }
    );
  });

const sign = async () => {
  const location = await currentLocation();
  const payload = {
    accepted: true,
    signature: mode.value === 'draw' ? drawing.value : undefined,
    typed_name: mode.value === 'type' ? typedName.value.trim() : undefined,
    location: location || undefined,
  };
  if (await run(() => api.sign(payload))) {
    poller = setInterval(load, POLL_MS);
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

const refuse = async () => {
  if (await run(() => api.refuse(refuseReason.value.trim()))) {
    isRefusing.value = false;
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

onBeforeUnmount(() => {
  clearInterval(timer);
  stopPolling();
});
</script>

<template>
  <main class="min-h-screen px-4 py-6 bg-n-background text-n-slate-12">
    <div class="flex flex-col max-w-2xl gap-5 mx-auto">
      <p v-if="notFound" class="py-16 text-center text-body-main">
        {{ $t('SIGNATURE.NOT_FOUND') }}
      </p>
      <p
        v-else-if="!contract"
        class="py-16 text-center text-body-main text-n-slate-11"
      >
        {{ $t('SIGNATURE.LOADING') }}
      </p>

      <template v-else>
        <header class="flex flex-col gap-1">
          <span class="text-label-small text-n-slate-11">
            {{ contract.company }}
          </span>
          <h1 class="text-heading-1">{{ contract.name }}</h1>
          <span class="text-body-main text-n-slate-11">
            {{ $t('SIGNATURE.FOR', { name: contract.signer_name }) }}
          </span>
        </header>

        <section
          v-if="status !== 'pending'"
          class="flex flex-col items-center gap-3 p-6 text-center rounded-xl bg-n-solid-2"
        >
          <span
            class="size-10"
            :class="{
              'i-lucide-loader-circle animate-spin text-n-blue-11':
                status === 'signing',
              'i-lucide-circle-check text-n-teal-11': status === 'signed',
              'i-lucide-circle-x text-n-ruby-11': [
                'refused',
                'expired',
                'failed',
              ].includes(status),
            }"
          />
          <p class="text-body-main">
            {{ $t(`SIGNATURE.${status.toUpperCase()}`) }}
          </p>
          <template v-if="status === 'signed'">
            <p class="text-label-small text-n-slate-11">
              {{ $t('SIGNATURE.SIGNED_HINT') }}
            </p>
            <button
              type="button"
              class="text-body-main text-n-blue-11 underline"
              @click="download"
            >
              {{ $t('SIGNATURE.DOWNLOAD') }}
            </button>
          </template>
        </section>

        <template v-else>
          <section class="flex flex-col gap-2">
            <div class="flex items-center justify-between">
              <h2 class="text-heading-3">{{ $t('SIGNATURE.READ') }}</h2>
              <button
                type="button"
                class="text-label-small text-n-blue-11 underline"
                @click="download"
              >
                {{ $t('SIGNATURE.DOWNLOAD') }}
              </button>
            </div>
            <DocumentViewer
              :url="api.documentUrl"
              :headers="api.documentHeaders"
            />
            <span class="text-label-small text-n-slate-11">
              {{ $t('SIGNATURE.EXPIRES', { date: expiresAt }) }}
            </span>
          </section>

          <section
            v-if="contract.otp_required"
            class="flex flex-col gap-3 p-4 rounded-xl bg-n-solid-2"
          >
            <h2 class="text-heading-3">{{ $t('SIGNATURE.STEP_CODE') }}</h2>
            <p
              v-if="contract.otp_done"
              class="flex items-center gap-2 text-body-main text-n-teal-11"
            >
              <span class="i-lucide-shield-check size-5" />
              {{ $t('SIGNATURE.CODE_OK') }}
            </p>
            <template v-else>
              <p class="text-body-main text-n-slate-11">
                {{ $t('SIGNATURE.CODE_HINT', { end: contract.phone_end }) }}
              </p>
              <Button
                :label="
                  resendIn > 0
                    ? $t('SIGNATURE.RESEND_IN', { seconds: resendIn })
                    : contract.otp_sent_at
                      ? $t('SIGNATURE.RESEND_CODE')
                      : $t('SIGNATURE.SEND_CODE')
                "
                icon="i-lucide-message-circle"
                :disabled="isBusy || resendIn > 0"
                :variant="contract.otp_sent_at ? 'faded' : 'solid'"
                @click="sendCode"
              />
              <div v-if="contract.otp_sent_at" class="flex gap-2">
                <input
                  v-model="code"
                  inputmode="numeric"
                  autocomplete="one-time-code"
                  :maxlength="CODE_LENGTH"
                  :placeholder="$t('SIGNATURE.CODE_LABEL')"
                  class="flex-1 px-3 py-2 tracking-widest text-center border rounded-lg bg-n-solid-1 border-n-weak text-heading-2"
                />
                <Button
                  :label="$t('SIGNATURE.CONFIRM_CODE')"
                  :disabled="isBusy || code.length !== CODE_LENGTH"
                  @click="verifyCode"
                />
              </div>
            </template>
          </section>

          <section
            class="flex flex-col gap-3 p-4 rounded-xl bg-n-solid-2"
            :class="{ 'opacity-50 pointer-events-none': needsCode }"
          >
            <h2 class="text-heading-3">
              {{ $t('SIGNATURE.STEP_SIGN', { number: signStep }) }}
            </h2>
            <div class="flex gap-2">
              <Button
                v-for="item in ['draw', 'type']"
                :key="item"
                :label="$t(`SIGNATURE.${item.toUpperCase()}`)"
                :variant="mode === item ? 'solid' : 'faded'"
                :color="mode === item ? 'blue' : 'slate'"
                sm
                @click="mode = item"
              />
            </div>
            <SignaturePad
              v-if="mode === 'draw'"
              @change="value => (drawing = value)"
            />
            <input
              v-else
              v-model="typedName"
              :placeholder="$t('SIGNATURE.TYPED_LABEL')"
              class="px-3 py-2 border rounded-lg bg-n-solid-1 border-n-weak text-body-main"
            />
            <label class="flex items-start gap-2 text-body-main">
              <input v-model="accepted" type="checkbox" class="mt-1" />
              {{ $t('SIGNATURE.ACCEPT') }}
            </label>
            <label
              class="flex items-center gap-2 text-label-small text-n-slate-11"
            >
              <input v-model="shareLocation" type="checkbox" />
              {{ $t('SIGNATURE.LOCATION') }}
            </label>
            <Button
              :label="$t('SIGNATURE.SIGN')"
              icon="i-lucide-pen-line"
              :disabled="!canSign || isBusy"
              :is-loading="isBusy"
              @click="sign"
            />
          </section>

          <p v-if="errorMessage" class="text-body-main text-n-ruby-11">
            {{ errorMessage }}
          </p>

          <section class="flex flex-col gap-2">
            <button
              v-if="!isRefusing"
              type="button"
              class="self-center text-label-small text-n-slate-11 underline"
              @click="isRefusing = true"
            >
              {{ $t('SIGNATURE.REFUSE') }}
            </button>
            <div v-else class="flex flex-col gap-2 p-4 rounded-xl bg-n-solid-2">
              <h2 class="text-heading-3">{{ $t('SIGNATURE.REFUSE_TITLE') }}</h2>
              <textarea
                v-model="refuseReason"
                rows="3"
                :placeholder="$t('SIGNATURE.REFUSE_REASON')"
                class="px-3 py-2 border rounded-lg bg-n-solid-1 border-n-weak text-body-main"
              />
              <div class="flex gap-2">
                <Button
                  :label="$t('SIGNATURE.REFUSE_CONFIRM')"
                  color="ruby"
                  sm
                  :disabled="isBusy"
                  @click="refuse"
                />
                <Button
                  :label="$t('SIGNATURE.CANCEL')"
                  variant="faded"
                  color="slate"
                  sm
                  @click="isRefusing = false"
                />
              </div>
            </div>
          </section>
        </template>

        <p class="text-center text-label-small text-n-slate-10">
          <span class="i-lucide-lock size-3" />
          {{ $t('SIGNATURE.SECURITY') }}
        </p>
      </template>
    </div>
  </main>
</template>

<style lang="scss">
@import './style.scss';
</style>
