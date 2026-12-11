import { computed } from 'vue';
import { useUISettings } from 'dashboard/composables/useUISettings';

// Spoken explanation of the tour, with the browser's own speech synthesis in Portuguese.
// On by default; the agent can mute it and the choice is kept in the user's settings.
const MUTED_KEY = 'kz_tour_voice_muted';
const SPEECH_LANG = 'pt-BR';

const synth = typeof window !== 'undefined' ? window.speechSynthesis : null;

const portugueseVoice = () =>
  synth?.getVoices().find(voice => voice.lang?.toLowerCase().startsWith('pt'));

export function useTourVoice() {
  const { uiSettings, updateUISettings } = useUISettings();

  const isSupported = !!synth;
  const isMuted = computed(() => uiSettings.value?.[MUTED_KEY] === true);

  const stop = () => {
    synth?.cancel();
  };

  const speak = text => {
    if (!isSupported || isMuted.value || !text) return;
    stop();
    const utterance = new SpeechSynthesisUtterance(text);
    utterance.lang = SPEECH_LANG;
    const voice = portugueseVoice();
    if (voice) utterance.voice = voice;
    synth.speak(utterance);
  };

  const toggleMute = () => {
    if (!isMuted.value) stop();
    updateUISettings({ [MUTED_KEY]: !isMuted.value });
  };

  return { isSupported, isMuted, speak, stop, toggleMute };
}
