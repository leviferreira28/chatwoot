const pad = value => String(value).padStart(2, '0');

export const formatDuration = totalSeconds => {
  const seconds = Math.max(0, Math.floor(totalSeconds));
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  return `${pad(hours)}:${pad(minutes)}:${pad(seconds % 60)}`;
};

const escapeCsvValue = value => {
  const text = value === null || value === undefined ? '' : String(value);
  return /[",\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
};

// columns: [{ header, value: row => cellValue }]
export const rowsToCsv = (rows, columns) => {
  const headerRow = columns.map(column => escapeCsvValue(column.header));
  const dataRows = rows.map(row =>
    columns.map(column => escapeCsvValue(column.value(row))).join(',')
  );
  return [headerRow.join(','), ...dataRows].join('\n');
};
