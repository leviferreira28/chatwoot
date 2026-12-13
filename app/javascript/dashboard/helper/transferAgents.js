// Agents in the transfer dialog: available first, then on a break (busy), then offline,
// each group in name order. Offline and busy agents stay in the list, with a warning.
export const AVAILABILITY_ORDER = ['online', 'busy', 'offline'];

export const availabilityOf = agent =>
  AVAILABILITY_ORDER.includes(agent?.availability_status)
    ? agent.availability_status
    : 'offline';

export const sortAgentsForTransfer = agents =>
  [...agents].sort((first, second) => {
    const byStatus =
      AVAILABILITY_ORDER.indexOf(availabilityOf(first)) -
      AVAILABILITY_ORDER.indexOf(availabilityOf(second));
    return byStatus || (first.name || '').localeCompare(second.name || '');
  });
