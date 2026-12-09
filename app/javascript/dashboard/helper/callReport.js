export const MAX_CALL_REPORT_RANGE_DAYS = 92;

export const summarizeCallsByAgent = calls => {
  const summaries = new Map();
  calls.forEach(call => {
    const summary = summaries.get(call.user_id) || {
      userId: call.user_id,
      userName: call.user_name,
      outbound: 0,
      inbound: 0,
      missed: 0,
      totalSeconds: 0,
    };
    summary[call.direction] += 1;
    if (call.status === 'missed') summary.missed += 1;
    summary.totalSeconds += call.duration_seconds;
    summaries.set(call.user_id, summary);
  });
  return [...summaries.values()].sort(
    (first, second) => second.totalSeconds - first.totalSeconds
  );
};
