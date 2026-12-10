import { computed } from 'vue';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { useMapGetter } from 'dashboard/composables/store';
import { initializeAudioAlerts } from 'dashboard/helper/scriptHelpers';
import {
  currentSoundMode,
  soundModeSettings,
  shouldRingInternalChat,
} from 'dashboard/helper/soundMode';

const ALERT_PATH_PREFIX = '/audio/dashboard/';
const DEFAULT_TONE = 'ding';

// The agent's notification sound mode, saved in their own settings so it follows them
// on every device
export function useSoundMode() {
  const { uiSettings, updateUISettings } = useUISettings();
  const currentUser = useMapGetter('getCurrentUser');

  const mode = computed(() => currentSoundMode(uiSettings.value));

  const setMode = next => {
    updateUISettings(soundModeSettings(next, uiSettings.value));
    initializeAudioAlerts(currentUser.value);
  };

  const playInternalChatSound = roomType => {
    if (!shouldRingInternalChat(mode.value, roomType)) return;
    const tone = uiSettings.value.notification_tone || DEFAULT_TONE;
    new Audio(`${ALERT_PATH_PREFIX}${tone}.mp3`).play().catch(() => {});
  };

  return { mode, setMode, playInternalChatSound };
}
