// From this share of an agent's answers by a reserve model (or failed) on, the card turns red
export const ALERT_RATE = 20;

// The share (0-100) of the answers that needed a reserve model or failed
export const usageRate = row => {
  if (!row || !row.total) return 0;
  return Math.round(((row.reserve + row.failed) * 100) / row.total);
};

// null when every answer came from the main model; 'warn' below ALERT_RATE; 'alert' from it
export const usageLevel = row => {
  if (!row || row.reserve + row.failed === 0) return null;
  return usageRate(row) >= ALERT_RATE ? 'alert' : 'warn';
};
