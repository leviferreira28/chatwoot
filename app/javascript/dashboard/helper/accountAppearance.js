export const DEFAULT_PRIMARY_COLOR = '#2781F6';

export const PALETTES = [
  { key: 'BLUE', primary: '#2781F6', sidebarBackground: '', sidebarText: '' },
  {
    key: 'OCEAN',
    primary: '#0E8FA8',
    sidebarBackground: '#0B2A33',
    sidebarText: '#E6F6F9',
  },
  {
    key: 'FOREST',
    primary: '#1F7A4D',
    sidebarBackground: '#0F2A1D',
    sidebarText: '#E7F4EC',
  },
  {
    key: 'SUNSET',
    primary: '#E0632B',
    sidebarBackground: '#2B160D',
    sidebarText: '#FCEFE7',
  },
  {
    key: 'VIOLET',
    primary: '#7C4DDB',
    sidebarBackground: '#1E1436',
    sidebarText: '#F0EAFD',
  },
  {
    key: 'ROSE',
    primary: '#D6336C',
    sidebarBackground: '#2D0F1B',
    sidebarText: '#FCE9F0',
  },
  {
    key: 'GRAPHITE',
    primary: '#3F4A56',
    sidebarBackground: '#1C2128',
    sidebarText: '#E8EBEE',
  },
  {
    key: 'INDIGO',
    primary: '#4353D6',
    sidebarBackground: '#151A3D',
    sidebarText: '#E9EBFC',
  },
  // Soft palettes: light sidebars with gentle colors
  {
    key: 'MINT',
    primary: '#2F9E77',
    sidebarBackground: '#EAF6F1',
    sidebarText: '#1E3A30',
  },
  {
    key: 'SKY',
    primary: '#3B82C4',
    sidebarBackground: '#EAF2FB',
    sidebarText: '#1C3450',
  },
  {
    key: 'LAVENDER',
    primary: '#7C6BC4',
    sidebarBackground: '#F1EEFB',
    sidebarText: '#2E2650',
  },
  {
    key: 'SAND',
    primary: '#C0843D',
    sidebarBackground: '#F7F0E6',
    sidebarText: '#4A3520',
  },
  {
    key: 'CORAL',
    primary: '#E26D5C',
    sidebarBackground: '#FCEEEB',
    sidebarText: '#4D211B',
  },
  {
    key: 'TEAL',
    primary: '#0F9C8E',
    sidebarBackground: '#0D2B29',
    sidebarText: '#E3F5F3',
  },
];

const HEX_COLOR = /^#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i;

// Tailwind colors read "r g b" channels from CSS variables
export const hexToRgbChannels = hex => {
  const match = HEX_COLOR.exec(hex || '');
  if (!match) return null;
  return match
    .slice(1)
    .map(channel => parseInt(channel, 16))
    .join(' ');
};

// Sidebar text shades used by its items, links and icons
const SIDEBAR_TEXT_VARIABLES = ['--slate-10', '--slate-11', '--slate-12'];

// How much of the text color goes into the search box and buttons on a custom
// sidebar, so they stand out a little from it
const SIDEBAR_BUTTON_TEXT_SHARE = 0.12;

const mixChannels = (base, overlay, share) => {
  const baseValues = base.split(' ').map(Number);
  const overlayValues = overlay.split(' ').map(Number);
  return baseValues
    .map((value, index) =>
      Math.round(value + (overlayValues[index] - value) * share)
    )
    .join(' ');
};

const SIDEBAR_HOVER_ALPHA = 0.1;
const SIDEBAR_ACTIVE_ALPHA = 0.16;

export const sidebarStyle = appearance => {
  const style = {};
  const background = hexToRgbChannels(appearance?.sidebar_background);
  const text = hexToRgbChannels(appearance?.sidebar_text);
  if (background) style['--sidebar-background'] = background;
  if (text) {
    SIDEBAR_TEXT_VARIABLES.forEach(variable => {
      style[variable] = text;
    });
  }
  // Hover and the active item use the text color, so they stand out on any background
  // (the default light gray was almost invisible on light green)
  if (background && text) {
    const textRgba = text.split(' ').join(', ');
    style['--alpha-1'] = `${textRgba}, ${SIDEBAR_HOVER_ALPHA}`;
    style['--alpha-2'] = `${textRgba}, ${SIDEBAR_ACTIVE_ALPHA}`;
  }
  // The search box and buttons are white by default, which hides light text
  if (background && text) {
    style['--button-color'] = mixChannels(
      background,
      text,
      SIDEBAR_BUTTON_TEXT_SHARE
    );
  }
  return style;
};
