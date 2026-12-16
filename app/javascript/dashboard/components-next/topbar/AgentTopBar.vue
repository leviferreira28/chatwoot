<script setup>
import { computed, onUnmounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { onClickOutside } from '@vueuse/core';
import { useAgentPause } from 'dashboard/composables/useAgentPause';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import { CALL_STATES, CONNECTION_STATES } from 'dashboard/helper/softphone';
import { useSoundMode } from 'dashboard/composables/useSoundMode';
import SoundModeMenu from './SoundModeMenu.vue';
import NotificationBell from './NotificationBell.vue';
import AssistantChat from 'dashboard/components-next/assistant/AssistantChat.vue';
import {
  isAssistantEnabled,
  loadAssistantStatus,
} from 'dashboard/composables/useAssistant';
import AssistantAvatar from 'dashboard/components-next/assistant/AssistantAvatar.vue';
import { setInternalChatUnread } from 'dashboard/helper/AudioAlerts/faviconHelper';
import {
  askInternalChatNoticePermission,
  showInternalChatNotice,
} from 'dashboard/helper/internalChatBrowserNotice';
import InternalChatToasts from 'dashboard/components-next/internalChat/InternalChatToasts.vue';
import { useGuidedTour } from 'dashboard/composables/useGuidedTour';
import QuickConversationDialog from 'dashboard/components/widgets/conversation/tools/QuickConversationDialog.vue';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { useAppointments } from 'dashboard/composables/useAppointments';

// Bar above every dashboard page with the agent's shortcuts: a new conversation by number
// on the left; pause, phone and chat on the right
const emit = defineEmits(['toggleSidebar']);
const { openStartDialog } = useAgentPause();
const { startTour } = useGuidedTour();
const quickConversationDialog = ref(null);
// "Agendamentos": today's and late ones, and "Iniciar conversa" from a warning
const { todayCount: appointmentsToday } = useAppointments();
const openQuickStart = prefill => quickConversationDialog.value?.open(prefill);
emitter.on(BUS_EVENTS.QUICK_START_CONVERSATION, openQuickStart);
onUnmounted(() =>
  emitter.off(BUS_EVENTS.QUICK_START_CONVERSATION, openQuickStart)
);
const { connectionState, callState, isPanelOpen, isConfigured } =
  useSoftphone();
const { totalUnread, isWindowOpen, openRoom, lastIncoming } = useInternalChat();

// The Chat badge pulses for a moment when a message arrives with the panel closed
const NEW_MESSAGE_PULSE_MS = 5000;
const { t } = useI18n();

// The assistant outside a conversation: system questions and customer lookups
loadAssistantStatus();
const isAssistantOpen = ref(false);
const isAssistantExpanded = ref(false);
const assistantPanelRef = ref(null);
const assistantButtonRef = ref(null);
// A click anywhere else closes it (the chat stays for when it opens again)
onClickOutside(
  assistantPanelRef,
  () => {
    isAssistantOpen.value = false;
  },
  { ignore: [assistantButtonRef] }
);
const isChatPulsing = ref(false);
let pulseTimer = null;

const { playInternalChatSound } = useSoundMode();

// Balloons of the latest messages, under the Chat button, for a few seconds each
const TOAST_MS = 7000;
const MAX_TOASTS = 3;
const toasts = ref([]);
const dismissToast = id => {
  toasts.value = toasts.value.filter(item => item.id !== id);
};
const showToast = message => {
  toasts.value = [
    message,
    ...toasts.value.filter(item => item.id !== message.id),
  ].slice(0, MAX_TOASTS);
  setTimeout(() => dismissToast(message.id), TOAST_MS);
};
const openToast = message => {
  dismissToast(message.id);
  isWindowOpen.value = true;
  isChatPulsing.value = false;
  openRoom(message.room_id);
};

// Title of the system notification: who sent it, the group and "@ você" on a mention
const noticeTitle = message => {
  const name = message.sender?.name || '';
  const from =
    message.roomType && message.roomType !== 'direct'
      ? t('INTERNAL_CHAT.TOAST.IN_GROUP', { name, group: message.roomName })
      : name;
  return message.mentionsMe
    ? `${from} · ${t('INTERNAL_CHAT.TOAST.MENTION')}`
    : from;
};

watch(lastIncoming, message => {
  if (!message) return;
  playInternalChatSound(message.roomType, message.mentionsMe);
  showToast(message);
  showInternalChatNotice({
    title: noticeTitle(message),
    message,
    onOpen: () => openToast(message),
  });
  if (isWindowOpen.value) return;
  isChatPulsing.value = true;
  clearTimeout(pulseTimer);
  pulseTimer = setTimeout(() => {
    isChatPulsing.value = false;
  }, NEW_MESSAGE_PULSE_MS);
});

const isOnCall = computed(() => callState.value !== CALL_STATES.IDLE);

const phoneDotClass = computed(() => {
  if (connectionState.value === CONNECTION_STATES.REGISTERED) {
    return 'bg-n-teal-9';
  }
  if (connectionState.value === CONNECTION_STATES.CONNECTING) {
    return 'bg-n-amber-9';
  }
  return 'bg-n-ruby-9';
});

const togglePhone = () => {
  isPanelOpen.value = !isPanelOpen.value;
};

// Unread internal chat messages also show on the browser tab ("💬2")
watch(totalUnread, count => setInternalChatUnread(count || 0), {
  immediate: true,
});

const toggleChat = () => {
  askInternalChatNoticePermission();
  if (isWindowOpen.value) openRoom(null);
  isWindowOpen.value = !isWindowOpen.value;
  isChatPulsing.value = false;
};
</script>

<template>
  <header
    class="flex flex-shrink-0 items-center justify-end gap-1 h-11 px-3 border-b border-n-weak bg-n-surface-1"
  >
    <!-- On small screens the menu opens from here, as in ZPRO, instead of a floating button -->
    <button
      type="button"
      class="grid place-content-center h-8 w-9 rounded-xl text-n-slate-12 hover:bg-n-alpha-2 md:hidden"
      :aria-label="$t('AGENT_TOP_BAR.OPEN_MENU')"
      @click="emit('toggleSidebar')"
    >
      <span class="i-lucide-menu size-5" />
    </button>
    <button
      v-tooltip.bottom="$t('CONVERSATION_TOOLS.QUICK_START.TITLE')"
      type="button"
      class="flex items-center gap-1.5 h-8 px-2.5 me-auto rounded-lg text-n-brand bg-n-brand/10 hover:bg-n-brand/20"
      :aria-label="$t('CONVERSATION_TOOLS.QUICK_START.TITLE')"
      data-tour="new-by-number"
      @click="quickConversationDialog.open()"
    >
      <span class="i-lucide-message-circle-plus size-4" />
      <span class="text-label-small max-sm:hidden">
        {{ $t('CONVERSATION_TOOLS.QUICK_START.SHORT_BUTTON') }}
      </span>
    </button>
    <QuickConversationDialog ref="quickConversationDialog" />

    <router-link
      v-tooltip.bottom="$t('APPOINTMENTS.TOP_BAR')"
      :to="{ name: 'appointments_index' }"
      class="relative grid place-content-center size-8 rounded-lg text-n-slate-11 hover:bg-n-alpha-2"
      :aria-label="$t('APPOINTMENTS.TOP_BAR')"
    >
      <span class="i-lucide-calendar-clock size-4" />
      <span
        v-if="appointmentsToday"
        class="absolute -top-0.5 -end-0.5 min-w-4 h-4 px-1 rounded-full bg-n-amber-9 text-white text-[0.625rem] leading-4 text-center"
      >
        {{ appointmentsToday }}
      </span>
    </router-link>

    <button
      v-tooltip.bottom="$t('AGENT_PAUSE.MENU_ITEM')"
      type="button"
      class="flex items-center gap-1.5 h-8 px-2.5 rounded-lg text-n-amber-11 bg-n-amber-9/10 hover:bg-n-amber-9/20"
      :aria-label="$t('AGENT_PAUSE.MENU_ITEM')"
      data-tour="pause"
      @click="openStartDialog"
    >
      <span class="i-lucide-coffee size-4" />
      <span class="text-label-small max-sm:hidden">
        {{ $t('AGENT_PAUSE.SHORT_BUTTON') }}
      </span>
    </button>

    <button
      v-tooltip.bottom="$t('TOUR.REPLAY')"
      type="button"
      class="grid place-content-center h-8 w-9 rounded-xl text-n-slate-11 hover:bg-n-alpha-2 hover:text-n-slate-12"
      :aria-label="$t('TOUR.REPLAY')"
      @click="startTour()"
    >
      <span class="i-lucide-circle-help size-[1.125rem]" />
    </button>

    <button
      v-if="isAssistantEnabled"
      ref="assistantButtonRef"
      v-tooltip.bottom="$t('ASSISTANT.TITLE')"
      type="button"
      class="grid place-content-center size-8 rounded-lg hover:bg-n-alpha-2"
      :class="
        isAssistantOpen ? 'bg-n-iris-3 text-n-iris-11' : 'text-n-slate-11'
      "
      :aria-label="$t('ASSISTANT.TITLE')"
      @click="isAssistantOpen = !isAssistantOpen"
    >
      <AssistantAvatar size="size-6" />
    </button>

    <NotificationBell />

    <SoundModeMenu />

    <button
      v-if="isConfigured"
      v-tooltip.bottom="$t('SOFTPHONE.TITLE')"
      type="button"
      class="relative grid place-content-center h-8 w-9 rounded-xl transition-colors"
      :class="
        isOnCall
          ? 'text-white bg-n-teal-9 hover:bg-n-teal-10 shadow-sm'
          : isPanelOpen
            ? 'text-n-teal-11 bg-n-teal-9/20'
            : 'text-n-teal-11 bg-n-teal-9/10 hover:bg-n-teal-9/20'
      "
      :aria-label="$t('SOFTPHONE.TITLE')"
      data-tour="phone"
      @click="togglePhone"
    >
      <span
        class="size-[1.125rem]"
        :class="isOnCall ? 'i-ph-phone-call-duotone' : 'i-ph-phone-duotone'"
      />
      <span
        v-if="!isOnCall"
        class="absolute top-1 end-1 size-2 rounded-full outline outline-2 outline-n-surface-1"
        :class="phoneDotClass"
      />
    </button>

    <button
      v-tooltip.bottom="$t('INTERNAL_CHAT.TITLE')"
      type="button"
      class="relative grid place-content-center h-8 w-9 rounded-xl transition-colors"
      :class="
        isWindowOpen
          ? 'text-n-blue-11 bg-n-blue-9/20'
          : 'text-n-blue-11 bg-n-blue-9/10 hover:bg-n-blue-9/20'
      "
      :aria-label="$t('INTERNAL_CHAT.TITLE')"
      data-internal-chat-toggle
      @click="toggleChat"
    >
      <span class="i-ph-chats-circle-duotone size-[1.125rem]" />
      <span
        v-if="isChatPulsing"
        class="absolute -top-1 -end-1 size-4 rounded-full bg-n-ruby-9 animate-ping"
      />
      <span
        v-if="totalUnread"
        class="absolute -top-1 -end-1 min-w-4 h-4 px-1 grid place-content-center rounded-full bg-n-ruby-9 text-white text-xxs leading-none outline outline-2 outline-n-surface-1"
      >
        {{ totalUnread }}
      </span>
    </button>
    <div
      v-if="isAssistantOpen"
      ref="assistantPanelRef"
      class="fixed top-12 end-3 z-50 flex rounded-xl bg-n-solid-2 outline outline-1 -outline-offset-1 outline-n-weak shadow-xl overflow-hidden"
      :class="isAssistantExpanded ? 'w-[40rem] h-[85vh]' : 'w-[24rem] h-[70vh]'"
      @keydown.esc="isAssistantOpen = false"
    >
      <AssistantChat
        :is-expanded="isAssistantExpanded"
        @toggle-expand="isAssistantExpanded = !isAssistantExpanded"
        @close="isAssistantOpen = false"
      />
    </div>
    <InternalChatToasts
      :messages="toasts"
      @open="openToast"
      @dismiss="dismissToast"
    />
  </header>
</template>
