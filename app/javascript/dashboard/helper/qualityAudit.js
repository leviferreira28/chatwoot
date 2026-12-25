// The quality audit's classes, as the system works them out from the score
export const AUDIT_CLASSES = ['Excelente', 'Bom', 'Regular', 'Critico'];

const THRESHOLDS = [
  [90, 'Excelente'],
  [70, 'Bom'],
  [50, 'Regular'],
];

export const classOf = score => {
  if (score === null || score === undefined) return null;
  const found = THRESHOLDS.find(([minimum]) => score >= minimum);
  return found ? found[1] : 'Critico';
};

// Text color of a class (or of a score's class)
export const CLASS_TEXT = {
  Excelente: 'text-n-teal-11',
  Bom: 'text-n-blue-11',
  Regular: 'text-n-amber-11',
  Critico: 'text-n-ruby-11',
};

export const CLASS_BAR = {
  Excelente: 'bg-n-teal-9',
  Bom: 'bg-n-blue-9',
  Regular: 'bg-n-amber-9',
  Critico: 'bg-n-ruby-9',
};

export const scoreText = score =>
  CLASS_TEXT[classOf(score)] || 'text-n-slate-11';

// "2026-11-01" -> "11/2026"
export const monthLabel = date => {
  const [year, month] = String(date).split('-');
  return `${month}/${year}`;
};

// Months that can be audited by hand: the 12 before the current one, newest first ("2026-11")
export const pastMonths = (today = new Date(), count = 12) =>
  Array.from({ length: count }, (_, index) => {
    const date = new Date(today.getFullYear(), today.getMonth() - index - 1, 1);
    return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`;
  });

// Share of each class in the distribution, for the stacked bar
export const distributionParts = distribution => {
  const total = AUDIT_CLASSES.reduce(
    (sum, name) => sum + (distribution?.[name] || 0),
    0
  );
  return AUDIT_CLASSES.map(name => ({
    name,
    count: distribution?.[name] || 0,
    percent: total
      ? Math.round(((distribution?.[name] || 0) / total) * 100)
      : 0,
  }));
};
