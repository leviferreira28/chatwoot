<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { LocalStorage } from 'shared/helpers/localStorage';
import { LOCAL_STORAGE_KEYS } from 'dashboard/constants/localStorage';
import { setColorTheme } from 'dashboard/helper/themeHelper';
import { useUISettings } from 'dashboard/composables/useUISettings';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import SoundModeMenu from './SoundModeMenu.vue';

defineProps({
  isCollapsed: { type: Boolean, default: false },
});

const { t } = useI18n();

const isDark = ref(document.body.classList.contains('dark'));

// Whether the menu's panel closes by itself when a conversation opens (on by default)
const { uiSettings, updateUISettings } = useUISettings();
const isAutoCollapse = computed(
  () => uiSettings.value.sidebar_auto_collapse !== false
);
const toggleAutoCollapse = () => {
  updateUISettings({ sidebar_auto_collapse: !isAutoCollapse.value });
};

const toggleTheme = () => {
  const theme = isDark.value ? 'light' : 'dark';
  LocalStorage.set(LOCAL_STORAGE_KEYS.COLOR_SCHEME, theme);
  setColorTheme(window.matchMedia('(prefers-color-scheme: dark)').matches);
  isDark.value = theme === 'dark';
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
    key: 'auto-collapse',
    icon: 'i-lucide-panel-left-dashed',
    label: isAutoCollapse.value
      ? t('SIDEBAR.QUICK_TOGGLES.AUTO_COLLAPSE_ON')
      : t('SIDEBAR.QUICK_TOGGLES.AUTO_COLLAPSE_OFF'),
    active: isAutoCollapse.value,
    activeClass: 'bg-n-brand/10 text-n-brand',
    action: toggleAutoCollapse,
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
          ? button.activeClass || 'bg-n-ruby-3 text-n-ruby-11'
          : 'text-n-slate-11 hover:bg-n-alpha-2',
      ]"
      :aria-label="button.label"
      @click="button.action"
    >
      <Icon :icon="button.icon" class="size-4" />
    </button>
    <SoundModeMenu
      :is-collapsed="isCollapsed"
      :class="isCollapsed ? '' : 'flex-1'"
    />
  </div>
</template>
