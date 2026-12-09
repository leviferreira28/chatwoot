import {
  elapsedPauseSeconds,
  isPauseOverLimit,
  summarizePausesByAgent,
} from '../agentPause';

describe('agentPause helper', () => {
  it('measures open pauses up to now and closed pauses up to their end', () => {
    const now = 1_000_000_000;
    expect(elapsedPauseSeconds({ started_at: 999_000 }, now)).toBe(1000);
    expect(
      elapsedPauseSeconds({ started_at: 999_000, ended_at: 999_100 }, now)
    ).toBe(100);
  });

  it('flags pauses that went over their limit', () => {
    const now = 1_000_000_000;
    const pause = { started_at: 999_000, max_duration_minutes: 10 };
    expect(isPauseOverLimit(pause, now)).toBe(true);
    expect(isPauseOverLimit({ ...pause, max_duration_minutes: 20 }, now)).toBe(
      false
    );
    expect(isPauseOverLimit({ started_at: 999_000 }, now)).toBe(false);
  });
});

describe('agentPause report helpers', () => {
  const now = 1_000_000_000;
  const pauses = [
    {
      user_id: 1,
      user_name: 'Bruno',
      started_at: 999_000,
      ended_at: 999_600,
      max_duration_minutes: 5,
    },
    { user_id: 1, user_name: 'Bruno', started_at: 999_700, ended_at: 999_760 },
    { user_id: 2, user_name: 'Maria', started_at: 999_900 },
  ];

  it('summarizes pauses per agent, longest total first', () => {
    expect(summarizePausesByAgent(pauses, now)).toEqual([
      {
        userId: 1,
        userName: 'Bruno',
        count: 2,
        totalSeconds: 660,
        exceededCount: 1,
      },
      {
        userId: 2,
        userName: 'Maria',
        count: 1,
        totalSeconds: 100,
        exceededCount: 0,
      },
    ]);
  });
});
