import { conversationProtocol, formatElapsed } from '../conversationTimer';

describe('conversationTimer helper', () => {
  it('formats the elapsed time with the largest units', () => {
    expect(formatElapsed(9)).toBe('9s');
    expect(formatElapsed(4 * 60 + 9)).toBe('4min 09s');
    expect(formatElapsed(3600 + 5 * 60 + 9)).toBe('1h 05min 09s');
    expect(formatElapsed(2 * 86400 + 3 * 3600 + 5 * 60)).toBe('2d 3h 05min');
    expect(formatElapsed(-5)).toBe('0s');
  });

  it('builds the protocol from the opening date and the conversation number', () => {
    const createdAt = new Date(2026, 11, 9, 10, 30).getTime() / 1000;
    expect(conversationProtocol({ id: 1042, created_at: createdAt })).toBe(
      '2026120900001042'
    );
  });

  it('prefers the protocol the bot saved on the conversation', () => {
    expect(
      conversationProtocol({
        id: 1042,
        created_at: 1,
        custom_attributes: { protocolo: 'KZ-778' },
      })
    ).toBe('KZ-778');
    expect(conversationProtocol({})).toBe('');
  });
});
