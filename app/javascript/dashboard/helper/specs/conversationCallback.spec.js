import { isCallbackLate } from '../conversationCallback';

describe('isCallbackLate', () => {
  const now = new Date(2026, 11, 13, 21, 0).getTime();
  const at = date => ({ note: 'Retornar', due_at: date.getTime() / 1000 });

  it('is late once the scheduled time has passed', () => {
    expect(isCallbackLate(at(new Date(2026, 11, 13, 20, 0)), now)).toBe(true);
    expect(isCallbackLate(at(new Date(2026, 11, 13, 22, 0)), now)).toBe(false);
  });

  it('is never late without a scheduled time', () => {
    expect(isCallbackLate({ note: 'Antigo' }, now)).toBe(false);
    expect(isCallbackLate(null, now)).toBe(false);
  });
});
