// Notification sound modes chosen from the top bar (like ZPRO's): everything rings,
// internal chat groups are quiet, the internal chat is quiet, or nothing rings
export const SOUND_MODES = {
  ALL: 'all',
  QUIET_GROUPS: 'quiet_groups',
  NO_INTERNAL_CHAT: 'no_internal_chat',
  NONE: 'none',
};

export const AUDIO_OFF = 'none';
const AUDIO_DEFAULT = 'mine';

export const currentSoundMode = uiSettings => {
  if (Object.values(SOUND_MODES).includes(uiSettings.sound_mode)) {
    return uiSettings.sound_mode;
  }
  return uiSettings.enable_audio_alerts === AUDIO_OFF
    ? SOUND_MODES.NONE
    : SOUND_MODES.ALL;
};

// UI settings to save for a mode. Conversation sounds keep the agent's own choice
// (mine, all...) and get it back when the sound is turned on again.
export const soundModeSettings = (mode, uiSettings) => {
  const audioAlerts = uiSettings.enable_audio_alerts || AUDIO_OFF;
  if (mode === SOUND_MODES.NONE) {
    return {
      sound_mode: mode,
      enable_audio_alerts: AUDIO_OFF,
      ...(audioAlerts !== AUDIO_OFF ? { last_audio_alerts: audioAlerts } : {}),
    };
  }
  return {
    sound_mode: mode,
    enable_audio_alerts:
      audioAlerts !== AUDIO_OFF
        ? audioAlerts
        : uiSettings.last_audio_alerts || AUDIO_DEFAULT,
  };
};

// Internal chat rooms: direct messages, groups and the company-wide channel
// A mention (@) rings unless everything is quiet
export const shouldRingInternalChat = (mode, roomType, mentionsMe = false) => {
  if (mode === SOUND_MODES.NONE) return false;
  if (mentionsMe) return true;
  if (mode === SOUND_MODES.NO_INTERNAL_CHAT) return false;
  if (mode === SOUND_MODES.QUIET_GROUPS) return roomType === 'direct';
  return true;
};
