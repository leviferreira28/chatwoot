// "Mensagem do dia": the same short message for everyone on a given day, cycling through the
// list (DAILY_MESSAGE.MESSAGES, M01 to M40)
export const DAILY_MESSAGE_COUNT = 40;
const MS_PER_DAY = 24 * 60 * 60 * 1000;

export const dailyMessageKey = (date = new Date()) => {
  const localDay = Date.UTC(
    date.getFullYear(),
    date.getMonth(),
    date.getDate()
  );
  const index = Math.floor(localDay / MS_PER_DAY) % DAILY_MESSAGE_COUNT;
  return `M${String(index + 1).padStart(2, '0')}`;
};
