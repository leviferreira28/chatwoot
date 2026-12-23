// Formatting of the "Auditoria" screens
export const AUDIT_SCREENS = [
  'account',
  'agent',
  'team',
  'team_member',
  'team_inbox',
  'inbox',
  'inbox_member',
  'label',
  'canned_response',
  'macro',
  'automation_rule',
  'agent_bot',
  'webhook',
  'pause_reason',
  'holiday',
  'custom_attribute',
  'hubsoft',
  'voip',
  'appearance',
  'transcription',
  'whatsapp_session',
  'conversation',
  'permission_group',
  'assistant',
];

export const AUDIT_ACTIONS = [
  'create',
  'update',
  'destroy',
  'take',
  'transfer',
  'transfer_team',
  'resolve',
  'reopen',
  'hand_to_bot',
  'return_to_queue',
  'accept_timeout',
  'loyalty_mark',
  'loyalty_unmark',
  'message_deleted',
  'assistant_action',
  'pppoe_viewed',
];

// A field value as text: empty as a dash, lists and objects as JSON
export const formatAuditValue = value => {
  if (value === null || value === undefined || value === '') return '—';
  if (typeof value === 'object') return JSON.stringify(value);
  return String(value);
};

// { field: [before, after] } as rows for the expanded entry
export const auditDetailRows = details =>
  Object.entries(details || {}).map(([field, pair]) => {
    const [before, after] = Array.isArray(pair) ? pair : [undefined, pair];
    return {
      field,
      before: formatAuditValue(before),
      after: formatAuditValue(after),
    };
  });

// One line per entry for the CSV: "field: before → after; ..."
export const auditDetailsText = details =>
  auditDetailRows(details)
    .map(row => `${row.field}: ${row.before} → ${row.after}`)
    .join('; ');
