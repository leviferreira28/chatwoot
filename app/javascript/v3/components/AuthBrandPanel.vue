<script setup>
import { computed } from 'vue';
import { useStore } from 'vuex';
import AssistantMascot from 'dashboard/components-next/assistant/AssistantMascot.vue';

// Left side of the sign-in page on wide screens: the installation's official logo (the
// version for dark backgrounds, set in Super Admin), the KzNet message and K-Zé, who blinks
// and follows the mouse with his eyes. Phones show only the form.
const store = useStore();
const globalConfig = computed(() => store.getters['globalConfig/get']);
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
    </div>
  </aside>
</template>
