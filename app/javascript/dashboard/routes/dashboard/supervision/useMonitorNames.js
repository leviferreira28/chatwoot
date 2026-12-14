import { useMapGetter } from 'dashboard/composables/store';

// Names shown on the monitor: agents the supervisor follows come from the monitor cards,
// any other agent, team or inbox from the dashboard store
export function useMonitorNames({ agentCards, teams }) {
  const inboxes = useMapGetter('inboxes/getInboxes');
  const agents = useMapGetter('agents/getAgents');

  const inboxName = id =>
    inboxes.value.find(inbox => inbox.id === id)?.name || '';

  const teamName = id => teams.value.find(team => team.id === id)?.name || '';

  const agentName = id => {
    if (!id) return '';
    const card = agentCards.value.find(item => item.id === id);
    return (
      card?.name || agents.value.find(agent => agent.id === id)?.name || ''
    );
  };

  return { inboxName, teamName, agentName };
}
