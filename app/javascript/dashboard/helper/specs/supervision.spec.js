import {
  UNASSIGNED,
  buildSupervisionFilter,
  summarizeByAgent,
  waitingMinutes,
  AGENT_STATES,
  TRANSFER_TARGETS,
  agentState,
  buildAgentRows,
  countAgentStates,
  formatSeconds,
  isPauseExceeded,
  transferFields,
} from '../supervision';

describe('supervision helper', () => {
  it('filters open conversations of an agent, inbox and team', () => {
    expect(
      buildSupervisionFilter({ assigneeId: 7, inboxId: 2, teamId: 3 })
    ).toEqual({
      payload: [
        {
          attribute_key: 'status',
          filter_operator: 'equal_to',
          values: ['open'],
          query_operator: 'and',
        },
        {
          attribute_key: 'assignee_id',
          filter_operator: 'equal_to',
          values: [7],
          query_operator: 'and',
        },
        {
          attribute_key: 'inbox_id',
          filter_operator: 'equal_to',
          values: [2],
          query_operator: 'and',
        },
        {
          attribute_key: 'team_id',
          filter_operator: 'equal_to',
          values: [3],
          query_operator: null,
        },
      ],
    });
  });

  it('filters unassigned conversations', () => {
    const { payload } = buildSupervisionFilter({ assigneeId: UNASSIGNED });

    expect(payload[1]).toEqual({
      attribute_key: 'assignee_id',
      filter_operator: 'is_not_present',
      values: [],
      query_operator: null,
    });
  });

  it('counts waiting minutes only while the customer waits', () => {
    const now = 1_700_000_600_000;
    expect(waitingMinutes({ waiting_since: 1_700_000_000 }, now)).toBe(10);
    expect(waitingMinutes({ waiting_since: 0 }, now)).toBe(0);
  });

  it('counts open conversations per agent', () => {
    const conversations = [
      { meta: { assignee: { id: 1, available_name: 'Ana' } } },
      { meta: { assignee: { id: 2, available_name: 'Bruno' } } },
      { meta: { assignee: { id: 2, available_name: 'Bruno' } } },
      { meta: {} },
    ];

    expect(summarizeByAgent(conversations)).toEqual([
      { id: 2, name: 'Bruno', count: 2 },
      { id: 1, name: 'Ana', count: 1 },
    ]);
  });
});

describe('supervision agents', () => {
  const nowMs = Date.UTC(2026, 11, 10, 12, 0, 0);
  const nowSeconds = nowMs / 1000;
  const agents = [
    { id: 1, name: 'Ana', availability_status: 'online' },
    { id: 2, name: 'Bruno', availability_status: 'offline' },
    { id: 3, name: 'Carla', availability_status: 'online' },
  ];
  const conversations = [
    { id: 10, meta: { assignee: { id: 1 } }, waiting_since: nowSeconds - 600 },
    { id: 11, meta: { assignee: { id: 1 } }, waiting_since: null },
    { id: 12, meta: { assignee: { id: 3 } }, waiting_since: nowSeconds - 120 },
  ];

  it('puts a pause above the presence the agent left on', () => {
    expect(agentState({ availability_status: 'online' }, { id: 1 })).toBe(
      AGENT_STATES.PAUSED
    );
    expect(agentState({ availability_status: 'busy' }, null)).toBe(
      AGENT_STATES.BUSY
    );
    expect(agentState({}, null)).toBe(AGENT_STATES.OFFLINE);
  });

  it('builds one row per agent with load and today numbers, paused first', () => {
    const details = {
      3: {
        pause: {
          id: 9,
          started_at: nowSeconds - 1800,
          max_duration_minutes: 15,
        },
        resolved_today: 4,
        avg_first_response_seconds: 75,
      },
    };

    const rows = buildAgentRows({ agents, conversations, details, nowMs });

    expect(rows.map(row => row.id)).toEqual([3, 1, 2]);
    expect(rows[0]).toMatchObject({
      state: 'paused',
      open: 1,
      waiting: 1,
      longestWait: 2,
      resolvedToday: 4,
      avgFirstResponseSeconds: 75,
    });
    expect(rows[1]).toMatchObject({ open: 2, waiting: 1, longestWait: 10 });
    expect(isPauseExceeded(rows[0].pause, nowMs)).toBe(true);
    expect(countAgentStates(rows)).toEqual({
      paused: 1,
      online: 1,
      busy: 0,
      offline: 1,
    });
  });

  it('describes each transfer target as bulk update fields', () => {
    expect(
      transferFields({ target: TRANSFER_TARGETS.AGENT, agentId: 5 })
    ).toEqual({ assignee_id: 5 });
    expect(
      transferFields({ target: TRANSFER_TARGETS.TEAM, teamId: 2 })
    ).toEqual({ assignee_id: null, team_id: 2 });
    expect(transferFields({ target: TRANSFER_TARGETS.QUEUE })).toEqual({
      assignee_id: null,
    });
  });

  it('formats response times', () => {
    expect(formatSeconds(null)).toBe('—');
    expect(formatSeconds(45)).toBe('45s');
    expect(formatSeconds(720)).toBe('12 min');
    expect(formatSeconds(3900)).toBe('1h 05min');
  });
});
