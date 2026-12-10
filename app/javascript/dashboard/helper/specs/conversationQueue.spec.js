import { queueState, QUEUE_STATES } from '../conversationQueue';

describe('queueState', () => {
  it('reads waiting, automation and taken conversations', () => {
    expect(queueState({ id: 1, status: 'open', meta: {} })).toBe(
      QUEUE_STATES.WAITING
    );
    expect(
      queueState({ id: 1, status: 'pending', meta: { assignee: { id: 2 } } })
    ).toBe(QUEUE_STATES.AUTOMATION);
    expect(
      queueState({ id: 1, status: 'open', meta: { assignee: { id: 2 } } })
    ).toBeNull();
    expect(queueState({ id: 1, status: 'resolved', meta: {} })).toBeNull();
  });
});
