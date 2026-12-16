import { computed } from 'vue';
import { useUISettings } from 'dashboard/composables/useUISettings';
import {
  CHANGELOG,
  newEntries,
  seenMarker,
} from 'dashboard/routes/dashboard/novidades/changelog';

// The agent's unseen "Novidades", for the notice on sign-in and the mark on the bell
export const NOVIDADES_SEEN_SETTING = 'kz_changelog_seen';

export function useNovidadesNews() {
  const { uiSettings, updateUISettings } = useUISettings();

  const unseen = computed(() =>
    newEntries(CHANGELOG, uiSettings.value?.[NOVIDADES_SEEN_SETTING])
  );

  const markSeen = () =>
    updateUISettings({ [NOVIDADES_SEEN_SETTING]: seenMarker(CHANGELOG) });

  return { unseen, markSeen };
}
