<script setup>
import { computed } from 'vue';
import { useAgentPause } from 'dashboard/composables/useAgentPause';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import { CALL_STATES, CONNECTION_STATES } from 'dashboard/helper/softphone';

// Agent shortcuts at the top of the sidebar: pause, phone and internal chat
defineProps({
  isCollapsed: {
    type: Boolean,
    default: false,
  },
});

const { openStartDialog } = useAgentPause();
const { connectionState, callState, isPanelOpen, isConfigured } =
  useSoftphone();
const { totalUnread, isWindowOpen, openRoom } = useInternalChat();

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
};
</script>

<template>
  <div
    class="flex gap-1"
    :class="isCollapsed ? 'flex-col items-center' : 'px-2'"
  >
    <button
      v-tooltip.right="isCollapsed ? $t('AGENT_PAUSE.MENU_ITEM') : null"
      type="button"
      class="flex items-center justify-center gap-1 h-7 min-w-0 rounded-md text-n-amber-11 bg-n-amber-9/10 hover:bg-n-amber-9/20"
      :class="isCollapsed ? 'w-7' : 'flex-1 px-1.5'"
      :aria-label="$t('AGENT_PAUSE.MENU_ITEM')"
      @click="openStartDialog"
    >
      <span class="i-lucide-coffee size-3.5 flex-shrink-0" />
      <span v-if="!isCollapsed" class="text-label-small truncate">
        {{ $t('AGENT_PAUSE.SHORT_BUTTON') }}
      </span>
    </button>

    <button
      v-if="isConfigured"
      v-tooltip.right="isCollapsed ? $t('SOFTPHONE.TITLE') : null"
      type="button"
      class="relative flex items-center justify-center gap-1 h-7 min-w-0 rounded-md"
      :class="[
        isCollapsed ? 'w-7' : 'flex-1 px-1.5',
        isOnCall
          ? 'text-white bg-n-teal-9 hover:bg-n-teal-10'
          : 'text-n-slate-12 bg-n-alpha-2 hover:bg-n-alpha-3',
      ]"
      :aria-label="$t('SOFTPHONE.TITLE')"
      @click="togglePhone"
    >
      <span class="i-lucide-phone size-3.5 flex-shrink-0" />
      <span v-if="!isCollapsed" class="text-label-small truncate">
        {{ $t('SOFTPHONE.TITLE') }}
      </span>
      <span
        v-if="!isOnCall"
        class="absolute top-1 end-1 size-1.5 rounded-full"
        :class="phoneDotClass"
      />
    </button>

    <button
      v-tooltip.right="isCollapsed ? $t('INTERNAL_CHAT.TITLE') : null"
      type="button"
      class="relative flex items-center justify-center gap-1 h-7 min-w-0 rounded-md"
      :class="[
        isCollapsed ? 'w-7' : 'flex-1 px-1.5',
        isWindowOpen
          ? 'text-n-brand bg-n-brand/10'
          : 'text-n-slate-12 bg-n-alpha-2 hover:bg-n-alpha-3',
      ]"
      :aria-label="$t('INTERNAL_CHAT.TITLE')"
      @click="toggleChat"
    >
      <span class="i-lucide-messages-square size-3.5 flex-shrink-0" />
      <span v-if="!isCollapsed" class="text-label-small truncate">
        {{ $t('INTERNAL_CHAT.SHORT_BUTTON') }}
      </span>
      <span
        v-if="totalUnread"
        class="absolute -top-1.5 -end-1.5 min-w-4 h-4 px-1 grid place-content-center rounded-full bg-n-ruby-9 text-white text-[0.625rem] leading-none"
      >
        {{ totalUnread }}
      </span>
    </button>
  </div>
</template>
