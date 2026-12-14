// Live monitor: turns the overview sent by the server into agent cards, queue cards, the
// numbers at the top and the red alerts.

// A customer waiting this long for a reply is shown in red and raises an alert
export const LONG_WAIT_MINUTES = 10;

export const AGENT_STATES = Object.freeze({
  PAUSED: 'paused',
  ONLINE: 'online',
  BUSY: 'busy',
  OFFLINE: 'offline',
});

const STATE_ORDER = [
  AGENT_STATES.PAUSED,
  AGENT_STATES.ONLINE,
  AGENT_STATES.BUSY,
  AGENT_STATES.OFFLINE,
];

export const UNASSIGNED = 'unassigned';

// Whole minutes since a unix timestamp (seconds); 0 without one
export const minutesSince = (timestamp, nowMs = Date.now()) => {
  if (!timestamp) return 0;
  return Math.max(0, Math.floor((nowMs - timestamp * 1000) / 60000));
};

// A pause outranks the presence the agent left on (agents often stay "online" in it)
export const agentState = agent => {
  if (agent.pause) return AGENT_STATES.PAUSED;
  if (agent.availability === AGENT_STATES.ONLINE) return AGENT_STATES.ONLINE;
  if (agent.availability === AGENT_STATES.BUSY) return AGENT_STATES.BUSY;
  return AGENT_STATES.OFFLINE;
};

export const isPauseExceeded = (pause, nowMs = Date.now()) =>
  !!pause?.max_duration_minutes &&
  minutesSince(pause.started_at, nowMs) > pause.max_duration_minutes;

// One card per agent: state, pause, their open conversations (longest wait first) and
// today's numbers; paused agents first, then online, busy and offline, busiest first
export const buildAgentCards = ({ agents, conversations, nowMs }) => {
  const cards = agents.map(agent => {
    const assigned = conversations
      .filter(conversation => conversation.assignee_id === agent.id)
      .sort(
        (first, second) =>
          minutesSince(second.waiting_since, nowMs) -
          minutesSince(first.waiting_since, nowMs)
      );
    const waits = assigned.map(item => minutesSince(item.waiting_since, nowMs));
    return {
      ...agent,
      state: agentState(agent),
      pauseExceeded: isPauseExceeded(agent.pause, nowMs),
      conversations: assigned,
      open: assigned.length,
      waiting: assigned.filter(item => item.waiting_since).length,
      longestWait: Math.max(0, ...waits),
    };
  });
  return cards.sort(
    (first, second) =>
      STATE_ORDER.indexOf(first.state) - STATE_ORDER.indexOf(second.state) ||
      second.open - first.open ||
      first.name.localeCompare(second.name)
  );
};

// One card per queue: who waits, for how long, and who of the team can take them now
export const buildQueueCards = ({ teams, agents, nowMs }) =>
  teams.map(team => {
    const members = agents.filter(agent => team.member_ids.includes(agent.id));
    return {
      ...team,
      members: members.length,
      onlineMembers: members.filter(
        agent => agentState(agent) === AGENT_STATES.ONLINE
      ).length,
      longestWait: minutesSince(team.oldest_waiting_since, nowMs),
      closed: team.own_hours && !team.open_now,
    };
  });

export const countAgentStates = cards =>
  STATE_ORDER.reduce(
    (counts, state) => ({
      ...counts,
      [state]: cards.filter(card => card.state === state).length,
    }),
    {}
  );

export const summarize = ({ conversations, agentCards, nowMs }) => ({
  open: conversations.length,
  inQueue: conversations.filter(item => !item.assignee_id).length,
  longWaits: conversations.filter(
    item => minutesSince(item.waiting_since, nowMs) >= LONG_WAIT_MINUTES
  ).length,
  ...countAgentStates(agentCards),
});

// What needs the supervisor now: pauses past their limit, queues with customers and nobody
// online to take them (while open), and customers waiting too long for a reply
export const buildAlerts = ({ agentCards, queueCards, summary }) => {
  const alerts = [];
  agentCards
    .filter(card => card.pauseExceeded)
    .forEach(card => {
      alerts.push({ key: `pause-${card.id}`, kind: 'pause', name: card.name });
    });
  queueCards
    .filter(queue => queue.waiting && !queue.onlineMembers && !queue.closed)
    .forEach(queue => {
      alerts.push({
        key: `queue-${queue.id}`,
        kind: 'queue',
        name: queue.name,
        count: queue.waiting,
      });
    });
  if (summary.longWaits) {
    alerts.push({ key: 'long-waits', kind: 'wait', count: summary.longWaits });
  }
  return alerts;
};

// Agents tab by team: one section per team with its agents (an agent in two teams shows
// in both) and a last section for agents in none of the listed teams
export const groupCardsByTeam = (cards, teams) => {
  const teamIds = teams.map(team => team.id);
  const sections = teams
    .map(team => ({
      key: `team-${team.id}`,
      team,
      cards: cards.filter(card => card.team_ids.includes(team.id)),
    }))
    .filter(section => section.cards.length);
  const withoutTeam = cards.filter(
    card => !card.team_ids.some(id => teamIds.includes(id))
  );
  if (withoutTeam.length) {
    sections.push({ key: 'no-team', team: null, cards: withoutTeam });
  }
  return sections;
};

// Conversations tab: by agent (or without agent), team and inbox, longest wait first
export const filterConversations = (
  conversations,
  { agentId = null, teamId = null, inboxId = null },
  nowMs = Date.now()
) =>
  conversations
    .filter(item => {
      if (agentId === UNASSIGNED && item.assignee_id) return false;
      if (agentId && agentId !== UNASSIGNED && item.assignee_id !== agentId) {
        return false;
      }
      if (teamId && item.team_id !== teamId) return false;
      return !inboxId || item.inbox_id === inboxId;
    })
    .sort(
      (first, second) =>
        minutesSince(second.waiting_since, nowMs) -
        minutesSince(first.waiting_since, nowMs)
    );

// "45s", "12 min", "1h 05min"
export const formatSeconds = seconds => {
  if (seconds === null || seconds === undefined) return '—';
  if (seconds < 60) return `${Math.round(seconds)}s`;
  const minutes = Math.floor(seconds / 60);
  if (minutes < 60) return `${minutes} min`;
  return `${Math.floor(minutes / 60)}h ${String(minutes % 60).padStart(2, '0')}min`;
};

// "8 min", "2h 10min"
export const formatMinutes = minutes => formatSeconds(minutes * 60);
