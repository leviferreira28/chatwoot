import {
  acceptCountdown,
  formatCountdown,
  queueState,
  QUEUE_STATES,
} from '../conversationQueue';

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

describe('acceptCountdown', () => {
  const conversation = {
    additional_attributes: {
      awaiting_accept: { since: 1000, expires_at: 1600 },
    },
  };

  it('counts the seconds left and turns urgent in the last 30%', () => {
    expect(acceptCountdown(conversation, 1100)).toEqual({
      remaining: 500,
      urgent: false,
    });
    expect(acceptCountdown(conversation, 1500)).toEqual({
      remaining: 100,
      urgent: true,
    });
    expect(acceptCountdown(conversation, 1700).remaining).toBe(0);
  });

  it('has no countdown without a time limit', () => {
    expect(
      acceptCountdown(
        { additional_attributes: { awaiting_accept: { since: 1 } } },
        5
      )
    ).toBeNull();
  });

  it('formats minutes and seconds', () => {
    expect(formatCountdown(125)).toBe('2:05');
  });
});
