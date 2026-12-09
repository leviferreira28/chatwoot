import { summarizeCallsByAgent } from '../callReport';

describe('callReport helper', () => {
  it('summarizes calls per agent, longest talk time first', () => {
    const calls = [
      {
        user_id: 1,
        user_name: 'Ana',
        direction: 'outbound',
        status: 'answered',
        duration_seconds: 60,
      },
      {
        user_id: 1,
        user_name: 'Ana',
        direction: 'inbound',
        status: 'missed',
        duration_seconds: 0,
      },
      {
        user_id: 2,
        user_name: 'Bruno',
        direction: 'inbound',
        status: 'answered',
        duration_seconds: 300,
      },
    ];

    expect(summarizeCallsByAgent(calls)).toEqual([
      {
        userId: 2,
        userName: 'Bruno',
        outbound: 0,
        inbound: 1,
        missed: 0,
        totalSeconds: 300,
      },
      {
        userId: 1,
        userName: 'Ana',
        outbound: 1,
        inbound: 1,
        missed: 1,
        totalSeconds: 60,
      },
    ]);
  });
});
