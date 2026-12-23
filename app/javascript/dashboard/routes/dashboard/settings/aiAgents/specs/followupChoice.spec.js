import {
  FOLLOWUP_DEFAULTS,
  autoResolveCutsFollowup,
  followupOf,
  followupTotal,
} from '../followupChoice';

describe('followupChoice', () => {
  it('starts from the n8n defaults', () => {
    expect(followupOf({})).toEqual(FOLLOWUP_DEFAULTS);
    expect(followupOf({ followup: { ativo: true } }).ativo).toBe(true);
  });

  it('adds up the minutes until the close', () => {
    expect(followupTotal(FOLLOWUP_DEFAULTS)).toBe(80);
  });

  it('warns when the auto-resolve closes before the follow-up ends', () => {
    const followup = { ...FOLLOWUP_DEFAULTS, ativo: true };
    expect(autoResolveCutsFollowup(followup, 60)).toBe(true);
    expect(autoResolveCutsFollowup(followup, 120)).toBe(false);
    expect(autoResolveCutsFollowup(followup, null)).toBe(false);
    expect(autoResolveCutsFollowup(FOLLOWUP_DEFAULTS, 60)).toBe(false);
  });
});
