import {
  arrangeMessages,
  dayLabel,
  mentionQuery,
  messageParts,
  readState,
} from '../internalChatMessages';

const at = (day, hour, minute = 0) =>
  new Date(2026, 11, day, hour, minute).getTime() / 1000;

describe('internalChatMessages', () => {
  it('labels today, yesterday and older days', () => {
    const now = at(12, 15);
    expect(dayLabel(at(12, 8), now)).toEqual({ key: 'TODAY' });
    expect(dayLabel(at(11, 23), now)).toEqual({ key: 'YESTERDAY' });
    expect(dayLabel(at(3, 9), now)).toEqual({ date: '03/12/2026' });
  });

  it('groups consecutive messages of the same person', () => {
    const maria = { id: 1 };
    const levi = { id: 2 };
    const arranged = arrangeMessages([
      { id: 1, sender: maria, created_at: at(11, 9) },
      { id: 2, sender: maria, created_at: at(11, 9, 2) },
      { id: 3, sender: levi, created_at: at(11, 9, 3) },
      { id: 4, sender: levi, created_at: at(11, 9, 30) },
      { id: 5, sender: levi, created_at: at(12, 8) },
    ]);
    expect(arranged.map(item => [item.newDay, item.startsGroup])).toEqual([
      [true, true],
      [false, false],
      [false, true],
      [false, true],
      [true, true],
    ]);
  });

  it('finds links and mentions in the text', () => {
    expect(
      messageParts('@Maria Souza veja https://kznet.com.br ok', ['Maria Souza'])
    ).toEqual([
      { type: 'mention', value: '@Maria Souza' },
      { type: 'text', value: ' veja ' },
      { type: 'link', value: 'https://kznet.com.br' },
      { type: 'text', value: ' ok' },
    ]);
  });

  it('marks a message read once every other member read after it', () => {
    const message = { created_at: 100 };
    expect(readState(message, { 2: 150 })).toBe('read');
    expect(readState(message, { 2: 150, 3: 90 })).toBe('sent');
    expect(readState(message, { 2: null })).toBe('sent');
    expect(readState(message, {})).toBe('sent');
  });

  it('reads the mention being typed', () => {
    expect(mentionQuery('oi @Ma', 6)).toBe('Ma');
    expect(mentionQuery('oi @', 4)).toBe('');
    expect(mentionQuery('email@kz', 8)).toBeNull();
  });
});
