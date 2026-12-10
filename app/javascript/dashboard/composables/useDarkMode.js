import { ref } from 'vue';

// Whether the dashboard is in dark mode (the theme helper toggles the "dark" class on the
// body), kept in sync for every caller by one observer
const isDark = ref(false);
let observer = null;

export function useDarkMode() {
  if (!observer && typeof document !== 'undefined') {
    isDark.value = document.body.classList.contains('dark');
    observer = new MutationObserver(() => {
      isDark.value = document.body.classList.contains('dark');
    });
    observer.observe(document.body, {
      attributes: true,
      attributeFilter: ['class'],
    });
  }
  return { isDark };
}
