import { formatDuration, rowsToCsv } from '../reportExport';

describe('reportExport helper', () => {
  it('formats durations as HH:MM:SS', () => {
    expect(formatDuration(0)).toBe('00:00:00');
    expect(formatDuration(3725)).toBe('01:02:05');
  });

  it('builds a CSV with escaped values', () => {
    const csv = rowsToCsv(
      [{ user_name: 'Silva, Ana', reason_name: 'Café' }],
      [
        { header: 'Agent', value: row => row.user_name },
        { header: 'Reason', value: row => row.reason_name },
      ]
    );
    expect(csv).toBe('Agent,Reason\n"Silva, Ana",Café');
  });
});
