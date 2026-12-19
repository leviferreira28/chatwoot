import {
  normalizeBusinessHours,
  isDayRangeValid,
  holidayPayload,
  holidayPlace,
  holidayWhenLabel,
  isHolidayHoursValid,
} from '../teamBusinessHours';

describe('teamBusinessHours helper', () => {
  it('fills the week from Monday, keeping saved days', () => {
    const week = normalizeBusinessHours([
      { day_of_week: 3, closed: false, open: '09:00', close: '17:00' },
    ]);

    expect(week.map(day => day.day_of_week)).toEqual([1, 2, 3, 4, 5, 6, 0, 7]);
    expect(week[2]).toEqual({
      day_of_week: 3,
      closed: false,
      open: '09:00',
      close: '17:00',
    });
    expect(week[6].closed).toBe(true);
    // Holidays close the team unless it saved holiday hours
    expect(week[7].closed).toBe(true);
    expect(
      normalizeBusinessHours([
        { day_of_week: 7, closed: false, open: '08:00', close: '12:00' },
      ])[7]
    ).toMatchObject({ closed: false, open: '08:00', close: '12:00' });
  });

  it('requires closing after opening on open days', () => {
    expect(
      isDayRangeValid({ closed: false, open: '18:00', close: '08:00' })
    ).toBe(false);
    expect(
      isDayRangeValid({ closed: true, open: '18:00', close: '08:00' })
    ).toBe(true);
  });

  it('builds an all-day holiday payload for every team', () => {
    expect(
      holidayPayload({
        name: ' Natal ',
        scope: 'national',
        state: 'BA',
        city: '',
        teamId: '',
        allDay: true,
        date: '2026-12-25',
        hoursMode: 'custom',
        openTime: '08:00',
        closeTime: '11:00',
      })
    ).toEqual({
      name: 'Natal',
      holiday_scope: 'national',
      state: null,
      city: null,
      team_id: null,
      all_day: true,
      date: '2026-12-25',
      starts_at: null,
      ends_at: null,
      hours_mode: 'custom',
      open_time: '08:00',
      close_time: '11:00',
    });
  });

  it('checks the special hours of a holiday', () => {
    const form = { allDay: true, hoursMode: 'custom', openTime: '12:00' };

    expect(isHolidayHoursValid({ ...form, closeTime: '11:00' })).toBe(false);
    expect(isHolidayHoursValid({ ...form, closeTime: '13:00' })).toBe(true);
    expect(isHolidayHoursValid({ allDay: true, hoursMode: 'team' })).toBe(true);
  });

  it('keeps the state and the city of a municipal holiday', () => {
    const payload = holidayPayload({
      name: 'São João',
      scope: 'municipal',
      state: 'BA',
      city: ' Feira de Santana ',
      teamId: '',
      allDay: true,
      date: '2027-06-24',
    });

    expect(payload).toMatchObject({ state: 'BA', city: 'Feira de Santana' });
    expect(
      holidayPlace({
        holiday_scope: 'municipal',
        state: 'BA',
        city: 'Serrinha',
      })
    ).toBe('Serrinha/BA');
    expect(holidayPlace({ holiday_scope: 'national' })).toBe('');
  });

  it('labels holidays by date or period', () => {
    expect(holidayWhenLabel({ all_day: true, date: '2026-12-25' })).toBe(
      '25/12/2026'
    );
    const startsAt = new Date(2026, 11, 24, 12, 0).getTime() / 1000;
    const endsAt = new Date(2026, 11, 26, 8, 0).getTime() / 1000;
    expect(
      holidayWhenLabel({ all_day: false, starts_at: startsAt, ends_at: endsAt })
    ).toBe('24/12/2026 12:00 → 26/12/2026 08:00');
  });
});
