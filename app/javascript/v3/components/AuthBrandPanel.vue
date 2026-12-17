<script setup>
import { computed } from 'vue';
import { useStore } from 'vuex';
import AssistantMascot from 'dashboard/components-next/assistant/AssistantMascot.vue';
import kzchatLogo from 'dashboard/assets/images/kzchat-logo.png';
import { loginAppearance } from 'dashboard/helper/loginAppearance';

// Left side of the sign-in page on wide screens: the official KzChat logo, the KzNet message
// and K-Zé, who blinks and follows the mouse with his eyes. Phones show only the form.
const store = useStore();
const globalConfig = computed(() => store.getters['globalConfig/get']);
// Texts, mascot and side picture or video set in Super Admin › Tela de login
const login = loginAppearance();
</script>

<template>
  <aside
    class="relative hidden lg:flex flex-col overflow-hidden px-14 py-12 text-white bg-[radial-gradient(120%_90%_at_20%_10%,#16336e_0%,#0a1a3d_55%,#060f26_100%)]"
  >
    <template v-if="login.side_media_url">
      <video
        v-if="login.side_media_video"
        :src="login.side_media_url"
        class="absolute inset-0 size-full object-cover"
        autoplay
        muted
        loop
        playsinline
      />
      <img
        v-else
        :src="login.side_media_url"
        alt=""
        class="absolute inset-0 size-full object-cover"
      />
      <div
        class="absolute inset-0 bg-gradient-to-t from-[#060f26]/90 via-[#060f26]/30 to-transparent"
      />
    </template>
    <img
      :src="kzchatLogo"
      :alt="globalConfig.installationName"
      class="relative self-start w-auto h-10"
    />
    <AssistantMascot
      v-if="login.show_mascot !== false"
      size="absolute end-8 top-24 w-[16rem] h-[24rem]"
      frame="full"
      still
      :glow-color="login.mascot_color || ''"
      :image-url="login.mascot_image_url || ''"
    />
    <div class="relative mt-auto flex flex-col gap-3 max-w-[22rem]">
      <h1 class="m-0 text-[2.25rem] leading-tight font-semibold">
        {{ login.title_start || $t('LOGIN_BRAND.TITLE_START') }}
        <span class="text-[#36e05a]">
          {{ login.title_brand || $t('LOGIN_BRAND.TITLE_BRAND') }}
        </span>
        {{ login.title_end || $t('LOGIN_BRAND.TITLE_END') }}
      </h1>
      <p class="m-0 text-base text-[#b9c6e4]">
        {{ login.subtitle || $t('LOGIN_BRAND.SUBTITLE') }}
      </p>
    </div>
  </aside>
</template>
