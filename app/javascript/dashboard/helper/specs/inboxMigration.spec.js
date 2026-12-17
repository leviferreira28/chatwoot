import { migrationTargets } from '../inboxMigration';

const INBOXES = [
  { id: 1, whatsapp_line: '557591375419' },
  { id: 2, whatsapp_line: '557591375419' },
  { id: 3, whatsapp_line: '557591375419', inactive_at: 1 },
  { id: 4, whatsapp_line: '557591375419', hybrid_transport: true },
  { id: 5, whatsapp_line: '557599318329' },
  { id: 6, whatsapp_line: null },
];

describe('migrationTargets', () => {
  it('offers only active inboxes of the same number', () => {
    expect(migrationTargets(INBOXES, [1]).map(inbox => inbox.id)).toEqual([2]);
  });

  it('offers nothing when the sources are of different numbers or have none', () => {
    expect(migrationTargets(INBOXES, [1, 5])).toEqual([]);
    expect(migrationTargets(INBOXES, [6])).toEqual([]);
  });
});
