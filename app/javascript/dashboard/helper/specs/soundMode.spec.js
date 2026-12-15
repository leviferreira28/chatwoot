import {
  SOUND_MODES,
  currentSoundMode,
  soundModeSettings,
  shouldRingInternalChat,
} from '../soundMode';

describe('soundMode', () => {
  it('reads the saved mode, or the old on/off alert setting', () => {
    expect(currentSoundMode({ sound_mode: 'quiet_groups' })).toBe(
      SOUND_MODES.QUIET_GROUPS
    );
    expect(currentSoundMode({ enable_audio_alerts: 'none' })).toBe(
      SOUND_MODES.NONE
    );
    expect(currentSoundMode({ enable_audio_alerts: 'mine' })).toBe(
      SOUND_MODES.ALL
    );
  });

  it('turns conversation sounds off and brings the agent choice back', () => {
    const off = soundModeSettings(SOUND_MODES.NONE, {
      enable_audio_alerts: 'assigned+unassigned',
    });
    expect(off).toEqual({
      sound_mode: 'none',
      enable_audio_alerts: 'none',
      last_audio_alerts: 'assigned+unassigned',
    });

    expect(
      soundModeSettings(SOUND_MODES.ALL, {
        enable_audio_alerts: 'none',
        last_audio_alerts: 'assigned+unassigned',
      })
    ).toEqual({
      sound_mode: 'all',
      enable_audio_alerts: 'assigned+unassigned',
    });
  });

  it('rings the internal chat by mode and room type', () => {
    expect(shouldRingInternalChat(SOUND_MODES.ALL, 'group')).toBe(true);
    expect(shouldRingInternalChat(SOUND_MODES.QUIET_GROUPS, 'group')).toBe(
      false
    );
    expect(shouldRingInternalChat(SOUND_MODES.QUIET_GROUPS, 'direct')).toBe(
      true
    );
    expect(shouldRingInternalChat(SOUND_MODES.NO_INTERNAL_CHAT, 'direct')).toBe(
      false
    );
    expect(shouldRingInternalChat(SOUND_MODES.NONE, 'direct')).toBe(false);
  });
});

describe('shouldRingInternalChat with a mention', () => {
  it('rings a mention even with the internal chat muted, but not with everything quiet', () => {
    expect(
      shouldRingInternalChat(SOUND_MODES.NO_INTERNAL_CHAT, 'group', true)
    ).toBe(true);
    expect(shouldRingInternalChat(SOUND_MODES.NONE, 'group', true)).toBe(false);
  });
});
