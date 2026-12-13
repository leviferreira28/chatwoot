// Colors of "Minhas pastas", as the server accepts them (ConversationFolder::COLORS)
export const FOLDER_COLORS = [
  'blue',
  'teal',
  'green',
  'amber',
  'orange',
  'ruby',
  'purple',
  'slate',
];

const COLOR_CLASSES = {
  blue: 'bg-n-blue-9',
  teal: 'bg-n-teal-9',
  green: 'bg-n-grass-9',
  amber: 'bg-n-amber-9',
  orange: 'bg-n-orange-9',
  ruby: 'bg-n-ruby-9',
  purple: 'bg-n-iris-9',
  slate: 'bg-n-slate-9',
};

export const folderColorClass = color =>
  COLOR_CLASSES[color] || COLOR_CLASSES.blue;
