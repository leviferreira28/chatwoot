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

  it('waits for the agent to start a conversation that reached them', () => {
    expect(
      queueState({
        id: 1,
        status: 'open',
        meta: { assignee: { id: 2 } },
        additional_attributes: { awaiting_accept: { since: 1 } },
      })
    ).toBe(QUEUE_STATES.AWAITING_ACCEPT);
  });
});
