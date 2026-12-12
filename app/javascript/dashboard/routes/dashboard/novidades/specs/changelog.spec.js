import { CHANGELOG, isNewEntry, latestChangelogDate } from '../changelog';
import ptBR from 'dashboard/i18n/locale/pt_BR/novidades.json';
import en from 'dashboard/i18n/locale/en/novidades.json';

describe('changelog', () => {
  it('has a title and a text for every entry in both languages', () => {
    CHANGELOG.forEach(({ key, area }) => {
      [ptBR, en].forEach(locale => {
        expect(locale.NOVIDADES.ENTRIES[key].TITLE).toBeTruthy();
        expect(locale.NOVIDADES.ENTRIES[key].TEXT).toBeTruthy();
        expect(locale.NOVIDADES.AREAS[area]).toBeTruthy();
      });
    });
  });

  it('marks only entries after the last visit as new', () => {
    const entry = { date: '2026-12-12' };
    expect(isNewEntry(entry, '2026-12-11')).toBe(true);
    expect(isNewEntry(entry, '2026-12-12')).toBe(false);
    expect(isNewEntry(entry, '')).toBe(false);
  });

  it('finds the latest date', () => {
    expect(
      latestChangelogDate([{ date: '2026-12-09' }, { date: '2026-12-12' }])
    ).toBe('2026-12-12');
  });
});
