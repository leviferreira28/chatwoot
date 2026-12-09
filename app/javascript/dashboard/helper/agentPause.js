export const PAUSE_STATUS_POLL_INTERVAL_MS = 30000;
export const PAUSE_CLOCK_TICK_MS = 1000;
export const MAX_REPORT_RANGE_DAYS = 92;

export const elapsedPauseSeconds = (pause, nowMs = Date.now()) => {
  const endMs = pause.ended_at ? pause.ended_at * 1000 : nowMs;
  return Math.floor((endMs - pause.started_at * 1000) / 1000);
};

export const isPauseOverLimit = (pause, nowMs = Date.now()) => {
  if (!pause.max_duration_minutes) return false;
  return elapsedPauseSeconds(pause, nowMs) > pause.max_duration_minutes * 60;
};

export const summarizePausesByAgent = (pauses, nowMs = Date.now()) => {
  const summaries = new Map();
  pauses.forEach(pause => {
    const summary = summaries.get(pause.user_id) || {
      userId: pause.user_id,
      userName: pause.user_name,
      count: 0,
      totalSeconds: 0,
      exceededCount: 0,
    };
    summary.count += 1;
    summary.totalSeconds += elapsedPauseSeconds(pause, nowMs);
    if (isPauseOverLimit(pause, nowMs)) summary.exceededCount += 1;
    summaries.set(pause.user_id, summary);
  });
  return [...summaries.values()].sort(
    (first, second) => second.totalSeconds - first.totalSeconds
  );
};
