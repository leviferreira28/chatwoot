export const UNASSIGNED = 'unassigned';
export const LONG_WAIT_MINUTES = 5;

const condition = (attributeKey, filterOperator, values = []) => ({
  attribute_key: attributeKey,
  filter_operator: filterOperator,
  values,
  query_operator: 'and',
});

// Open conversations, narrowed by agent (or unassigned), inbox and team
export const buildSupervisionFilter = ({ assigneeId, inboxId, teamId }) => {
  const conditions = [condition('status', 'equal_to', ['open'])];
  if (assigneeId === UNASSIGNED) {
    conditions.push(condition('assignee_id', 'is_not_present'));
  } else if (assigneeId) {
    conditions.push(condition('assignee_id', 'equal_to', [assigneeId]));
  }
  if (inboxId) conditions.push(condition('inbox_id', 'equal_to', [inboxId]));
  if (teamId) conditions.push(condition('team_id', 'equal_to', [teamId]));
  conditions[conditions.length - 1].query_operator = null;
  return { payload: conditions };
};

// Minutes the customer has been waiting for a reply; 0 when nobody is waiting
export const waitingMinutes = (conversation, nowMs = Date.now()) => {
  if (!conversation.waiting_since) return 0;
  return Math.max(
    0,
    Math.floor((nowMs - conversation.waiting_since * 1000) / 60000)
  );
};

export const summarizeByAgent = conversations => {
  const counts = new Map();
  conversations.forEach(conversation => {
    const assignee = conversation.meta?.assignee;
    if (!assignee) return;
    const entry = counts.get(assignee.id) || {
      id: assignee.id,
      name: assignee.available_name || assignee.name,
      count: 0,
    };
    entry.count += 1;
    counts.set(assignee.id, entry);
  });
  return [...counts.values()].sort(
    (first, second) => second.count - first.count
  );
};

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

// A pause outranks the presence the agent left on (agents often stay "online" in it)
export const agentState = (agent, pause) => {
  if (pause) return AGENT_STATES.PAUSED;
  if (agent.availability_status === AGENT_STATES.ONLINE) {
    return AGENT_STATES.ONLINE;
  }
  if (agent.availability_status === AGENT_STATES.BUSY) return AGENT_STATES.BUSY;
  return AGENT_STATES.OFFLINE;
};

export const pauseMinutes = (pause, nowMs = Date.now()) =>
  Math.max(0, Math.floor((nowMs - pause.started_at * 1000) / 60000));

export const isPauseExceeded = (pause, nowMs = Date.now()) =>
  !!pause?.max_duration_minutes &&
  pauseMinutes(pause, nowMs) > pause.max_duration_minutes;

// One row per agent with presence, pause, today's numbers and the open conversations
// assigned to them; paused agents first, then online, busy and offline, busiest first
export const buildAgentRows = ({
  agents,
  conversations,
  details = {},
  nowMs = Date.now(),
}) => {
  const rows = agents.map(agent => {
    const detail = details[agent.id] || {};
    const assigned = conversations.filter(
      conversation => conversation.meta?.assignee?.id === agent.id
    );
    const waits = assigned.map(conversation =>
      waitingMinutes(conversation, nowMs)
    );
    return {
      id: agent.id,
      name: agent.available_name || agent.name,
      thumbnail: agent.thumbnail,
      state: agentState(agent, detail.pause),
      pause: detail.pause || null,
      open: assigned.length,
      waiting: waits.filter(minutes => minutes > 0).length,
      longestWait: Math.max(0, ...waits),
      resolvedToday: detail.resolved_today || 0,
      avgFirstResponseSeconds: detail.avg_first_response_seconds ?? null,
      lastActivityAt: detail.last_activity_at ?? null,
    };
  });
  return rows.sort(
    (first, second) =>
      STATE_ORDER.indexOf(first.state) - STATE_ORDER.indexOf(second.state) ||
      second.open - first.open ||
      first.name.localeCompare(second.name)
  );
};

export const countAgentStates = rows =>
  STATE_ORDER.reduce(
    (counts, state) => ({
      ...counts,
      [state]: rows.filter(row => row.state === state).length,
    }),
    {}
  );

// "45s", "12 min", "1h 05min"
export const formatSeconds = seconds => {
  if (seconds === null || seconds === undefined) return '—';
  if (seconds < 60) return `${Math.round(seconds)}s`;
  const minutes = Math.floor(seconds / 60);
  if (minutes < 60) return `${minutes} min`;
  return `${Math.floor(minutes / 60)}h ${String(minutes % 60).padStart(2, '0')}min`;
};

export const TRANSFER_TARGETS = Object.freeze({
  AGENT: 'agent',
  TEAM: 'team',
  QUEUE: 'queue',
});

// Fields of the bulk update that moves conversations: to an agent, to a team's queue
// (no agent) or back to the queue of their current team
export const transferFields = ({ target, agentId, teamId }) => {
  if (target === TRANSFER_TARGETS.AGENT) return { assignee_id: agentId };
  if (target === TRANSFER_TARGETS.TEAM) {
    return { assignee_id: null, team_id: teamId };
  }
  return { assignee_id: null };
};
