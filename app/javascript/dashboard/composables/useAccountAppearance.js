import { computed, ref, watch } from 'vue';
import { useStore } from 'dashboard/composables/store';
import AccountAppearanceAPI from 'dashboard/api/accountAppearance';
import { useDarkMode } from 'dashboard/composables/useDarkMode';
import {
  setCustomFavicon,
  titleWithCount,
} from 'dashboard/helper/AudioAlerts/faviconHelper';
import {
  hexToRgbChannels,
  sidebarStyle,
} from 'dashboard/helper/accountAppearance';

// Branding of the current account, shared by the dashboard shell and the settings page
const appearance = ref({});
let installationTitle = null;
let followsDarkMode = false;

// Read outside the dashboard shell too (the K-Zé mascot), without the store
export const accountAppearance = appearance;

// The primary color of the current theme: dark mode has its own when support set one
const applyBrandColor = isDark => {
  const { primary_color: light, primary_color_dark: dark } = appearance.value;
  const brandChannels = hexToRgbChannels((isDark && dark) || light);
  const root = document.documentElement;
  if (brandChannels) {
    root.style.setProperty('--brand-color', brandChannels);
  } else {
    root.style.removeProperty('--brand-color');
  }
};

export function useAccountAppearance() {
  const store = useStore();
  const { isDark } = useDarkMode();

  const apply = value => {
    appearance.value = value || {};
    const { app_name: appName } = appearance.value;

    applyBrandColor(isDark.value);
    if (!followsDarkMode) {
      followsDarkMode = true;
      watch(isDark, applyBrandColor);
    }

    installationTitle =
      installationTitle || titleWithCount(document.title.trim(), 0, 0);
    document.title = titleWithCount(appName || installationTitle);
    // Without its own favicon the account's logo marks the browser tab
    setCustomFavicon(appearance.value.favicon_url || appearance.value.logo_url);

    store.dispatch('globalConfig/applyAccountBranding', {
      installationName: appName,
      logo: appearance.value.logo_url,
      logoDark: appearance.value.logo_dark_url || appearance.value.logo_url,
      logoThumbnail: appearance.value.favicon_url,
    });
  };

  const load = async () => {
    const response = await AccountAppearanceAPI.show();
    apply(response.data);
  };

  const save = async formData => {
    const response = await AccountAppearanceAPI.save(formData);
    apply(response.data);
  };

  return {
    appearance,
    // In dark mode the sidebar keeps the dark theme instead of the account colors
    sidebarStyle: computed(() =>
      isDark.value ? {} : sidebarStyle(appearance.value)
    ),
    apply,
    load,
    save,
  };
}
