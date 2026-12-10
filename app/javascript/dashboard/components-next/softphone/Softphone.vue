<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useIntervalFn, useStorage } from '@vueuse/core';
import CallLogsAPI from 'dashboard/api/callLogs';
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
import FloatingWindow from 'dashboard/components-next/floatingWindow/FloatingWindow.vue';
import SoftphoneHistory from './SoftphoneHistory.vue';

const CLOCK_TICK_MS = 1000;
const WINDOW_WIDTH_REM = 18;
// The call is logged by the browser right after it ends, so the list waits a moment
const HISTORY_RELOAD_DELAY_MS = 2000;
const TABS = { KEYPAD: 'keypad', HISTORY: 'history' };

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
const activeTab = ref(TABS.KEYPAD);
const history = ref([]);
const isLoadingHistory = ref(false);
// Missed calls newer than the last look at the history get a badge on its tab
const historySeenAt = useStorage('kzchat-softphone-history-seen', 0);

const unseenMissed = computed(
  () =>
    history.value.filter(
      item => item.status === 'missed' && item.started_at > historySeenAt.value
    ).length
);

const loadHistory = async () => {
  isLoadingHistory.value = true;
  try {
    const response = await CallLogsAPI.recent();
    history.value = response.data.payload;
  } catch (error) {
    // The list keeps what it had; the next call or opening reloads it
  } finally {
    isLoadingHistory.value = false;
  }
};

const markHistorySeen = () => {
  historySeenAt.value = Math.floor(Date.now() / 1000);
};

const selectTab = tab => {
  activeTab.value = tab;
  if (tab === TABS.HISTORY) {
    loadHistory();
    markHistorySeen();
  }
};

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

const callBack = phone => {
  activeTab.value = TABS.KEYPAD;
  call(phone);
};

watch(callState, state => {
  if (state !== CALL_STATES.IDLE) return;
  setTimeout(() => {
    loadHistory();
    if (activeTab.value === TABS.HISTORY) markHistorySeen();
  }, HISTORY_RELOAD_DELAY_MS);
});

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
  loadHistory();
});

onBeforeUnmount(stop);
</script>

<template>
  <div>
    <FloatingWindow
      v-if="isConfigured && (isPanelOpen || !isIdle)"
      :title="$t('SOFTPHONE.TITLE')"
      storage-key="softphone"
      :width="WINDOW_WIDTH_REM"
      :closable="isIdle"
      @close="isPanelOpen = false"
    >
      <template #title>
        <span
          class="size-2 flex-shrink-0 rounded-full"
          :class="statusDotClass"
        />
        <span class="text-label-small text-n-slate-12 truncate">
          {{ connectionLabel }}
        </span>
      </template>
      <div class="p-4 flex flex-col gap-3">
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

        <div v-if="isIdle" class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
          <button
            v-for="tab in Object.values(TABS)"
            :key="tab"
            type="button"
            class="flex flex-1 items-center justify-center gap-1 py-1 rounded-md text-label-small"
            :class="
              activeTab === tab
                ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
                : 'text-n-slate-11 hover:text-n-slate-12'
            "
            @click="selectTab(tab)"
          >
            {{
              tab === TABS.KEYPAD
                ? $t('SOFTPHONE.TABS.KEYPAD')
                : $t('SOFTPHONE.TABS.HISTORY')
            }}
            <span
              v-if="tab === TABS.HISTORY && unseenMissed"
              class="min-w-4 h-4 px-1 grid place-content-center rounded-full bg-n-ruby-9 text-white text-xxs leading-none"
            >
              {{ unseenMissed }}
            </span>
          </button>
        </div>

        <SoftphoneHistory
          v-if="isIdle && activeTab === TABS.HISTORY"
          :calls="history"
          :is-loading="isLoadingHistory"
          :can-call="connectionState === CONNECTION_STATES.REGISTERED"
          @call="callBack"
        />

        <input
          v-if="isIdle && activeTab === TABS.KEYPAD"
          v-model="dialNumber"
          type="tel"
          class="!mb-0 text-center text-heading-2"
          :placeholder="$t('SOFTPHONE.DIAL_PLACEHOLDER')"
          @keyup.enter="placeCall"
        />

        <div
          v-if="(isIdle && activeTab === TABS.KEYPAD) || isInCall"
          class="grid grid-cols-3 gap-2"
        >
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
          v-if="isIdle && activeTab === TABS.KEYPAD"
          :label="$t('SOFTPHONE.CALL.DIAL')"
          icon="i-lucide-phone"
          :disabled="
            !dialNumber || connectionState !== CONNECTION_STATES.REGISTERED
          "
          class="justify-center"
          @click="placeCall"
        />
      </div>
    </FloatingWindow>
  </div>
</template>
