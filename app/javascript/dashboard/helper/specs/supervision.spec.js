import {
  UNASSIGNED,
  buildSupervisionFilter,
  summarizeByAgent,
  waitingMinutes,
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
