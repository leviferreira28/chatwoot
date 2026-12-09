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
