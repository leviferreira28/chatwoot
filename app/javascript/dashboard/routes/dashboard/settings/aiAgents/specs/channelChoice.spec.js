import { channelChanges, channelIdsOf } from '../channelChoice';

const channels = [
  { inbox_id: 1, name: 'EVO API', ai_agent_id: 7 },
  { inbox_id: 2, name: 'kznet provedor', ai_agent_id: null },
  { inbox_id: 3, name: 'TESTE ZAPO', ai_agent_id: 9 },
];

describe('channelChoice', () => {
  it('lists the channels of an agent', () => {
    expect(channelIdsOf(channels, 7)).toEqual([1]);
    expect(channelIdsOf(channels, undefined)).toEqual([]);
  });

  it('moves only what changed and names the channels turned on', () => {
    const changes = channelChanges({
      channels,
      agentId: 7,
      selectedIds: [2, 3],
    });

    expect(changes.assignments).toEqual([
      { inbox_id: 1, ai_agent_id: null },
      { inbox_id: 2, ai_agent_id: 7 },
      { inbox_id: 3, ai_agent_id: 7 },
    ]);
    // TESTE ZAPO only changes agent: the AI already answers it
    expect(changes.turnedOn).toEqual(['kznet provedor']);
  });

  it('changes nothing when the choice is the same', () => {
    expect(channelChanges({ channels, agentId: 7, selectedIds: [1] })).toEqual({
      assignments: [],
      turnedOn: [],
    });
  });
});
