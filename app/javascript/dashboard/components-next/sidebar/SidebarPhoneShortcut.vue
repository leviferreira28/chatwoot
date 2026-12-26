<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { CALL_STATES, CONNECTION_STATES } from 'dashboard/helper/softphone';
import Icon from 'next/icon/Icon.vue';

// "Telefone" in the side menu, like ChatMix: opens the softphone, with the extension
// status as a dot (green connected, amber connecting, red offline). The sidebar shows it
// only to agents with an extension.
defineProps({
  collapsed: { type: Boolean, default: false },
});

const { t } = useI18n();
const { connectionState, callState, isPanelOpen } = useSoftphone();

const isOnCall = computed(() => callState.value !== CALL_STATES.IDLE);
const icon = computed(() =>
  isOnCall.value ? 'i-ph-phone-call-duotone' : 'i-ph-headset-duotone'
);
const label = computed(() => t('SOFTPHONE.SIDEBAR'));
const dotClass = computed(() => {
  if (connectionState.value === CONNECTION_STATES.REGISTERED) {
    return 'bg-n-teal-9';
  }
  if (connectionState.value === CONNECTION_STATES.CONNECTING) {
    return 'bg-n-amber-9';
  }
  return 'bg-n-ruby-9';
});

const toggle = () => {
  isPanelOpen.value = !isPanelOpen.value;
};
</script>

<template>
  <li class="grid text-sm select-none min-w-0">
    <button
      v-if="collapsed"
      type="button"
      class="flex flex-col items-center justify-center gap-1 w-[4.5rem] py-2 rounded-xl"
      :class="
        isPanelOpen || isOnCall
          ? 'text-white bg-n-brand shadow-sm'
          : 'text-n-slate-11 hover:bg-n-alpha-2 hover:text-n-slate-12'
      "
      :title="label"
      @click="toggle"
    >
      <span class="relative">
        <Icon :icon="icon" class="size-5" />
        <span
          class="absolute -top-0.5 -end-1 size-2 rounded-full outline outline-2 outline-n-sidebar"
          :class="dotClass"
        />
      </span>
      <span
        class="w-full px-0.5 text-xxs leading-tight text-center break-words"
      >
        {{ label }}
      </span>
    </button>
    <button
      v-else
      type="button"
      class="flex items-center gap-2 px-1.5 py-1 rounded-lg h-8 min-w-0 text-start"
      :class="
        isPanelOpen || isOnCall
          ? 'text-n-slate-12 bg-n-alpha-2 font-medium'
          : 'text-n-slate-11 hover:bg-n-alpha-2'
      "
      :title="label"
      @click="toggle"
    >
      <span class="relative flex items-center">
        <Icon :icon="icon" class="size-4" />
        <span
          class="absolute -top-0.5 -end-1 size-2 rounded-full outline outline-2 outline-n-sidebar"
          :class="dotClass"
        />
      </span>
      <span class="truncate text-body-main">{{ label }}</span>
    </button>
  </li>
</template>
