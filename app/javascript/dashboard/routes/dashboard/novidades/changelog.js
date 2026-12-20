// Entries of the Novidades page; the texts live in novidades.json under
// NOVIDADES.ENTRIES.<key>. kind "fix" lists the entry under the update's Correções; with no
// kind it is a new feature.
export const CHANGELOG_AREAS = [
  'SERVICE',
  'LIST',
  'WHATSAPP',
  'HUBSOFT',
  'PHONE',
  'TEAM',
  'AI',
];

export const CHANGELOG = [
  {
    key: 'AI_TRANSFER_DUPLICATE_FIX',
    area: 'AI',
    date: '2026-12-20',
    kind: 'fix',
  },
  { key: 'AI_PROTOCOL_FIX', area: 'AI', date: '2026-12-20', kind: 'fix' },
  { key: 'AI_PROMPTS_REVIEW', area: 'AI', date: '2026-12-20', kind: 'fix' },
  { key: 'AI_BALLOON_PAUSE', area: 'AI', date: '2026-12-20', kind: 'feature' },
  {
    key: 'AI_REPLY_FORMATTER',
    area: 'AI',
    date: '2026-12-19',
    kind: 'feature',
  },
  {
    key: 'AI_ESCALATION_OUT_OF_OFFICE',
    area: 'AI',
    date: '2026-12-19',
    kind: 'feature',
  },
  {
    key: 'TEAM_HOLIDAY_HOURS',
    area: 'TEAM',
    date: '2026-12-19',
    kind: 'feature',
  },
  {
    key: 'AI_INVOICE_CHOSEN_CUSTOMER',
    area: 'HUBSOFT',
    date: '2026-12-19',
    kind: 'fix',
  },
  {
    key: 'AUTOMATION_TAB_COUNT',
    area: 'LIST',
    date: '2026-12-19',
    kind: 'fix',
  },
  { key: 'AI_AGENT_ENGINE', area: 'AI', date: '2026-12-19', kind: 'feature' },
  {
    key: 'SOUND_MENU_SIDEBAR',
    area: 'TEAM',
    date: '2026-12-19',
    kind: 'feature',
  },
  { key: 'AI_AGENT_CHANNELS', area: 'AI', date: '2026-12-19', kind: 'feature' },
  {
    key: 'AI_AGENT_MODEL_WIZARD',
    area: 'AI',
    date: '2026-12-19',
    kind: 'feature',
  },
  { key: 'AI_AGENT_FILTERS', area: 'AI', date: '2026-12-19', kind: 'feature' },
  { key: 'AI_AGENTS_WIZARD', area: 'AI', date: '2026-12-19', kind: 'feature' },
  {
    key: 'SERVICE_REASON_LABELS',
    area: 'AI',
    date: '2026-12-19',
    kind: 'feature',
  },
  {
    key: 'AI_AGENTS_TEMPLATES',
    area: 'AI',
    date: '2026-12-19',
    kind: 'feature',
  },
  {
    key: 'AI_AGENTS_FALLBACKS',
    area: 'AI',
    date: '2026-12-19',
    kind: 'feature',
  },
  { key: 'AI_AGENTS', area: 'AI', date: '2026-12-19', kind: 'feature' },
  { key: 'GUEST_CHIP_FIX', area: 'TEAM', date: '2026-12-19', kind: 'fix' },
  {
    key: 'ACTIVITY_LANGUAGE_FIX',
    area: 'SERVICE',
    date: '2026-12-19',
    kind: 'fix',
  },
  {
    key: 'AGENT_TOOLS_SECTIONS',
    area: 'AI',
    date: '2026-12-19',
    kind: 'feature',
  },
  { key: 'KNOWLEDGE_AGENTS', area: 'AI', date: '2026-12-19', kind: 'feature' },
  { key: 'SERVICE_REASONS', area: 'AI', date: '2026-12-19', kind: 'feature' },
  {
    key: 'TRANSCRIPTION_PROVIDERS',
    area: 'AI',
    date: '2026-12-18',
    kind: 'feature',
  },
  { key: 'AGENT_TOOLS_TABS', area: 'AI', date: '2026-12-18', kind: 'feature' },
  { key: 'AGENT_TOOLS_SALES', area: 'AI', date: '2026-12-18', kind: 'feature' },
  { key: 'AGENT_TOOLS', area: 'AI', date: '2026-12-18', kind: 'feature' },
  {
    key: 'LOGIN_REDESIGN',
    area: 'SERVICE',
    date: '2026-12-18',
    kind: 'feature',
  },
  { key: 'KZ_ICON_UPLOAD_FIX', area: 'TEAM', date: '2026-12-18', kind: 'fix' },
  { key: 'KZ_PLANS', area: 'TEAM', date: '2026-12-17', kind: 'feature' },
  {
    key: 'LOGIN_APPEARANCE',
    area: 'TEAM',
    date: '2026-12-17',
    kind: 'feature',
  },
  {
    key: 'APPEARANCE_HOME_MASCOT',
    area: 'TEAM',
    date: '2026-12-17',
    kind: 'feature',
  },
  { key: 'SUPPORT_ACCESS', area: 'TEAM', date: '2026-12-17', kind: 'feature' },
  {
    key: 'QR_LOGOUT_RECONNECT',
    area: 'WHATSAPP',
    date: '2026-12-17',
    kind: 'fix',
  },
  {
    key: 'LOGIN_MASCOT_STILL',
    area: 'SERVICE',
    date: '2026-12-17',
    kind: 'fix',
  },
  {
    key: 'INBOX_MIGRATION',
    area: 'WHATSAPP',
    date: '2026-12-17',
    kind: 'feature',
  },
  {
    key: 'INBOX_INACTIVATE',
    area: 'WHATSAPP',
    date: '2026-12-17',
    kind: 'feature',
  },
  { key: 'LOGIN_KZNET', area: 'SERVICE', date: '2026-12-17', kind: 'feature' },
  {
    key: 'WHATSAPP_QR_LOST',
    area: 'WHATSAPP',
    date: '2026-12-17',
    kind: 'feature',
  },
  {
    key: 'TEMPLATE_CREATOR',
    area: 'WHATSAPP',
    date: '2026-12-17',
    kind: 'feature',
  },
  {
    key: 'PROTOCOL_IN_CARD',
    area: 'SERVICE',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'HUBSOFT_NETWORK_TOOLS',
    area: 'HUBSOFT',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'HUBSOFT_PACKAGES',
    area: 'HUBSOFT',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'HUBSOFT_PROMISE_DAYS',
    area: 'HUBSOFT',
    date: '2026-12-16',
    kind: 'feature',
  },
  { key: 'FOLDER_ACTIONS', area: 'LIST', date: '2026-12-16', kind: 'feature' },
  {
    key: 'FIX_ASSISTANT_REASONING',
    area: 'AI',
    date: '2026-12-16',
    kind: 'fix',
  },
  { key: 'ASSISTANT_MASCOT', area: 'AI', date: '2026-12-16', kind: 'feature' },
  { key: 'AI_MENU', area: 'AI', date: '2026-12-16', kind: 'feature' },
  { key: 'GEMINI', area: 'AI', date: '2026-12-16', kind: 'feature' },
  { key: 'FIX_ASSISTANT_ERROR', area: 'AI', date: '2026-12-16', kind: 'fix' },
  { key: 'ASSISTANT', area: 'AI', date: '2026-12-16', kind: 'feature' },
  {
    key: 'KNOWLEDGE_BASE',
    area: 'AI',
    date: '2026-12-16',
    kind: 'feature',
  },
  { key: 'MCP_SERVERS', area: 'AI', date: '2026-12-16', kind: 'feature' },
  {
    key: 'FIX_HUBSOFT_PHONE',
    area: 'HUBSOFT',
    date: '2026-12-16',
    kind: 'fix',
  },
  {
    key: 'HUBSOFT_SUSPENDED',
    area: 'HUBSOFT',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'HUBSOFT_PHONE_SEARCH',
    area: 'HUBSOFT',
    date: '2026-12-16',
    kind: 'feature',
  },
  { key: 'CREDENTIALS', area: 'AI', date: '2026-12-16', kind: 'feature' },
  {
    key: 'NOVIDADES_NOTICE',
    area: 'SERVICE',
    date: '2026-12-16',
    kind: 'feature',
  },
  { key: 'META_REPORT', area: 'WHATSAPP', date: '2026-12-16', kind: 'feature' },
  {
    key: 'FOLDER_CREATE_INLINE',
    area: 'LIST',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'HUBSOFT_ALERTS',
    area: 'HUBSOFT',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'CONTACT_AVATAR_MESSAGES',
    area: 'SERVICE',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'OFFICIAL_NUMBER_CHECK',
    area: 'WHATSAPP',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'INTERNAL_CHAT_BROWSER',
    area: 'TEAM',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'AGENT_PERMISSION_GROUP',
    area: 'TEAM',
    date: '2026-12-16',
    kind: 'feature',
  },
  {
    key: 'FIX_CALLBACK_COUNT',
    area: 'SERVICE',
    date: '2026-12-15',
    kind: 'fix',
  },
  {
    key: 'FIX_CAPTCHA_LOCKOUT',
    area: 'SERVICE',
    date: '2026-12-15',
    kind: 'fix',
  },
  {
    key: 'HCAPTCHA_PAGE',
    area: 'SERVICE',
    date: '2026-12-15',
    kind: 'feature',
  },
  {
    key: 'TOUR_VOICE_OPTIONAL',
    area: 'AI',
    date: '2026-12-15',
    kind: 'feature',
  },
  { key: 'FIX_TOUR_BUTTON', area: 'SERVICE', date: '2026-12-15', kind: 'fix' },
  { key: 'VOICE_TEST', area: 'AI', date: '2026-12-15', kind: 'feature' },
  {
    key: 'INTERNAL_CHAT_TOAST',
    area: 'TEAM',
    date: '2026-12-15',
    kind: 'feature',
  },
  { key: 'GROUP_REPORTS', area: 'TEAM', date: '2026-12-15', kind: 'feature' },
  { key: 'FIX_HELP_TIP_DIALOG', area: 'TEAM', date: '2026-12-15', kind: 'fix' },
  { key: 'LOGO_HOME', area: 'TEAM', date: '2026-12-15', kind: 'feature' },
  { key: 'ELEVENLABS_VOICE', area: 'AI', date: '2026-12-15', kind: 'feature' },
  { key: 'META_APPS', area: 'WHATSAPP', date: '2026-12-15', kind: 'feature' },
  {
    key: 'PERMISSION_GROUPS',
    area: 'TEAM',
    date: '2026-12-15',
    kind: 'feature',
  },
  {
    key: 'WHATSAPP_NUMBER_CHECK',
    area: 'WHATSAPP',
    date: '2026-12-15',
    kind: 'feature',
  },
  { key: 'NOVIDADES_TOUR', area: 'TEAM', date: '2026-12-15', kind: 'feature' },
  {
    key: 'EVOLUTION_REACTIONS',
    area: 'WHATSAPP',
    date: '2026-12-15',
    kind: 'feature',
  },
  {
    key: 'FIX_MONITOR_MARKDOWN',
    area: 'TEAM',
    date: '2026-12-15',
    kind: 'fix',
  },
  { key: 'FIX_STUCK_CACHE', area: 'TEAM', date: '2026-12-14', kind: 'fix' },
  { key: 'EMAILS_PT', area: 'TEAM', date: '2026-12-14', kind: 'fix' },
  { key: 'LOGIN_CAPTCHA', area: 'TEAM', date: '2026-12-14', kind: 'feature' },
  {
    key: 'COLLEAGUE_GUEST',
    area: 'SERVICE',
    date: '2026-12-14',
    kind: 'feature',
  },
  {
    key: 'HUBSOFT_OPEN_TICKETS',
    area: 'HUBSOFT',
    date: '2026-12-14',
    kind: 'feature',
  },
  {
    key: 'PROTOCOL_CLICK_COPY',
    area: 'SERVICE',
    date: '2026-12-14',
    kind: 'feature',
  },
  {
    key: 'TEAM_DISTRIBUTION',
    area: 'TEAM',
    date: '2026-12-14',
    kind: 'feature',
  },
  {
    key: 'FIX_QR_INBOX_HMAC',
    area: 'WHATSAPP',
    date: '2026-12-14',
    kind: 'fix',
  },
  {
    key: 'COLLEAGUE_INVITE',
    area: 'SERVICE',
    date: '2026-12-14',
    kind: 'feature',
  },
  {
    key: 'REACTIONS_IN',
    area: 'WHATSAPP',
    date: '2026-12-14',
    kind: 'feature',
  },
  { key: 'AUDIT_RECORD', area: 'TEAM', date: '2026-12-14', kind: 'feature' },
  { key: 'KZCHAT_NAME', area: 'TEAM', date: '2026-12-14', kind: 'feature' },
  {
    key: 'PROTOCOL_SEND',
    area: 'SERVICE',
    date: '2026-12-14',
    kind: 'feature',
  },
  { key: 'MONITOR_TEAMS', area: 'TEAM', date: '2026-12-14', kind: 'feature' },
  { key: 'S3_GUIDE', area: 'TEAM', date: '2026-12-14', kind: 'feature' },
  { key: 'FIX_TIMES_PT', area: 'LIST', date: '2026-12-14', kind: 'fix' },
  { key: 'FIX_CARD_ICONS', area: 'LIST', date: '2026-12-14', kind: 'fix' },
  {
    key: 'FIX_CONTACT_BUTTON',
    area: 'SERVICE',
    date: '2026-12-14',
    kind: 'fix',
  },
  { key: 'FIX_MOBILE_PANEL', area: 'SERVICE', date: '2026-12-14', kind: 'fix' },
  { key: 'FIX_SIDEBAR_ARROW', area: 'TEAM', date: '2026-12-14', kind: 'fix' },
  { key: 'FIX_TOUR', area: 'TEAM', date: '2026-12-14', kind: 'fix' },
  { key: 'FIX_TAB_COUNTS', area: 'LIST', date: '2026-12-14', kind: 'fix' },
  {
    key: 'FIX_APPOINTMENT_BACK',
    area: 'SERVICE',
    date: '2026-12-14',
    kind: 'fix',
  },
  { key: 'QUEUE_HOURS', area: 'TEAM', date: '2026-12-13', kind: 'feature' },
  {
    key: 'NEW_CONVERSATION_TEAM',
    area: 'SERVICE',
    date: '2026-12-13',
    kind: 'feature',
  },
  {
    key: 'HUBSOFT_IDENTITY',
    area: 'HUBSOFT',
    date: '2026-12-13',
    kind: 'feature',
  },
  {
    key: 'HEADER_ACTIONS',
    area: 'SERVICE',
    date: '2026-12-13',
    kind: 'feature',
  },
  {
    key: 'NOTIFICATION_VOLUME',
    area: 'TEAM',
    date: '2026-12-13',
    kind: 'feature',
  },
  { key: 'COPILOT_AUDIO', area: 'AI', date: '2026-12-13', kind: 'feature' },
  {
    key: 'APPOINTMENT_COLORS',
    area: 'SERVICE',
    date: '2026-12-13',
    kind: 'feature',
  },
  { key: 'FIX_DATES_BR', area: 'SERVICE', date: '2026-12-13', kind: 'fix' },
  { key: 'FIX_DIALOGS_MOBILE', area: 'TEAM', date: '2026-12-13', kind: 'fix' },
  { key: 'FIX_DUPLICATES_55', area: 'TEAM', date: '2026-12-13', kind: 'fix' },
  { key: 'FIX_LABEL_WORD', area: 'SERVICE', date: '2026-12-13', kind: 'fix' },
  { key: 'PAID_INVOICES', area: 'HUBSOFT', date: '2026-12-14' },
  { key: 'LIVE_MONITOR', area: 'TEAM', date: '2026-12-14' },
  { key: 'CUSTOMER_COPY', area: 'HUBSOFT', date: '2026-12-14' },
  { key: 'APPOINTMENTS', area: 'SERVICE', date: '2026-12-13' },
  { key: 'MEDIA_BACKUP_TENANTS', area: 'TEAM', date: '2026-12-13' },
  { key: 'CONTACT_DUPLICATES', area: 'TEAM', date: '2026-12-13' },
  { key: 'KZ_FOLDERS', area: 'SERVICE', date: '2026-12-13' },
  { key: 'PAUSE_OTHER', area: 'TEAM', date: '2026-12-13' },
  { key: 'DAILY_MESSAGE', area: 'TEAM', date: '2026-12-13' },
  { key: 'AUDIT', area: 'TEAM', date: '2026-12-13' },
  { key: 'CUSTOMER_LOYALTY', area: 'SERVICE', date: '2026-12-13' },
  { key: 'START_COUNTDOWN', area: 'SERVICE', date: '2026-12-13' },
  { key: 'DISTRIBUTION_OPA', area: 'TEAM', date: '2026-12-13' },
  { key: 'BOT_ONLY_WITH_BOT', area: 'AI', date: '2026-12-13' },
  { key: 'PIX_ROUTE', area: 'WHATSAPP', date: '2026-12-13' },
  { key: 'ACCEPT_CONVERSATION', area: 'SERVICE', date: '2026-12-13' },
  { key: 'RETURN_WITH_REASON', area: 'SERVICE', date: '2026-12-13' },
  { key: 'DISTRIBUTION_MODES', area: 'TEAM', date: '2026-12-13' },
  { key: 'SIDEBAR_GROUPS', area: 'TEAM', date: '2026-12-12' },
  { key: 'AGENT_CLOSE_MODES', area: 'SERVICE', date: '2026-12-12' },
  { key: 'REACTION_BUBBLE', area: 'WHATSAPP', date: '2026-12-12' },
  { key: 'CONTACT_TRANSPORT', area: 'WHATSAPP', date: '2026-12-12' },
  { key: 'BULK_MESSAGE', area: 'LIST', date: '2026-12-12' },
  { key: 'CALLBACK', area: 'SERVICE', date: '2026-12-12' },
  { key: 'INTERNAL_CHAT_MODERN', area: 'TEAM', date: '2026-12-12' },
  { key: 'GREETING', area: 'SERVICE', date: '2026-12-12' },
  { key: 'STANDARD_MESSAGES', area: 'SERVICE', date: '2026-12-12' },
  { key: 'COMPOSER_MENU', area: 'SERVICE', date: '2026-12-12' },
  { key: 'FUNCTION_SEARCH', area: 'TEAM', date: '2026-12-12' },
  { key: 'AGENT_IMPORT', area: 'TEAM', date: '2026-12-12' },
  { key: 'CHANNELS_MENU', area: 'WHATSAPP', date: '2026-12-12' },
  { key: 'CALL_CHANNELS', area: 'PHONE', date: '2026-12-12' },
  { key: 'HUBSOFT_CLOSED', area: 'HUBSOFT', date: '2026-12-12' },
  { key: 'HUBSOFT_REPORTS', area: 'HUBSOFT', date: '2026-12-12' },
  { key: 'LEAD', area: 'HUBSOFT', date: '2026-12-12' },
  { key: 'AI_HUMAN', area: 'AI', date: '2026-12-12' },
  { key: 'NOVIDADES', area: 'TEAM', date: '2026-12-12' },
  { key: 'CLOSE_OPTIONS', area: 'SERVICE', date: '2026-12-12' },
  { key: 'HEADER_LAYOUT', area: 'SERVICE', date: '2026-12-12' },
  { key: 'WINDOW_TIMER', area: 'SERVICE', date: '2026-12-12' },
  { key: 'QUICK_START', area: 'SERVICE', date: '2026-12-12' },
  { key: 'TAKEN_WARNING', area: 'SERVICE', date: '2026-12-11' },
  { key: 'RECURRENCE', area: 'SERVICE', date: '2026-12-11' },
  { key: 'SEARCH', area: 'SERVICE', date: '2026-12-11' },
  { key: 'TOOLS', area: 'SERVICE', date: '2026-12-10' },
  { key: 'HOLD', area: 'SERVICE', date: '2026-12-10' },
  { key: 'INTERACTIVE_VIEW', area: 'SERVICE', date: '2026-12-11' },
  { key: 'SIGNATURE', area: 'SERVICE', date: '2026-12-10' },
  { key: 'CARD', area: 'LIST', date: '2026-12-12' },
  { key: 'BULK_CLOSE', area: 'LIST', date: '2026-12-12' },
  { key: 'TAB_BADGE', area: 'LIST', date: '2026-12-12' },
  { key: 'QUEUES', area: 'LIST', date: '2026-12-10' },
  { key: 'PIN_STAR', area: 'LIST', date: '2026-12-10' },
  { key: 'HYBRID_CONFIRM', area: 'WHATSAPP', date: '2026-12-12' },
  { key: 'NINTH_DIGIT', area: 'WHATSAPP', date: '2026-12-12' },
  { key: 'HYBRID_OFFICIAL_ONLY', area: 'WHATSAPP', date: '2026-12-12' },
  { key: 'CHANNELS_PAGE', area: 'WHATSAPP', date: '2026-12-11' },
  { key: 'QR_HYBRID', area: 'WHATSAPP', date: '2026-12-09' },
  { key: 'TRANSCRIPTION', area: 'WHATSAPP', date: '2026-12-10' },
  { key: 'HUBSOFT_ALERTS', area: 'HUBSOFT', date: '2026-12-12' },
  { key: 'HUBSOFT_ACCOUNTS', area: 'HUBSOFT', date: '2026-12-11' },
  { key: 'HUBSOFT_ACTIONS', area: 'HUBSOFT', date: '2026-12-11' },
  { key: 'TICKET_SUMMARY', area: 'HUBSOFT', date: '2026-12-11' },
  { key: 'HUBSOFT_PANEL', area: 'HUBSOFT', date: '2026-12-09' },
  { key: 'CALL_ROUTE', area: 'PHONE', date: '2026-12-11' },
  { key: 'PHONE_SHORTCUT', area: 'PHONE', date: '2026-12-11' },
  { key: 'SOFTPHONE', area: 'PHONE', date: '2026-12-10' },
  { key: 'MOBILE', area: 'TEAM', date: '2026-12-12' },
  { key: 'HOLIDAYS', area: 'TEAM', date: '2026-12-11' },
  { key: 'AGENT_PHOTO', area: 'TEAM', date: '2026-12-11' },
  { key: 'HELP', area: 'TEAM', date: '2026-12-11' },
  { key: 'HOME_PANEL', area: 'TEAM', date: '2026-12-10' },
  { key: 'SUPERVISION', area: 'TEAM', date: '2026-12-10' },
  { key: 'PAUSE_SOUND', area: 'TEAM', date: '2026-12-10' },
  { key: 'INTERNAL_CHAT', area: 'TEAM', date: '2026-12-09' },
  { key: 'COPILOT', area: 'AI', date: '2026-12-10' },
];

export const latestChangelogDate = entries =>
  entries.reduce(
    (latest, entry) => (entry.date > latest ? entry.date : latest),
    ''
  );

// What the agent saw last: the newest date and the entries of that date, as entries are
// often added on a day the agent already opened the page. An older setting held only the
// date (a string); its same-day entries then count as new once.
export const seenMarker = entries => {
  const date = latestChangelogDate(entries);
  return {
    date,
    keys: entries.filter(entry => entry.date === date).map(entry => entry.key),
  };
};

const normalizeSeen = seen =>
  typeof seen === 'string' ? { date: seen, keys: [] } : seen || {};

// Entries since the last visit are new; on the first visit nothing is marked
export const isNewEntry = (entry, lastSeen) => {
  const seen = normalizeSeen(lastSeen);
  if (!seen.date) return false;
  if (entry.date > seen.date) return true;
  return entry.date === seen.date && !(seen.keys || []).includes(entry.key);
};

export const newEntries = (entries, lastSeen) =>
  entries.filter(entry => isNewEntry(entry, lastSeen));

export const CHANGELOG_KINDS = Object.freeze({
  FEATURE: 'feature',
  FIX: 'fix',
});

// One group per update (date), newest first, with its new features and its fixes
export const groupByUpdate = entries => {
  const dates = [...new Set(entries.map(entry => entry.date))].sort((a, b) =>
    b.localeCompare(a)
  );
  return dates.map(date => {
    const sameDay = entries.filter(entry => entry.date === date);
    return {
      date,
      features: sameDay.filter(entry => entry.kind !== CHANGELOG_KINDS.FIX),
      fixes: sameDay.filter(entry => entry.kind === CHANGELOG_KINDS.FIX),
    };
  });
};
