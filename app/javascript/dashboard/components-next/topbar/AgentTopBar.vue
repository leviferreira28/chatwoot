<script setup>
import { computed, ref, watch } from 'vue';
import { useAgentPause } from 'dashboard/composables/useAgentPause';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import { CALL_STATES, CONNECTION_STATES } from 'dashboard/helper/softphone';
import { useSoundMode } from 'dashboard/composables/useSoundMode';
import SoundModeMenu from './SoundModeMenu.vue';

// Bar above every dashboard page with the agent's shortcuts: pause, phone and chat
const { openStartDialog } = useAgentPause();
const { connectionState, callState, isPanelOpen, isConfigured } =
  useSoftphone();
const { totalUnread, isWindowOpen, openRoom, lastIncoming } = useInternalChat();

// The Chat badge pulses for a moment when a message arrives with the panel closed
const NEW_MESSAGE_PULSE_MS = 5000;
const isChatPulsing = ref(false);
let pulseTimer = null;

const { playInternalChatSound } = useSoundMode();

watch(lastIncoming, message => {
  if (!message) return;
  playInternalChatSound(message.roomType);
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

const toggleChat = () => {
  if (isWindowOpen.value) openRoom(null);
  isWindowOpen.value = !isWindowOpen.value;
  isChatPulsing.value = false;
};
</script>

<template>
  <header
    class="flex flex-shrink-0 items-center justify-end gap-1 h-11 px-3 border-b border-n-weak bg-n-surface-1"
  >
    <button
      v-tooltip.bottom="$t('AGENT_PAUSE.MENU_ITEM')"
      type="button"
      class="flex items-center gap-1.5 h-8 px-2.5 rounded-lg text-n-amber-11 bg-n-amber-9/10 hover:bg-n-amber-9/20"
      :aria-label="$t('AGENT_PAUSE.MENU_ITEM')"
      @click="openStartDialog"
    >
      <span class="i-lucide-coffee size-4" />
      <span class="text-label-small">{{ $t('AGENT_PAUSE.SHORT_BUTTON') }}</span>
    </button>

    <SoundModeMenu />

    <button
      v-if="isConfigured"
      v-tooltip.bottom="$t('SOFTPHONE.TITLE')"
      type="button"
      class="relative grid place-content-center size-8 rounded-lg"
      :class="
        isOnCall
          ? 'text-white bg-n-teal-9 hover:bg-n-teal-10'
          : 'text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2'
      "
      :aria-label="$t('SOFTPHONE.TITLE')"
      @click="togglePhone"
    >
      <span class="i-lucide-phone size-4" />
      <span
        v-if="!isOnCall"
        class="absolute top-1.5 end-1.5 size-2 rounded-full outline outline-2 outline-n-surface-1"
        :class="phoneDotClass"
      />
    </button>

    <button
      v-tooltip.bottom="$t('INTERNAL_CHAT.TITLE')"
      type="button"
      class="relative grid place-content-center size-8 rounded-lg"
      :class="
        isWindowOpen
          ? 'text-n-brand bg-n-brand/10'
          : 'text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2'
      "
      :aria-label="$t('INTERNAL_CHAT.TITLE')"
      data-internal-chat-toggle
      @click="toggleChat"
    >
      <span class="i-lucide-message-circle size-4" />
      <span
        v-if="isChatPulsing"
        class="absolute top-0.5 end-0.5 size-4 rounded-full bg-n-ruby-9 animate-ping"
      />
      <span
        v-if="totalUnread"
        class="absolute top-0.5 end-0.5 min-w-4 h-4 px-1 grid place-content-center rounded-full bg-n-ruby-9 text-white text-xxs leading-none"
      >
        {{ totalUnread }}
      </span>
    </button>
  </header>
</template>
