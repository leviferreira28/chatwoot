// Per agent: how many conversations they returned with a reason and how many went back
// because they didn't start them in time, most returns first
export const summarizeReturnsByAgent = returns => {
  const byAgent = new Map();
  returns.forEach(item => {
    const row = byAgent.get(item.user_id) || {
      userId: item.user_id,
      userName: item.user_name,
      manual: 0,
      timeout: 0,
    };
    row[item.kind === 'timeout' ? 'timeout' : 'manual'] += 1;
    byAgent.set(item.user_id, row);
  });
  return [...byAgent.values()].sort(
    (a, b) => b.manual + b.timeout - (a.manual + a.timeout)
  );
};
