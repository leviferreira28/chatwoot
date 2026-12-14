import {
  CHANGELOG,
  groupByUpdate,
  isNewEntry,
  latestChangelogDate,
} from '../changelog';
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

  it('escapes the characters vue-i18n reads as syntax: a bare @ breaks the whole page', () => {
    const literal = /\{'[^']*'\}/g;
    CHANGELOG.forEach(({ key }) => {
      [ptBR, en].forEach(locale => {
        const text = locale.NOVIDADES.ENTRIES[key].TEXT.replace(literal, '');
        expect(text).not.toMatch(/[@{}|]/);
      });
    });
  });

  it('marks only entries after the last visit as new', () => {
    const entry = { date: '2026-12-12' };
    expect(isNewEntry(entry, '2026-12-11')).toBe(true);
    expect(isNewEntry(entry, '2026-12-12')).toBe(false);
    expect(isNewEntry(entry, '')).toBe(false);
  });

  it('groups entries by update, newest first, splitting new features and fixes', () => {
    const groups = groupByUpdate([
      { key: 'A', date: '2026-12-13' },
      { key: 'B', date: '2026-12-14', kind: 'fix' },
      { key: 'C', date: '2026-12-14' },
    ]);

    expect(groups.map(group => group.date)).toEqual([
      '2026-12-14',
      '2026-12-13',
    ]);
    expect(groups[0].features.map(entry => entry.key)).toEqual(['C']);
    expect(groups[0].fixes.map(entry => entry.key)).toEqual(['B']);
  });

  it('finds the latest date', () => {
    expect(
      latestChangelogDate([{ date: '2026-12-09' }, { date: '2026-12-12' }])
    ).toBe('2026-12-12');
  });
});
