import { computed } from 'vue';
import { useUISettings } from 'dashboard/composables/useUISettings';
import VoiceAPI from 'dashboard/api/voice';

// Spoken explanation of the tour: in the ElevenLabs voice when the Super Admin set one up,
// otherwise with the browser's own speech synthesis in Portuguese. On by default; the agent
// can mute it and the choice is kept in the user's settings.
const MUTED_KEY = 'kz_tour_voice_muted';
const SPEECH_LANG = 'pt-BR';

const synth = typeof window !== 'undefined' ? window.speechSynthesis : null;

// Set when the installation has no ElevenLabs voice (or it fails), for the rest of the visit
let useBrowserVoice = false;
let currentAudio = null;
// Only the latest text plays: a quick click on Next drops the speech still on its way
let speechRequest = 0;

const portugueseVoice = () =>
  synth?.getVoices().find(voice => voice.lang?.toLowerCase().startsWith('pt'));

export function useTourVoice() {
  const { uiSettings, updateUISettings } = useUISettings();

  const isSupported = !!synth;
  const isMuted = computed(() => uiSettings.value?.[MUTED_KEY] === true);

  const stop = () => {
    speechRequest += 1;
    synth?.cancel();
    currentAudio?.pause();
    currentAudio = null;
  };

  const speakWithBrowser = text => {
    if (!synth) return;
    const utterance = new SpeechSynthesisUtterance(text);
    utterance.lang = SPEECH_LANG;
    const voice = portugueseVoice();
    if (voice) utterance.voice = voice;
    synth.speak(utterance);
  };

  const speak = async text => {
    if (isMuted.value || !text) return;
    stop();
    if (useBrowserVoice) {
      speakWithBrowser(text);
      return;
    }
    const request = speechRequest;
    let audio;
    try {
      const { data } = await VoiceAPI.speak(text);
      audio = data;
    } catch {
      // No ElevenLabs voice here (or it failed): the browser speaks from now on
      useBrowserVoice = true;
      if (request === speechRequest) speakWithBrowser(text);
      return;
    }
    if (request !== speechRequest) return;
    currentAudio = new Audio(URL.createObjectURL(audio));
    // The browser may hold back sound before the first click; that step just stays silent
    currentAudio.play().catch(() => {});
  };

  const toggleMute = () => {
    if (!isMuted.value) stop();
    updateUISettings({ [MUTED_KEY]: !isMuted.value });
  };

  return { isSupported, isMuted, speak, stop, toggleMute };
}
