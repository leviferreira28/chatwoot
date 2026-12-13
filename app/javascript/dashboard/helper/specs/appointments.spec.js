import {
  appointmentGroup,
  defaultDueDate,
  fromLocalInput,
  toLocalInput,
} from '../appointments';

describe('appointments helper', () => {
  const now = new Date(2026, 11, 13, 15, 30);
  const at = date => ({ status: 'pending', due_at: date.getTime() / 1000 });

  it('groups appointments into late, today, next and done', () => {
    expect(appointmentGroup(at(new Date(2026, 11, 13, 9, 0)), now)).toBe(
      'LATE'
    );
    expect(appointmentGroup(at(new Date(2026, 11, 13, 18, 0)), now)).toBe(
      'TODAY'
    );
    expect(appointmentGroup(at(new Date(2026, 11, 14, 8, 0)), now)).toBe(
      'NEXT'
    );
    expect(
      appointmentGroup(
        { ...at(new Date(2026, 11, 13, 9, 0)), status: 'done' },
        now
      )
    ).toBe('DONE');
  });

  it('reads and writes the local date and time of the form', () => {
    const date = new Date(2026, 11, 13, 16, 5);
    expect(toLocalInput(date)).toBe('2026-12-13T16:05');
    expect(fromLocalInput('2026-12-13T16:05')).toBe(date.getTime() / 1000);
  });

  it('suggests the next full hour', () => {
    expect(defaultDueDate(now)).toEqual(new Date(2026, 11, 13, 16, 0));
  });
});
