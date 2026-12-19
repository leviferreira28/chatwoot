// Which channels an agent takes the first message of. A channel has one entry agent; an agent
// may have many channels, and the other agents get conversations by transfer, whatever the
// channel.

// The channels this agent answers now
export const channelIdsOf = (channels, agentId) =>
  channels
    .filter(channel => agentId && channel.ai_agent_id === agentId)
    .map(channel => channel.inbox_id);

// What saving the agent changes: [{ inbox_id, ai_agent_id }] for the channels that move, and
// the names of the ones the AI starts answering (to confirm first)
export const channelChanges = ({ channels, agentId, selectedIds }) => {
  const assignments = [];
  const turnedOn = [];
  channels.forEach(channel => {
    const selected = selectedIds.includes(channel.inbox_id);
    const isMine = channel.ai_agent_id === agentId;
    if (selected && !isMine) {
      assignments.push({ inbox_id: channel.inbox_id, ai_agent_id: agentId });
      if (!channel.ai_agent_id) turnedOn.push(channel.name);
    }
    if (!selected && isMine) {
      assignments.push({ inbox_id: channel.inbox_id, ai_agent_id: null });
    }
  });
  return { assignments, turnedOn };
};
