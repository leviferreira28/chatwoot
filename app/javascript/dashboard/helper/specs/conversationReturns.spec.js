import { summarizeReturnsByAgent } from '../conversationReturns';

describe('summarizeReturnsByAgent', () => {
  it('counts manual and timeout returns per agent, most returns first', () => {
    const summary = summarizeReturnsByAgent([
      { user_id: 1, user_name: 'Ana', kind: 'manual' },
      { user_id: 2, user_name: 'Bruno', kind: 'timeout' },
      { user_id: 2, user_name: 'Bruno', kind: 'manual' },
      { user_id: 2, user_name: 'Bruno', kind: 'timeout' },
    ]);

    expect(summary).toEqual([
      { userId: 2, userName: 'Bruno', manual: 1, timeout: 2 },
      { userId: 1, userName: 'Ana', manual: 1, timeout: 0 },
    ]);
  });
});
