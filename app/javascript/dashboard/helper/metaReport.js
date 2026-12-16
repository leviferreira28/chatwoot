// Numbers of "Relatórios › Meta"

export const officialTotal = official =>
  Object.values(official || {}).reduce((sum, total) => sum + total, 0);

// Share of the messages that left through the linked session, 0-100
export const linkedShare = (linked, official) => {
  const total = linked + officialTotal(official);
  return total ? Math.round((linked / total) * 100) : 0;
};

// Meta's rates have four decimals (US$ 0,0068); totals two
export const formatUsd = (value, decimals = 2) =>
  new Intl.NumberFormat('pt-BR', {
    style: 'currency',
    currency: 'USD',
    minimumFractionDigits: 2,
    maximumFractionDigits: decimals,
  }).format(value || 0);

// Bar widths of each day, relative to the busiest one
export const dailyBars = daily => {
  const peak = Math.max(1, ...daily.map(day => day.linked + day.official));
  return daily.map(day => ({
    ...day,
    linkedPercent: (day.linked / peak) * 100,
    officialPercent: (day.official / peak) * 100,
  }));
};
