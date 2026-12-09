<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useIntervalFn } from '@vueuse/core';
import { useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import {
  CALL_STATES,
  CONNECTION_STATES,
  CONSULT_STATES,
  DTMF_KEYS,
  formatCallDuration,
} from 'dashboard/helper/softphone';
import { frontendURL } from 'dashboard/helper/URLHelper';
import Button from 'dashboard/components-next/button/Button.vue';

const CLOCK_TICK_MS = 1000;

const { t } = useI18n();
const router = useRouter();
const accountId = useMapGetter('getCurrentAccountId');
const {
  connectionState,
  callState,
  remoteNumber,
  matchedContact,
  isMuted,
  isOnHold,
  callStartedAt,
  isPanelOpen,
  isConfigured,
  start,
  stop,
  call,
  answer,
  hangUp,
  toggleMute,
  toggleHold,
  sendDigit,
  transfer,
  consultState,
  consultTarget,
  startConsult,
  cancelConsult,
  completeAttendedTransfer,
} = useSoftphone();

const dialNumber = ref('');
const transferTarget = ref('');
const isTransferOpen = ref(false);
const now = ref(Date.now());

const isIdle = computed(() => callState.value === CALL_STATES.IDLE);
const isIncoming = computed(() => callState.value === CALL_STATES.INCOMING);
const isInCall = computed(() => callState.value === CALL_STATES.IN_CALL);

const statusDotClass = computed(() => {
  if (connectionState.value === CONNECTION_STATES.REGISTERED) {
    return 'bg-n-teal-9';
  }
  if (connectionState.value === CONNECTION_STATES.CONNECTING) {
    return 'bg-n-amber-9';
  }
  return 'bg-n-ruby-9';
});

const callerLabel = computed(
  () => matchedContact.value?.name || remoteNumber.value
);

const callDurationLabel = computed(() =>
  callStartedAt.value
    ? formatCallDuration((now.value - callStartedAt.value) / 1000)
    : ''
);

const callStatusLabel = computed(() => {
  if (isIncoming.value) return t('SOFTPHONE.CALL.INCOMING');
  if (callState.value === CALL_STATES.CALLING) {
    return t('SOFTPHONE.CALL.CALLING');
  }
  return t('SOFTPHONE.CALL.IN_CALL');
});

const connectionLabel = computed(() => {
  const labels = {
    [CONNECTION_STATES.NOT_CONFIGURED]: t('SOFTPHONE.STATUS.NOT_CONFIGURED'),
    [CONNECTION_STATES.CONNECTING]: t('SOFTPHONE.STATUS.CONNECTING'),
    [CONNECTION_STATES.REGISTERED]: t('SOFTPHONE.STATUS.REGISTERED'),
    [CONNECTION_STATES.DISCONNECTED]: t('SOFTPHONE.STATUS.DISCONNECTED'),
    [CONNECTION_STATES.FAILED]: t('SOFTPHONE.STATUS.FAILED'),
  };
  return labels[connectionState.value];
});

useIntervalFn(() => {
  now.value = Date.now();
}, CLOCK_TICK_MS);

const pressKey = key => {
  if (isInCall.value) {
    sendDigit(key);
    return;
  }
  dialNumber.value += key;
};

const placeCall = () => {
  if (!dialNumber.value) return;
  call(dialNumber.value);
  dialNumber.value = '';
};

const isConsulting = computed(() => consultState.value !== CONSULT_STATES.NONE);
const isConsultTalking = computed(
  () => consultState.value === CONSULT_STATES.TALKING
);

const confirmTransfer = () => {
  transfer(transferTarget.value);
  transferTarget.value = '';
  isTransferOpen.value = false;
};

const consultFirst = () => {
  startConsult(transferTarget.value);
  transferTarget.value = '';
  isTransferOpen.value = false;
};

const openContact = () => {
  if (!matchedContact.value) return;
  router.push(
    frontendURL(
      `accounts/${accountId.value}/contacts/${matchedContact.value.id}`
    )
  );
};

onMounted(() => {
  start().catch(() => {});
});

onBeforeUnmount(stop);
</script>

<template>
  <div>
    <div
      v-if="isConfigured"
      class="fixed bottom-4 end-4 z-40 flex flex-col items-end gap-2"
    >
      <div
        v-if="isPanelOpen || !isIdle"
        class="w-72 p-4 flex flex-col gap-3 rounded-2xl bg-n-surface-1 outline outline-1 -outline-offset-1 outline-n-weak shadow-lg"
      >
        <div class="flex items-center justify-between">
          <span
            class="flex items-center gap-2 text-label-small text-n-slate-11"
          >
            <span class="size-2 rounded-full" :class="statusDotClass" />
            {{ connectionLabel }}
          </span>
          <Button
            v-if="isIdle"
            icon="i-lucide-x"
            ghost
            slate
            xs
            @click="isPanelOpen = false"
          />
        </div>

        <template v-if="!isIdle">
          <div class="flex flex-col items-center gap-1 py-2">
            <span class="text-label-small text-n-slate-11">
              {{ callStatusLabel }}
            </span>
            <button
              type="button"
              class="text-heading-2 text-n-slate-12 truncate max-w-full"
              :class="{ 'hover:underline': matchedContact }"
              @click="openContact"
            >
              {{ callerLabel }}
            </button>
            <span
              v-if="matchedContact"
              class="text-label-small text-n-slate-11"
            >
              {{ remoteNumber }}
            </span>
            <span
              v-if="isInCall"
              class="text-body-main tabular-nums text-n-slate-12"
            >
              {{ callDurationLabel }}
            </span>
          </div>

          <div v-if="isIncoming" class="grid grid-cols-2 gap-2">
            <Button
              :label="$t('SOFTPHONE.CALL.ANSWER')"
              icon="i-lucide-phone"
              class="justify-center"
              @click="answer"
            />
            <Button
              :label="$t('SOFTPHONE.CALL.DECLINE')"
              icon="i-lucide-phone-off"
              ruby
              class="justify-center"
              @click="hangUp"
            />
          </div>

          <template v-else>
            <div v-if="isInCall" class="grid grid-cols-3 gap-2">
              <Button
                v-tooltip.top="$t('SOFTPHONE.CALL.MUTE')"
                :icon="isMuted ? 'i-lucide-mic-off' : 'i-lucide-mic'"
                :faded="!isMuted"
                slate
                class="justify-center"
                @click="toggleMute"
              />
              <Button
                v-tooltip.top="$t('SOFTPHONE.CALL.HOLD')"
                :icon="isOnHold ? 'i-lucide-play' : 'i-lucide-pause'"
                :faded="!isOnHold"
                slate
                class="justify-center"
                @click="toggleHold"
              />
              <Button
                v-tooltip.top="$t('SOFTPHONE.CALL.TRANSFER')"
                icon="i-lucide-phone-forwarded"
                faded
                slate
                class="justify-center"
                @click="isTransferOpen = !isTransferOpen"
              />
            </div>
            <div
              v-if="isTransferOpen && !isConsulting"
              class="flex flex-col gap-2"
            >
              <input
                v-model="transferTarget"
                type="tel"
                class="!mb-0"
                :placeholder="$t('SOFTPHONE.CALL.TRANSFER_PLACEHOLDER')"
                @keyup.enter="consultFirst"
              />
              <div class="grid grid-cols-2 gap-2">
                <Button
                  :label="$t('SOFTPHONE.CALL.CONSULT_FIRST')"
                  sm
                  class="justify-center"
                  @click="consultFirst"
                />
                <Button
                  :label="$t('SOFTPHONE.CALL.TRANSFER_DIRECT')"
                  sm
                  slate
                  faded
                  class="justify-center"
                  @click="confirmTransfer"
                />
              </div>
            </div>
            <div
              v-if="isConsulting"
              class="flex flex-col gap-2 p-2 rounded-lg bg-n-amber-9/10"
            >
              <span class="text-label-small text-n-amber-11">
                {{
                  isConsultTalking
                    ? $t('SOFTPHONE.CALL.CONSULT_TALKING', {
                        target: consultTarget,
                      })
                    : $t('SOFTPHONE.CALL.CONSULT_CALLING', {
                        target: consultTarget,
                      })
                }}
              </span>
              <Button
                :label="$t('SOFTPHONE.CALL.CONSULT_COMPLETE')"
                icon="i-lucide-phone-forwarded"
                :disabled="!isConsultTalking"
                sm
                class="justify-center"
                @click="completeAttendedTransfer"
              />
              <Button
                :label="$t('SOFTPHONE.CALL.CONSULT_CANCEL')"
                slate
                faded
                sm
                class="justify-center"
                @click="cancelConsult"
              />
            </div>
            <Button
              :label="$t('SOFTPHONE.CALL.HANG_UP')"
              icon="i-lucide-phone-off"
              ruby
              class="justify-center"
              @click="hangUp"
            />
          </template>
        </template>

        <input
          v-if="isIdle"
          v-model="dialNumber"
          type="tel"
          class="!mb-0 text-center text-heading-2"
          :placeholder="$t('SOFTPHONE.DIAL_PLACEHOLDER')"
          @keyup.enter="placeCall"
        />

        <div v-if="isIdle || isInCall" class="grid grid-cols-3 gap-2">
          <Button
            v-for="key in DTMF_KEYS"
            :key="key"
            :label="key"
            faded
            slate
            class="justify-center"
            @click="pressKey(key)"
          />
        </div>

        <Button
          v-if="isIdle"
          :label="$t('SOFTPHONE.CALL.DIAL')"
          icon="i-lucide-phone"
          :disabled="
            !dialNumber || connectionState !== CONNECTION_STATES.REGISTERED
          "
          class="justify-center"
          @click="placeCall"
        />
      </div>

      <button
        v-if="isIdle"
        type="button"
        class="relative flex items-center justify-center size-12 rounded-full bg-n-brand text-white shadow-lg"
        :title="$t('SOFTPHONE.TITLE')"
        @click="isPanelOpen = !isPanelOpen"
      >
        <span class="i-lucide-phone size-5" />
        <span
          class="absolute top-1 end-1 size-2.5 rounded-full outline outline-2 outline-n-surface-1"
          :class="statusDotClass"
        />
      </button>
    </div>
  </div>
</template>
