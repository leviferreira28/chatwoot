import {
  CHANGELOG,
  groupByUpdate,
  isNewEntry,
  newEntries,
  seenMarker,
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

  it('marks entries after the last visit as new, also those added later the same day', () => {
    const entry = { key: 'B', date: '2026-12-12' };
    expect(isNewEntry(entry, { date: '2026-12-11', keys: ['A'] })).toBe(true);
    expect(isNewEntry(entry, { date: '2026-12-12', keys: ['A'] })).toBe(true);
    expect(isNewEntry(entry, { date: '2026-12-12', keys: ['A', 'B'] })).toBe(
      false
    );
    expect(isNewEntry(entry, null)).toBe(false);
  });

  it('reads the older setting, a date alone, counting its same-day entries once', () => {
    expect(isNewEntry({ key: 'B', date: '2026-12-12' }, '2026-12-12')).toBe(
      true
    );
    expect(isNewEntry({ key: 'A', date: '2026-12-11' }, '2026-12-12')).toBe(
      false
    );
  });

  it('remembers the newest date and its entries as seen', () => {
    const entries = [
      { key: 'A', date: '2026-12-11' },
      { key: 'B', date: '2026-12-12' },
      { key: 'C', date: '2026-12-12' },
    ];
    const seen = seenMarker(entries);
    expect(seen).toEqual({ date: '2026-12-12', keys: ['B', 'C'] });
    expect(newEntries(entries, seen)).toEqual([]);
    expect(
      newEntries([...entries, { key: 'D', date: '2026-12-12' }], seen).map(
        entry => entry.key
      )
    ).toEqual(['D']);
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
