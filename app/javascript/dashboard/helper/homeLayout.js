// The home page (Início) blocks KzNet support arranges in Aparência; the backend keeps the
// same keys (AccountAppearanceHomeLayout::HOME_BLOCKS)
export const HOME_BLOCKS = [
  'greeting',
  'announcement',
  'daily_message',
  'main_cards',
  'now',
  'recent',
  'shortcuts',
];

// Saved order first, then any block the layout does not list yet, all visible by default
export const arrangeHomeBlocks = layout => {
  const saved = (layout?.blocks || []).filter(block =>
    HOME_BLOCKS.includes(block.key)
  );
  const savedKeys = saved.map(block => block.key);
  const missing = HOME_BLOCKS.filter(key => !savedKeys.includes(key)).map(
    key => ({ key, visible: true })
  );
  return [...saved, ...missing].map(block => ({
    key: block.key,
    visible: block.visible !== false,
  }));
};

export const visibleHomeBlocks = layout =>
  arrangeHomeBlocks(layout)
    .filter(block => block.visible)
    .map(block => block.key);

// The announcement shows only when turned on and it has something to say
export const activeAnnouncement = layout => {
  const announcement = layout?.announcement;
  if (!announcement?.enabled) return null;
  if (!announcement.title && !announcement.text) return null;
  return announcement;
};

export const moveHomeBlock = (blocks, index, offset) => {
  const target = index + offset;
  if (target < 0 || target >= blocks.length) return blocks;
  const moved = [...blocks];
  [moved[index], moved[target]] = [moved[target], moved[index]];
  return moved;
};
