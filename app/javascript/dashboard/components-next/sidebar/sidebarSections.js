// Sidebar areas: on a computer each is an icon of the menu's rail and opens its items in the
// panel beside it; on a phone they are folding groups with a colored bar. A group may
// split its items under small sub-titles. Items are menu entries by name; an entry not
// placed below goes to the last group, so a new page never disappears from the menu.
export const SIDEBAR_SECTIONS = [
  {
    key: 'MAIN',
    icon: 'i-lucide-house',
    color: 'bg-n-teal-9',
    groups: [{ items: ['Home', 'Painel', 'Novidades'] }],
  },
  {
    key: 'SERVICE',
    icon: 'i-lucide-message-circle',
    color: 'bg-n-blue-9',
    groups: [
      {
        items: [
          'Conversation',
          'Mentions',
          'Closed',
          'Internal Chat',
          'Folders',
          'Appointments',
          'Contacts',
          'Companies',
          'Inbox',
          'Calls',
        ],
      },
    ],
  },
  {
    key: 'MANAGEMENT',
    icon: 'i-lucide-chart-column',
    color: 'bg-n-amber-9',
    groups: [
      { items: ['Supervision', 'Reports', 'Settings Audit Logs', 'Campaigns'] },
    ],
  },
  {
    key: 'MESSAGES',
    icon: 'i-lucide-messages-square',
    color: 'bg-n-violet-9',
    groups: [
      {
        items: [
          'Settings Standard Messages',
          'Settings Canned Responses',
          'Settings Templates',
          'Settings Macros',
        ],
      },
    ],
  },
  {
    key: 'AI',
    icon: 'i-lucide-sparkles',
    color: 'bg-n-iris-9',
    groups: [
      {
        items: [
          'Settings AI Features',
          'Settings AI Agents',
          'Settings Agent Tools',
          'Settings Service Reasons',
          'Settings Knowledge Base',
          'Settings MCP Servers',
          'Settings Credentials',
        ],
      },
      {
        key: 'BOTS',
        items: ['Captain', 'Settings Copilot', 'Settings Agent Bots'],
      },
    ],
  },
  {
    key: 'AUTOMATION',
    icon: 'i-lucide-zap',
    color: 'bg-n-teal-9',
    groups: [{ items: ['Settings Automation', 'Conversation Workflow'] }],
  },
  {
    key: 'ADMIN',
    icon: 'i-lucide-shield',
    color: 'bg-n-ruby-9',
    groups: [
      {
        key: 'TEAM',
        items: [
          'Settings Agents',
          'Settings Teams',
          'Settings Agent Assignment',
          'Settings Pause Reasons',
          'Settings Custom Roles',
        ],
      },
      {
        key: 'OPERATION',
        items: [
          'Settings Channel Sessions',
          'Settings Labels',
          'Settings Custom Attributes',
          'Settings Sla',
        ],
      },
    ],
  },
  {
    key: 'SETUP',
    icon: 'i-lucide-settings',
    color: 'bg-n-slate-9',
    groups: [
      {
        items: [
          'Settings Account Settings',
          'Settings Appearance',
          'Settings Integrations',
          'Settings Data',
          'Settings Security',
          'Settings Billing',
          'Portals',
        ],
      },
    ],
  },
];

export const buildSidebarSections = (items, layout = SIDEBAR_SECTIONS) => {
  const byName = new Map(items.map(item => [item.name, item]));
  const placed = new Set();

  const sections = layout.map(section => ({
    key: section.key,
    icon: section.icon,
    color: section.color,
    groups: section.groups.map(group => ({
      key: group.key || null,
      items: group.items
        .map(name => byName.get(name))
        .filter(Boolean)
        .map(item => {
          placed.add(item.name);
          return item;
        }),
    })),
  }));

  const leftover = items.filter(item => !placed.has(item.name));
  if (leftover.length) {
    sections[sections.length - 1].groups.push({ key: null, items: leftover });
  }

  return sections
    .map(section => ({
      ...section,
      groups: section.groups.filter(group => group.items.length),
    }))
    .filter(section => section.groups.length);
};

// Whether an entry, or anything under it, opens a page the agent may see
export const hasAllowedLink = (item, isAllowed) => {
  if (item.children?.length) {
    return item.children.some(child => hasAllowedLink(child, isAllowed));
  }
  return Boolean(item.to) && isAllowed(item.to);
};

// Pages below an entry count for it only past /app/accounts/:id/<page>, so an entry that
// links to the account's root doesn't claim every page
const MIN_PREFIX_SEGMENTS = 4;

// Whether the current page belongs to an entry or anything under it
export const containsRoute = (item, route, resolvePath) => {
  if (item.activeOn?.includes(route.name)) return true;
  if (item.to) {
    const path = resolvePath(item.to);
    if (route.path === path) return true;
    const deepEnough =
      path.split('/').filter(Boolean).length >= MIN_PREFIX_SEGMENTS;
    if (deepEnough && route.path.startsWith(`${path}/`)) return true;
  }
  return (item.children || []).some(child =>
    containsRoute(child, route, resolvePath)
  );
};
