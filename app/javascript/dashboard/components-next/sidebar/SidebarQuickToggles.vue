<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { LocalStorage } from 'shared/helpers/localStorage';
import { LOCAL_STORAGE_KEYS } from 'dashboard/constants/localStorage';
import { setColorTheme } from 'dashboard/helper/themeHelper';
import { initializeAudioAlerts } from 'dashboard/helper/scriptHelpers';
import Icon from 'dashboard/components-next/icon/Icon.vue';

defineProps({
  isCollapsed: { type: Boolean, default: false },
});

const AUDIO_OFF = 'none';
const AUDIO_DEFAULT = 'mine';

const { t } = useI18n();
const { uiSettings, updateUISettings } = useUISettings();
const currentUser = useMapGetter('getCurrentUser');

const isDark = ref(document.body.classList.contains('dark'));

const toggleTheme = () => {
  const theme = isDark.value ? 'light' : 'dark';
  LocalStorage.set(LOCAL_STORAGE_KEYS.COLOR_SCHEME, theme);
  setColorTheme(window.matchMedia('(prefers-color-scheme: dark)').matches);
  isDark.value = theme === 'dark';
};

const audioAlerts = computed(
  () => uiSettings.value.enable_audio_alerts || AUDIO_OFF
);
const isSoundOn = computed(() => audioAlerts.value !== AUDIO_OFF);

// Turning the sound back on restores the agent's last choice (mine or all)
const toggleSound = () => {
  const next = isSoundOn.value
    ? {
        enable_audio_alerts: AUDIO_OFF,
        last_audio_alerts: audioAlerts.value,
      }
    : {
        enable_audio_alerts:
          uiSettings.value.last_audio_alerts || AUDIO_DEFAULT,
      };
  updateUISettings(next);
  initializeAudioAlerts(currentUser.value);
};

const buttons = computed(() => [
  {
    key: 'theme',
    icon: isDark.value ? 'i-lucide-sun' : 'i-lucide-moon',
    label: isDark.value
      ? t('SIDEBAR.QUICK_TOGGLES.LIGHT_MODE')
      : t('SIDEBAR.QUICK_TOGGLES.DARK_MODE'),
    active: false,
    action: toggleTheme,
  },
  {
    key: 'sound',
    icon: isSoundOn.value ? 'i-lucide-volume-2' : 'i-lucide-volume-x',
    label: isSoundOn.value
      ? t('SIDEBAR.QUICK_TOGGLES.SOUND_OFF')
      : t('SIDEBAR.QUICK_TOGGLES.SOUND_ON'),
    active: !isSoundOn.value,
    action: toggleSound,
  },
]);
</script>

<template>
  <div
    class="flex w-full gap-1 px-1"
    :class="isCollapsed ? 'flex-col items-center' : 'items-center'"
  >
    <button
      v-for="button in buttons"
      :key="button.key"
      v-tooltip.right="button.label"
      type="button"
      class="flex items-center justify-center h-8 rounded-lg transition-colors"
      :class="[
        isCollapsed ? 'w-10' : 'flex-1',
        button.active
          ? 'bg-n-ruby-3 text-n-ruby-11'
          : 'text-n-slate-11 hover:bg-n-alpha-2',
      ]"
      :aria-label="button.label"
      @click="button.action"
    >
      <Icon :icon="button.icon" class="size-4" />
    </button>
  </div>
</template>
