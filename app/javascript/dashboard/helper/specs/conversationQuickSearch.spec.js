import { matchesQuickSearch } from '../conversationQuickSearch';

const conversation = {
  meta: { sender: { name: 'Maria Souza', phone_number: '+5575992511474' } },
};

describe('matchesQuickSearch', () => {
  it('finds the contact by part of the name, in any case', () => {
    expect(matchesQuickSearch(conversation, 'maria')).toBe(true);
    expect(matchesQuickSearch(conversation, 'SOUZA')).toBe(true);
    expect(matchesQuickSearch(conversation, 'joão')).toBe(false);
  });

  it('finds the contact by the number written with or without formatting', () => {
    expect(matchesQuickSearch(conversation, '75 99251-1474')).toBe(true);
    expect(matchesQuickSearch(conversation, '1474')).toBe(true);
    expect(matchesQuickSearch(conversation, '12')).toBe(false);
  });

  it('keeps every conversation while the box is empty', () => {
    expect(matchesQuickSearch(conversation, '  ')).toBe(true);
  });
});
