// "Transferir atendimentos": conversations only move between inboxes of the same WhatsApp
// number (whatsapp_line), to an active inbox that is not just carrying an official one
export const migrationTargets = (inboxes, sourceInboxIds) => {
  const sources = inboxes.filter(inbox => sourceInboxIds.includes(inbox.id));
  const lines = new Set(sources.map(inbox => inbox.whatsapp_line));
  const [line] = lines;
  if (lines.size !== 1 || !line) return [];

  return inboxes.filter(
    inbox =>
      !sourceInboxIds.includes(inbox.id) &&
      inbox.whatsapp_line === line &&
      !inbox.inactive_at &&
      !inbox.hybrid_transport
  );
};
