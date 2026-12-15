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

  // The internal chat has a tone of its own (Perfil › Notificações), the conversations' one
  // by default, at the same volume
  const playInternalChatSound = (roomType, mentionsMe = false) => {
    if (!shouldRingInternalChat(mode.value, roomType, mentionsMe)) return;
    const tone =
      uiSettings.value.internal_chat_tone ||
      uiSettings.value.notification_tone ||
      DEFAULT_TONE;
    const audio = new Audio(`${ALERT_PATH_PREFIX}${tone}.mp3`);
    audio.volume = (uiSettings.value.notification_volume ?? 100) / 100;
    audio.play().catch(() => {});
  };

  return { mode, setMode, playInternalChatSound };
}
