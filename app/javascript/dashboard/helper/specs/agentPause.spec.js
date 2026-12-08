import {
  formatPauseDuration,
  elapsedPauseSeconds,
  isPauseOverLimit,
  summarizePausesByAgent,
  pausesToCsv,
} from '../agentPause';

describe('agentPause helper', () => {
  it('formats durations as HH:MM:SS', () => {
    expect(formatPauseDuration(0)).toBe('00:00:00');
    expect(formatPauseDuration(3725)).toBe('01:02:05');
  });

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

  it('builds a CSV with escaped values', () => {
    const csv = pausesToCsv(
      [{ user_name: 'Silva, Ana', reason_name: 'Café' }],
      [
        { header: 'Agent', value: pause => pause.user_name },
        { header: 'Reason', value: pause => pause.reason_name },
      ]
    );
    expect(csv).toBe('Agent,Reason\n"Silva, Ana",Café');
  });
});
