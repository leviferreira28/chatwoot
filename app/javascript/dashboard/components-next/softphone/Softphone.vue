<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useIntervalFn, useStorage } from '@vueuse/core';
import { useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import CallLogsAPI from 'dashboard/api/callLogs';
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
import SoftphoneExtensions from './SoftphoneExtensions.vue';
import SoftphoneAudioSettings from './SoftphoneAudioSettings.vue';
import { useCustomerCall } from 'dashboard/composables/useCustomerCall';

// The phone window: connect/disconnect the extension, the number field, one row with the
// call actions, and tabs for the keypad, the colleagues' extensions and the call history.
const CLOCK_TICK_MS = 1000;
const WINDOW_WIDTH_REM = 19;
// The call is logged by the browser right after it ends, so the list waits a moment
const HISTORY_RELOAD_DELAY_MS = 2000;
const TABS = { KEYPAD: 'keypad', EXTENSIONS: 'extensions', HISTORY: 'history' };
const TAB_ICONS = {
  keypad: 'i-lucide-grid-3x3',
  extensions: 'i-lucide-users',
  history: 'i-lucide-history',
};

const { t } = useI18n();
const router = useRouter();
const accountId = useMapGetter('getCurrentAccountId');
const {
  settings,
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
const { requestCall } = useCustomerCall();

const dialNumber = ref('');
const transferTarget = ref('');
const isTransferOpen = ref(false);
const isSettingsOpen = ref(false);
const now = ref(Date.now());
const activeTab = ref(TABS.KEYPAD);
const history = ref([]);
const isLoadingHistory = ref(false);
// Missed calls newer than the last look at the history get a badge on its tab
const historySeenAt = useStorage('kzchat-softphone-history-seen', 0);

const isIdle = computed(() => callState.value === CALL_STATES.IDLE);
const isIncoming = computed(() => callState.value === CALL_STATES.INCOMING);
const isCalling = computed(() => callState.value === CALL_STATES.CALLING);
const isInCall = computed(() => callState.value === CALL_STATES.IN_CALL);
const isRegistered = computed(
  () => connectionState.value === CONNECTION_STATES.REGISTERED
);
const isConnectedOrConnecting = computed(() =>
  [CONNECTION_STATES.REGISTERED, CONNECTION_STATES.CONNECTING].includes(
    connectionState.value
  )
);
const isConsulting = computed(() => consultState.value !== CONSULT_STATES.NONE);
const isConsultTalking = computed(
  () => consultState.value === CONSULT_STATES.TALKING
);

const unseenMissed = computed(
  () =>
    history.value.filter(
      item => item.status === 'missed' && item.started_at > historySeenAt.value
    ).length
);

const statusDotClass = computed(() => {
  if (isRegistered.value) return 'bg-n-teal-9';
  if (connectionState.value === CONNECTION_STATES.CONNECTING) {
    return 'bg-n-amber-9';
  }
  return 'bg-n-ruby-9';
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

const callStatus = computed(() => {
  if (isIncoming.value) {
    return {
      label: t('SOFTPHONE.CALL.INCOMING'),
      icon: 'i-lucide-phone-incoming animate-pulse',
      tone: 'text-n-teal-11',
    };
  }
  if (isCalling.value) {
    return {
      label: t('SOFTPHONE.CALL.CALLING'),
      icon: 'i-lucide-phone-outgoing animate-pulse',
      tone: 'text-n-amber-11',
    };
  }
  if (isInCall.value) {
    return {
      label: isOnHold.value
        ? t('SOFTPHONE.CALL.ON_HOLD')
        : t('SOFTPHONE.CALL.IN_CALL'),
      icon: 'i-lucide-phone-call',
      tone: 'text-n-teal-11',
    };
  }
  return {
    label: t('SOFTPHONE.CALL.READY'),
    icon: 'i-lucide-phone',
    tone: 'text-n-slate-11',
  };
});

const callDurationLabel = computed(() =>
  callStartedAt.value
    ? formatCallDuration((now.value - callStartedAt.value) / 1000)
    : ''
);

// During a call the field shows who is on the line; idle, it is the number to dial
const displayNumber = computed(() =>
  isIdle.value
    ? dialNumber.value
    : matchedContact.value?.name || remoteNumber.value
);

const tabLabels = computed(() => ({
  [TABS.KEYPAD]: t('SOFTPHONE.TABS.KEYPAD'),
  [TABS.EXTENSIONS]: t('SOFTPHONE.TABS.EXTENSIONS'),
  [TABS.HISTORY]: t('SOFTPHONE.TABS.HISTORY'),
}));

useIntervalFn(() => {
  now.value = Date.now();
}, CLOCK_TICK_MS);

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

const toggleConnection = () => {
  if (isConnectedOrConnecting.value) {
    stop();
    return;
  }
  start().catch(() => {});
};

const pressKey = key => {
  if (isInCall.value) {
    sendDigit(key);
    return;
  }
  dialNumber.value += key;
};

const backspace = () => {
  dialNumber.value = dialNumber.value.slice(0, -1);
};

// A customer number typed or redialed also offers the WhatsApp routes of the channels
const placeCall = () => {
  if (!dialNumber.value) return;
  requestCall(dialNumber.value, { dialAsTyped: true });
  dialNumber.value = '';
};

// The first button answers an incoming call or dials when idle
const primaryAction = () => {
  if (isIncoming.value) answer();
  else if (isIdle.value) placeCall();
};

const callNumber = number => {
  activeTab.value = TABS.KEYPAD;
  requestCall(number, { dialAsTyped: true });
};

const transferTo = target => {
  transfer(target);
  transferTarget.value = '';
  isTransferOpen.value = false;
};

const consultWith = target => {
  startConsult(target);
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

watch(callState, state => {
  if (state !== CALL_STATES.IDLE) {
    isSettingsOpen.value = false;
    return;
  }
  isTransferOpen.value = false;
  setTimeout(() => {
    loadHistory();
    if (activeTab.value === TABS.HISTORY) markHistorySeen();
  }, HISTORY_RELOAD_DELAY_MS);
});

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
        <button
          type="button"
          class="flex items-center gap-1 px-2.5 py-1 rounded-full text-label-small text-white"
          :class="isConnectedOrConnecting ? 'bg-n-ruby-9' : 'bg-n-teal-9'"
          :disabled="!isIdle"
          @click="toggleConnection"
        >
          <span class="i-lucide-power size-3.5" />
          {{
            isConnectedOrConnecting
              ? $t('SOFTPHONE.DISCONNECT')
              : $t('SOFTPHONE.CONNECT')
          }}
        </button>
      </template>
      <template #actions>
        <Button
          v-tooltip.top="$t('SOFTPHONE.AUDIO.TITLE')"
          icon="i-lucide-settings"
          :faded="isSettingsOpen"
          :ghost="!isSettingsOpen"
          slate
          xs
          @click="isSettingsOpen = !isSettingsOpen"
        />
      </template>

      <div class="p-3 flex flex-col gap-3">
        <div class="flex flex-col items-center gap-0.5">
          <span class="flex items-center gap-1.5 text-label text-n-slate-12">
            <span class="size-2 rounded-full" :class="statusDotClass" />
            {{
              settings?.extension
                ? $t('SOFTPHONE.EXTENSION', { number: settings.extension })
                : $t('SOFTPHONE.TITLE')
            }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ connectionLabel }}
          </span>
        </div>

        <SoftphoneAudioSettings
          v-if="isSettingsOpen"
          class="p-3 rounded-xl bg-n-alpha-2"
        />

        <div
          class="flex flex-col items-center gap-1 py-1"
          :class="callStatus.tone"
        >
          <span class="size-7" :class="callStatus.icon" />
          <span class="text-label">{{ callStatus.label }}</span>
          <span
            v-if="isInCall"
            class="text-label-small tabular-nums text-n-slate-12"
          >
            {{ callDurationLabel }}
          </span>
        </div>

        <div
          class="flex items-center gap-2 px-3 h-10 rounded-xl bg-n-alpha-2 outline outline-1 -outline-offset-1 outline-n-weak"
        >
          <input
            v-if="isIdle"
            v-model="dialNumber"
            type="tel"
            class="!mb-0 !p-0 !border-0 !bg-transparent flex-1 min-w-0 text-body-main text-n-slate-12"
            :placeholder="$t('SOFTPHONE.DIAL_PLACEHOLDER')"
            @keyup.enter="placeCall"
          />
          <button
            v-else
            type="button"
            class="flex flex-col flex-1 min-w-0 text-start"
            :class="{ 'hover:underline': matchedContact }"
            @click="openContact"
          >
            <span class="text-body-main text-n-slate-12 truncate">
              {{ displayNumber }}
            </span>
            <span
              v-if="matchedContact"
              class="text-label-small text-n-slate-11 truncate"
            >
              {{ matchedContact.phone_number || remoteNumber }}
            </span>
          </button>
          <button
            v-if="isIdle && dialNumber"
            type="button"
            class="i-lucide-delete size-5 text-n-slate-11 hover:text-n-slate-12"
            :aria-label="$t('SOFTPHONE.BACKSPACE')"
            @click="backspace"
          />
        </div>

        <div class="grid grid-cols-5 gap-1.5">
          <button
            v-tooltip.top="
              isIncoming
                ? $t('SOFTPHONE.CALL.ANSWER')
                : $t('SOFTPHONE.CALL.DIAL')
            "
            type="button"
            class="flex items-center justify-center h-9 rounded-xl text-white disabled:opacity-40"
            :class="isIncoming ? 'bg-n-blue-9' : 'bg-n-teal-9'"
            :disabled="!(isIncoming || (isIdle && dialNumber && isRegistered))"
            @click="primaryAction"
          >
            <span
              class="size-5"
              :class="isIncoming ? 'i-lucide-check' : 'i-lucide-phone'"
            />
          </button>
          <button
            v-tooltip.top="$t('SOFTPHONE.CALL.MUTE')"
            type="button"
            class="flex items-center justify-center h-9 rounded-xl disabled:opacity-40"
            :class="
              isMuted
                ? 'bg-n-amber-9 text-white'
                : 'bg-n-alpha-3 text-n-slate-12'
            "
            :disabled="!isInCall"
            @click="toggleMute"
          >
            <span
              class="size-5"
              :class="isMuted ? 'i-lucide-mic-off' : 'i-lucide-mic'"
            />
          </button>
          <button
            v-tooltip.top="$t('SOFTPHONE.CALL.HOLD')"
            type="button"
            class="flex items-center justify-center h-9 rounded-xl disabled:opacity-40"
            :class="
              isOnHold
                ? 'bg-n-amber-9 text-white'
                : 'bg-n-alpha-3 text-n-slate-12'
            "
            :disabled="!isInCall || isConsulting"
            @click="toggleHold"
          >
            <span
              class="size-5"
              :class="isOnHold ? 'i-lucide-play' : 'i-lucide-pause'"
            />
          </button>
          <button
            v-tooltip.top="$t('SOFTPHONE.CALL.TRANSFER')"
            type="button"
            class="flex items-center justify-center h-9 rounded-xl disabled:opacity-40"
            :class="
              isTransferOpen
                ? 'bg-n-brand text-white'
                : 'bg-n-alpha-3 text-n-slate-12'
            "
            :disabled="!isInCall || isConsulting"
            @click="isTransferOpen = !isTransferOpen"
          >
            <span class="i-lucide-arrow-right-left size-5" />
          </button>
          <button
            v-tooltip.top="
              isIncoming
                ? $t('SOFTPHONE.CALL.DECLINE')
                : $t('SOFTPHONE.CALL.HANG_UP')
            "
            type="button"
            class="flex items-center justify-center h-9 rounded-xl bg-n-ruby-9 text-white disabled:opacity-40"
            :disabled="isIdle"
            @click="hangUp"
          >
            <span class="i-lucide-x size-5" />
          </button>
        </div>

        <div
          v-if="isTransferOpen && !isConsulting"
          class="flex flex-col gap-2 p-2 rounded-xl bg-n-alpha-2"
        >
          <input
            v-model="transferTarget"
            type="tel"
            class="!mb-0 !py-1.5"
            :placeholder="$t('SOFTPHONE.CALL.TRANSFER_PLACEHOLDER')"
            @keyup.enter="consultWith(transferTarget)"
          />
          <div class="grid grid-cols-2 gap-2">
            <Button
              :label="$t('SOFTPHONE.CALL.CONSULT_FIRST')"
              :disabled="!transferTarget"
              sm
              class="justify-center"
              @click="consultWith(transferTarget)"
            />
            <Button
              :label="$t('SOFTPHONE.CALL.TRANSFER_DIRECT')"
              :disabled="!transferTarget"
              sm
              slate
              faded
              class="justify-center"
              @click="transferTo(transferTarget)"
            />
          </div>
          <span class="text-label-small text-n-slate-11">
            {{ $t('SOFTPHONE.CALL.TRANSFER_HINT') }}
          </span>
        </div>

        <div
          v-if="isConsulting"
          class="flex flex-col gap-2 p-2 rounded-xl bg-n-amber-9/10"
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

        <div class="grid grid-cols-3 border-b border-n-weak">
          <button
            v-for="tab in Object.values(TABS)"
            :key="tab"
            type="button"
            class="relative flex flex-col items-center gap-0.5 pb-1.5 text-label-small border-b-2 -mb-px"
            :class="
              activeTab === tab
                ? 'border-n-brand text-n-brand'
                : 'border-transparent text-n-slate-11 hover:text-n-slate-12'
            "
            @click="selectTab(tab)"
          >
            <span class="size-4" :class="TAB_ICONS[tab]" />
            {{ tabLabels[tab] }}
            <span
              v-if="tab === TABS.HISTORY && unseenMissed"
              class="absolute top-0 end-3 min-w-4 h-4 px-1 grid place-content-center rounded-full bg-n-ruby-9 text-white text-xxs leading-none"
            >
              {{ unseenMissed }}
            </span>
          </button>
        </div>

        <div v-if="activeTab === TABS.KEYPAD" class="grid grid-cols-3 gap-2">
          <button
            v-for="key in DTMF_KEYS"
            :key="key"
            type="button"
            class="h-10 rounded-xl bg-n-alpha-3 text-heading-3 text-n-slate-12 hover:bg-n-alpha-2 active:scale-95 transition-transform"
            @click="pressKey(key)"
          >
            {{ key }}
          </button>
        </div>
        <SoftphoneExtensions
          v-else-if="activeTab === TABS.EXTENSIONS"
          :is-in-call="isInCall"
          :can-call="isIdle && isRegistered"
          @call="callNumber"
          @consult="consultWith"
          @transfer="transferTo"
        />
        <SoftphoneHistory
          v-else
          :calls="history"
          :is-loading="isLoadingHistory"
          :can-call="isIdle && isRegistered"
          @call="callNumber"
        />
      </div>
    </FloatingWindow>
  </div>
</template>
