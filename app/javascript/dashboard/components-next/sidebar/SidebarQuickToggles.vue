<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { LocalStorage } from 'shared/helpers/localStorage';
import { LOCAL_STORAGE_KEYS } from 'dashboard/constants/localStorage';
import { setColorTheme } from 'dashboard/helper/themeHelper';
import { useSoundMode } from 'dashboard/composables/useSoundMode';
import { SOUND_MODES } from 'dashboard/helper/soundMode';
import Icon from 'dashboard/components-next/icon/Icon.vue';

defineProps({
  isCollapsed: { type: Boolean, default: false },
});

const { t } = useI18n();
const { mode: soundMode, setMode: setSoundMode } = useSoundMode();

const isDark = ref(document.body.classList.contains('dark'));

const toggleTheme = () => {
  const theme = isDark.value ? 'light' : 'dark';
  LocalStorage.set(LOCAL_STORAGE_KEYS.COLOR_SCHEME, theme);
  setColorTheme(window.matchMedia('(prefers-color-scheme: dark)').matches);
  isDark.value = theme === 'dark';
};

const isSoundOn = computed(() => soundMode.value !== SOUND_MODES.NONE);

// Same setting as the sound menu of the top bar: everything on or everything off
const toggleSound = () => {
  setSoundMode(isSoundOn.value ? SOUND_MODES.NONE : SOUND_MODES.ALL);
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
