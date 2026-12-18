<script setup>
import { computed } from 'vue';
import { useStore } from 'vuex';
import kzchatLogo from 'dashboard/assets/images/kzchat-logo.png';
import kzMascotLogin from 'dashboard/assets/images/kz-mascot-login.webp';
import { loginAppearance } from 'dashboard/helper/loginAppearance';

// Left side of the sign-in page on wide screens: the KzChat logo, K-Zé in the middle with a
// glow and a greeting, and the KzNet message under him. Phones show only the form.
const DEFAULT_GLOW = '#36e05a';

const store = useStore();
const globalConfig = computed(() => store.getters['globalConfig/get']);
// Texts, mascot, glow color and side picture or video set in Super Admin › Tela de login
const login = loginAppearance();
const mascotImage = login.mascot_image_url || kzMascotLogin;
const glowColor = login.mascot_color || DEFAULT_GLOW;
const showMascot = login.show_mascot !== false;
</script>

<template>
  <aside
    class="relative hidden lg:flex flex-col overflow-hidden px-14 py-12 text-white bg-[radial-gradient(120%_90%_at_80%_5%,#163a8a_0%,#0b1f4d_45%,#060f26_100%)]"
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
        class="absolute inset-0 bg-gradient-to-t from-[#060f26]/90 via-[#060f26]/40 to-[#060f26]/20"
      />
    </template>
    <div
      v-else
      class="absolute inset-0 bg-[linear-gradient(#ffffff08_1px,transparent_1px),linear-gradient(90deg,#ffffff08_1px,transparent_1px)] bg-[size:2.75rem_2.75rem] [mask-image:radial-gradient(70%_60%_at_50%_45%,#000,transparent)]"
    />

    <img
      :src="kzchatLogo"
      :alt="globalConfig.installationName"
      class="relative self-start w-auto h-10"
    />

    <div
      class="relative flex flex-1 flex-col items-center justify-center gap-8"
    >
      <div v-if="showMascot" class="relative">
        <svg
          class="absolute start-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 size-[34rem] max-w-none"
          viewBox="0 0 100 100"
          aria-hidden="true"
        >
          <defs>
            <radialGradient id="kz-login-glow">
              <stop offset="0%" :stop-color="glowColor" stop-opacity="0.35" />
              <stop offset="70%" :stop-color="glowColor" stop-opacity="0" />
            </radialGradient>
          </defs>
          <circle cx="50" cy="50" r="50" fill="url(#kz-login-glow)" />
        </svg>
        <img
          :src="mascotImage"
          alt=""
          class="relative w-auto h-[min(52vh,29rem)] object-contain drop-shadow-[0_1.5rem_2.5rem_rgba(0,0,0,0.5)]"
        />
        <span
          class="absolute top-10 -end-20 rounded-2xl rounded-es-sm bg-white px-4 py-2.5 text-sm font-semibold text-[#0b1f4d] shadow-[0_0.6rem_1.8rem_rgba(0,0,0,0.4)] whitespace-nowrap"
        >
          {{ $t('LOGIN_BRAND.BUBBLE') }}
        </span>
      </div>

      <div class="flex max-w-[32rem] flex-col items-center gap-3 text-center">
        <h1 class="m-0 text-[2.5rem] leading-tight font-bold">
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
    </div>
  </aside>
</template>
