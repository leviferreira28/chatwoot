import {
  teamsServingInbox,
  teamsServingAllInboxes,
  transferTeams,
} from '../teamChannels';

const teams = [
  { id: 1, name: 'suporte', inbox_ids: [6, 7] },
  { id: 2, name: 'comercial', inbox_ids: [6] },
  { id: 3, name: 'financeiro', inbox_ids: [] },
];

describe('teamChannels', () => {
  it('lists the teams that serve a channel', () => {
    expect(teamsServingInbox(teams, '7').map(team => team.id)).toEqual([1]);
  });

  it('lists the teams that serve every channel of a selection', () => {
    expect(teamsServingAllInboxes(teams, [6, 7]).map(team => team.id)).toEqual([
      1,
    ]);
  });

  it('keeps the conversation team among the transfer choices', () => {
    expect(transferTeams(teams, 7, 3).map(team => team.id)).toEqual([1, 3]);
  });
});
