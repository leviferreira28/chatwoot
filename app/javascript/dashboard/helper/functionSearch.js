// The sidebar search looks for the system's functions (pages and settings), as ZPRO's top
// search does; conversations, contacts and messages keep their own searches
const MAX_RESULTS = 12;

const normalize = text =>
  (text || '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().trim();

// Every menu entry that opens a page, with the path of groups above it ("Configurações ›
// Agentes"). Icons drawn by components are replaced by the nearest plain icon above.
export const flattenMenuItems = (items, parents = [], parentIcon = '') =>
  items.flatMap(item => {
    const icon = typeof item.icon === 'string' ? item.icon : parentIcon;
    const path = [...parents, item.label];
    const own = item.to
      ? [{ key: path.join('›'), path, icon, to: item.to }]
      : [];
    return [...own, ...flattenMenuItems(item.children || [], path, icon)];
  });

// Every word typed must appear somewhere in the path, accents and case aside; entries
// whose own name matches come first
export const searchFunctions = (entries, query) => {
  const words = normalize(query).split(/\s+/).filter(Boolean);
  if (!words.length) return [];
  return entries
    .filter(entry => {
      const text = normalize(entry.path.join(' '));
      return words.every(word => text.includes(word));
    })
    .sort((a, b) => {
      const nameMatches = entry =>
        words.some(word => normalize(entry.path.at(-1)).includes(word)) ? 0 : 1;
      return nameMatches(a) - nameMatches(b) || a.path.length - b.path.length;
    })
    .slice(0, MAX_RESULTS);
};
