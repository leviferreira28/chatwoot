// "Agendamentos": groups of the list and the time typed in the form
export const APPOINTMENT_GROUPS = ['LATE', 'TODAY', 'NEXT', 'DONE'];

const startOfDay = date =>
  new Date(date.getFullYear(), date.getMonth(), date.getDate());

export const appointmentGroup = (appointment, now = new Date()) => {
  if (appointment.status === 'done') return 'DONE';
  const due = new Date(appointment.due_at * 1000);
  if (due < now) return 'LATE';
  const tomorrow = startOfDay(now);
  tomorrow.setDate(tomorrow.getDate() + 1);
  return due < tomorrow ? 'TODAY' : 'NEXT';
};

const pad = value => String(value).padStart(2, '0');

// Value of an <input type="datetime-local"> (local time) for a Date
export const toLocalInput = date =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;

// Unix seconds of an <input type="datetime-local"> value, read as local time
export const fromLocalInput = value =>
  value ? Math.floor(new Date(value).getTime() / 1000) : null;

// A sensible default: the next full hour
export const defaultDueDate = (now = new Date()) => {
  const date = new Date(now);
  date.setMinutes(0, 0, 0);
  date.setHours(date.getHours() + 1);
  return date;
};
