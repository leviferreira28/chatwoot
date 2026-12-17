<script setup>
import { computed } from 'vue';
import { useStore } from 'vuex';
import AssistantMascot from 'dashboard/components-next/assistant/AssistantMascot.vue';

// Left side of the sign-in page on wide screens: the installation's official logo (the
// version for dark backgrounds, set in Super Admin), the KzNet message and K-Zé, who blinks
// and follows the mouse with his eyes. Phones show only the form.
const store = useStore();
const globalConfig = computed(() => store.getters['globalConfig/get']);

const CHANNELS = [
  { key: 'WHATSAPP', icon: 'i-lucide-message-circle' },
  { key: 'PHONE', icon: 'i-lucide-phone' },
  { key: 'HUBSOFT', icon: 'i-lucide-receipt' },
  { key: 'ASSISTANT', icon: 'i-lucide-sparkles' },
];
</script>

<template>
  <aside
    class="relative hidden lg:flex flex-col overflow-hidden px-14 py-12 text-white bg-[radial-gradient(120%_90%_at_20%_10%,#16336e_0%,#0a1a3d_55%,#060f26_100%)]"
  >
    <img
      v-if="globalConfig.logoDark || globalConfig.logo"
      :src="globalConfig.logoDark || globalConfig.logo"
      :alt="globalConfig.installationName"
      class="self-start w-auto h-9"
    />
    <AssistantMascot
      size="absolute end-8 top-24 w-[16rem] h-[24rem]"
      frame="full"
    />
    <div class="mt-auto flex flex-col gap-3 max-w-[22rem]">
      <h1 class="m-0 text-[2.25rem] leading-tight font-semibold">
        {{ $t('LOGIN_BRAND.TITLE_START') }}
        <span class="text-[#36e05a]">{{ $t('LOGIN_BRAND.TITLE_BRAND') }}</span>
        {{ $t('LOGIN_BRAND.TITLE_END') }}
      </h1>
      <p class="m-0 text-base text-[#b9c6e4]">
        {{ $t('LOGIN_BRAND.SUBTITLE') }}
      </p>
      <div class="flex flex-wrap gap-2 mt-4">
        <span
          v-for="channel in CHANNELS"
          :key="channel.key"
          class="flex items-center gap-1.5 px-3 py-1.5 rounded-full border border-[#2a4686] bg-[#0f2554] text-[0.8125rem] text-[#cfe0ff]"
        >
          <span class="size-3.5" :class="channel.icon" />
          {{ $t(`LOGIN_BRAND.CHANNELS.${channel.key}`) }}
        </span>
      </div>
    </div>
  </aside>
</template>
