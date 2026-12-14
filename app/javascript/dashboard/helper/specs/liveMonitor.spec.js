import {
  AGENT_STATES,
  UNASSIGNED,
  buildAgentCards,
  buildAlerts,
  buildQueueCards,
  filterConversations,
  groupCardsByTeam,
  formatMinutes,
  minutesSince,
  summarize,
} from '../liveMonitor';

const NOW = Date.UTC(2026, 11, 13, 15, 0, 0);
const minutesAgo = minutes => NOW / 1000 - minutes * 60;

const agents = [
  {
    id: 1,
    name: 'Ana',
    availability: 'online',
    pause: null,
  },
  {
    id: 2,
    name: 'Bruno',
    availability: 'online',
    pause: {
      id: 9,
      started_at: minutesAgo(40),
      max_duration_minutes: 30,
    },
  },
  { id: 3, name: 'Carla', availability: 'offline', pause: null },
];

const conversations = [
  { id: 10, assignee_id: 1, team_id: 5, inbox_id: 1, waiting_since: null },
  {
    id: 11,
    assignee_id: 1,
    team_id: 5,
    inbox_id: 2,
    waiting_since: minutesAgo(12),
  },
  {
    id: 12,
    assignee_id: null,
    team_id: 6,
    inbox_id: 1,
    waiting_since: minutesAgo(3),
  },
];

const teams = [
  {
    id: 5,
    name: 'Suporte',
    member_ids: [1, 2],
    waiting: 0,
    oldest_waiting_since: null,
    own_hours: false,
    open_now: true,
  },
  {
    id: 6,
    name: 'Comercial',
    member_ids: [3],
    waiting: 1,
    oldest_waiting_since: minutesAgo(3),
    own_hours: false,
    open_now: true,
  },
];

describe('liveMonitor helper', () => {
  it('counts whole minutes since a timestamp', () => {
    expect(minutesSince(minutesAgo(7), NOW)).toBe(7);
    expect(minutesSince(null, NOW)).toBe(0);
  });

  it('builds agent cards, paused first, with their conversations and waits', () => {
    const cards = buildAgentCards({ agents, conversations, nowMs: NOW });

    expect(cards.map(card => card.id)).toEqual([2, 1, 3]);
    expect(cards[0]).toMatchObject({
      state: AGENT_STATES.PAUSED,
      pauseExceeded: true,
    });
    expect(cards[1]).toMatchObject({ open: 2, waiting: 1, longestWait: 12 });
    expect(cards[1].conversations.map(item => item.id)).toEqual([11, 10]);
  });

  it('builds queue cards with online members and the longest wait', () => {
    const queues = buildQueueCards({ teams, agents, nowMs: NOW });

    expect(queues[0]).toMatchObject({ members: 2, onlineMembers: 1 });
    expect(queues[1]).toMatchObject({
      members: 1,
      onlineMembers: 0,
      longestWait: 3,
      closed: false,
    });
  });

  it('raises alerts for long pauses, queues with nobody online and long waits', () => {
    const agentCards = buildAgentCards({ agents, conversations, nowMs: NOW });
    const queueCards = buildQueueCards({ teams, agents, nowMs: NOW });
    const summary = summarize({ conversations, agentCards, nowMs: NOW });

    expect(summary).toMatchObject({
      open: 3,
      inQueue: 1,
      longWaits: 1,
      paused: 1,
      online: 1,
      offline: 1,
    });
    expect(
      buildAlerts({ agentCards, queueCards, summary }).map(alert => alert.key)
    ).toEqual(['pause-2', 'queue-6', 'long-waits']);
  });

  it('does not alert for a closed queue', () => {
    const queueCards = buildQueueCards({
      teams: [{ ...teams[1], own_hours: true, open_now: false }],
      agents,
      nowMs: NOW,
    });

    expect(
      buildAlerts({ agentCards: [], queueCards, summary: { longWaits: 0 } })
    ).toEqual([]);
  });

  it('filters conversations by agent, without agent, team and inbox', () => {
    expect(
      filterConversations(conversations, { agentId: 1 }, NOW).map(
        item => item.id
      )
    ).toEqual([11, 10]);
    expect(
      filterConversations(conversations, { agentId: UNASSIGNED }, NOW).map(
        item => item.id
      )
    ).toEqual([12]);
    expect(
      filterConversations(conversations, { teamId: 5, inboxId: 2 }, NOW).map(
        item => item.id
      )
    ).toEqual([11]);
  });

  it('groups agent cards by team, with the agents of no team last', () => {
    const cards = [
      { id: 1, team_ids: [5, 6] },
      { id: 2, team_ids: [5] },
      { id: 3, team_ids: [] },
    ];

    const sections = groupCardsByTeam(cards, teams);

    expect(
      sections.map(section => [section.key, section.cards.map(card => card.id)])
    ).toEqual([
      ['team-5', [1, 2]],
      ['team-6', [1]],
      ['no-team', [3]],
    ]);
  });

  it('formats minutes', () => {
    expect(formatMinutes(8)).toBe('8 min');
    expect(formatMinutes(130)).toBe('2h 10min');
  });
});
