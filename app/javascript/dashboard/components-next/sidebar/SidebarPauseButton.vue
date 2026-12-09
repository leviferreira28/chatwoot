<script setup>
import { useAgentPause } from 'dashboard/composables/useAgentPause';

defineProps({
  isCollapsed: {
    type: Boolean,
    default: false,
  },
});

const { openStartDialog } = useAgentPause();
</script>

<template>
  <button
    v-tooltip.right="isCollapsed ? $t('AGENT_PAUSE.MENU_ITEM') : null"
    type="button"
    class="flex flex-shrink-0 items-center gap-1 h-6 rounded-md text-n-amber-11 bg-n-amber-9/10 hover:bg-n-amber-9/20"
    :class="isCollapsed ? 'justify-center size-7' : 'px-2'"
    :aria-label="$t('AGENT_PAUSE.MENU_ITEM')"
    @click="openStartDialog"
  >
    <span class="i-lucide-coffee size-3.5" />
    <span v-if="!isCollapsed" class="text-label-small">
      {{ $t('AGENT_PAUSE.SHORT_BUTTON') }}
    </span>
  </button>
</template>
