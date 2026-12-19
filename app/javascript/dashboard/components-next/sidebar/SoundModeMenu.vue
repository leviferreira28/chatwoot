<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { onClickOutside } from '@vueuse/core';
import { useSoundMode } from 'dashboard/composables/useSoundMode';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { useMapGetter } from 'dashboard/composables/store';
import { initializeAudioAlerts } from 'dashboard/helper/scriptHelpers';
import { SOUND_MODES } from 'dashboard/helper/soundMode';

// The one place for notification sounds, at the bottom of the sidebar: which notifications
// ring (like ZPRO's) and the volume; tone and conditions stay in Perfil, one click away
const props = defineProps({
  isCollapsed: { type: Boolean, default: false },
});

const { t } = useI18n();
const { mode, setMode } = useSoundMode();
const { uiSettings, updateUISettings } = useUISettings();
const currentUser = useMapGetter('getCurrentUser');

const volume = computed(() => uiSettings.value.notification_volume ?? 100);
const changeVolume = event => {
  updateUISettings({ notification_volume: Number(event.target.value) });
  initializeAudioAlerts(currentUser.value);
};

const menuRef = ref(null);
const isOpen = ref(false);
onClickOutside(menuRef, () => {
  isOpen.value = false;
});

const options = computed(() => [
  {
    value: SOUND_MODES.ALL,
    title: t('SOUND_MODE.OPTIONS.ALL.TITLE'),
    description: t('SOUND_MODE.OPTIONS.ALL.DESCRIPTION'),
  },
  {
    value: SOUND_MODES.QUIET_GROUPS,
    title: t('SOUND_MODE.OPTIONS.QUIET_GROUPS.TITLE'),
    description: t('SOUND_MODE.OPTIONS.QUIET_GROUPS.DESCRIPTION'),
  },
  {
    value: SOUND_MODES.NO_INTERNAL_CHAT,
    title: t('SOUND_MODE.OPTIONS.NO_INTERNAL_CHAT.TITLE'),
    description: t('SOUND_MODE.OPTIONS.NO_INTERNAL_CHAT.DESCRIPTION'),
  },
  {
    value: SOUND_MODES.NONE,
    title: t('SOUND_MODE.OPTIONS.NONE.TITLE'),
    description: t('SOUND_MODE.OPTIONS.NONE.DESCRIPTION'),
  },
]);
const isMuted = computed(() => mode.value !== SOUND_MODES.ALL);
const buttonLabel = computed(
  () =>
    `${t('SOUND_MODE.TITLE')}: ${options.value.find(option => option.value === mode.value)?.title}`
);

const choose = value => {
  setMode(value);
  isOpen.value = false;
};
</script>

<template>
  <div ref="menuRef" class="relative">
    <button
      v-tooltip.right="buttonLabel"
      type="button"
      class="relative grid place-content-center h-8 rounded-lg transition-colors"
      :class="[
        props.isCollapsed ? 'w-10' : 'w-full',
        isMuted
          ? 'text-n-amber-11 bg-n-amber-9/10 hover:bg-n-amber-9/20'
          : 'text-n-slate-11 hover:bg-n-alpha-2',
      ]"
      :aria-label="buttonLabel"
      :aria-expanded="isOpen"
      @click="isOpen = !isOpen"
    >
      <span
        class="size-4"
        :class="
          mode === SOUND_MODES.NONE
            ? 'i-ph-speaker-x-duotone'
            : 'i-ph-speaker-high-duotone'
        "
      />
      <span
        v-if="isMuted"
        class="absolute top-1 end-1 size-1.5 rounded-full bg-n-amber-9"
      />
    </button>
    <div
      v-if="isOpen"
      class="absolute z-50 bottom-10 w-80 rounded-xl shadow-lg bg-n-solid-2 outline outline-1 outline-n-weak"
      :class="
        props.isCollapsed
          ? 'start-0'
          : 'start-1/2 -translate-x-1/2 rtl:translate-x-1/2'
      "
    >
      <div class="px-4 pt-3 pb-2 border-b border-n-weak">
        <p class="mb-0.5 text-sm font-semibold text-n-slate-12">
          {{ $t('SOUND_MODE.TITLE') }}
        </p>
        <p class="mb-0 text-xs text-n-slate-11">
          {{ $t('SOUND_MODE.DESCRIPTION') }}
        </p>
      </div>
      <div class="flex flex-col p-1">
        <button
          v-for="option in options"
          :key="option.value"
          type="button"
          class="flex gap-3 px-3 py-2 rounded-lg text-start hover:bg-n-alpha-1"
          @click="choose(option.value)"
        >
          <span
            class="mt-1.5 size-2 flex-shrink-0 rounded-full"
            :class="mode === option.value ? 'bg-n-brand' : 'bg-transparent'"
          />
          <span class="flex flex-col">
            <span class="text-sm text-n-slate-12">{{ option.title }}</span>
            <span class="text-xs text-n-slate-11">{{
              option.description
            }}</span>
          </span>
        </button>
      </div>
      <label
        class="flex items-center gap-3 px-4 py-2 border-t border-n-weak text-xs text-n-slate-11"
      >
        {{ $t('SOUND_MODE.VOLUME') }}
        <input
          type="range"
          min="0"
          max="100"
          step="10"
          :value="volume"
          :disabled="mode === SOUND_MODES.NONE"
          class="flex-1 !mb-0 accent-n-brand"
          @change="changeVolume"
        />
        <span class="w-8 text-end">{{
          $t('SOUND_MODE.VOLUME_VALUE', { value: volume })
        }}</span>
      </label>
      <div
        class="flex flex-col gap-1 px-4 py-2 text-xs border-t border-n-weak text-n-slate-10"
      >
        <span>{{ $t('SOUND_MODE.CALLS_NOTE') }}</span>
        <router-link
          :to="{ name: 'profile_settings_index' }"
          class="text-n-blue-11 hover:underline"
          @click="isOpen = false"
        >
          {{ $t('SOUND_MODE.MORE') }}
        </router-link>
      </div>
    </div>
  </div>
</template>
