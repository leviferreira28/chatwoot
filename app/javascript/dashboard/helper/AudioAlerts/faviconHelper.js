// Set when the account uploads its own favicon; the new-message dot then stays off
// because the dot images only exist for the default icon
let customFaviconUrl = null;
// Conversations with unread messages, drawn on the favicon as a red counter
let unreadCount = 0;

const BADGE_CANVAS_SIZE = 64;
const BADGE_RADIUS = 20;
const BADGE_COLOR = '#e5484d';
const MAX_BADGE_COUNT = 99;

const setFavicons = buildHref => {
  document.querySelectorAll('.favicon').forEach(favicon => {
    favicon.href = buildHref(favicon);
  });
};

const defaultFavicon = favicon =>
  `/favicon-${favicon.getAttribute('sizes')}.png`;
const baseFavicon = favicon => customFaviconUrl || defaultFavicon(favicon);

const TITLE_COUNT_PREFIX = /^\(\d+\+?\) /;
// Unread internal chat messages, shown after the conversations count: "(3) 💬2 KzChat"
const CHAT_COUNT_PREFIX = /^💬\d+\+? /;
let internalChatUnread = 0;

export const badgeLabel = count =>
  count > MAX_BADGE_COUNT ? `${MAX_BADGE_COUNT}+` : String(count);

// "(3) KzChat": the tab title with the unread counter in front, plus "💬2" when the
// internal chat has unread messages
export const titleWithCount = (
  title,
  count = unreadCount,
  chatCount = internalChatUnread
) => {
  const base = title
    .replace(TITLE_COUNT_PREFIX, '')
    .replace(CHAT_COUNT_PREFIX, '');
  const chat = chatCount > 0 ? `💬${badgeLabel(chatCount)} ` : '';
  const withChat = `${chat}${base}`;
  return count > 0 ? `(${badgeLabel(count)}) ${withChat}` : withChat;
};

export const setInternalChatUnread = count => {
  internalChatUnread = count;
  document.title = titleWithCount(document.title);
};

const drawCounter = (context, count) => {
  const center = BADGE_CANVAS_SIZE - BADGE_RADIUS;
  context.beginPath();
  context.arc(center, BADGE_RADIUS, BADGE_RADIUS, 0, 2 * Math.PI);
  context.fillStyle = BADGE_COLOR;
  context.fill();
  const label = badgeLabel(count);
  context.fillStyle = '#ffffff';
  context.font = `bold ${label.length > 2 ? 18 : 26}px sans-serif`;
  context.textAlign = 'center';
  context.textBaseline = 'middle';
  context.fillText(label, center, BADGE_RADIUS + 1);
};

// Draws the counter over the favicon; a favicon from another host can't be read back
// from the canvas, so then only the title shows the count
const setCounterFavicon = favicon => {
  const image = new Image();
  image.crossOrigin = 'anonymous';
  image.onload = () => {
    const canvas = document.createElement('canvas');
    canvas.width = BADGE_CANVAS_SIZE;
    canvas.height = BADGE_CANVAS_SIZE;
    const context = canvas.getContext('2d');
    context.drawImage(image, 0, 0, BADGE_CANVAS_SIZE, BADGE_CANVAS_SIZE);
    drawCounter(context, unreadCount);
    try {
      favicon.href = canvas.toDataURL('image/png');
    } catch (error) {
      favicon.href = baseFavicon(favicon);
    }
  };
  // The account's icon without the counter rather than the default one
  image.onerror = () => {
    favicon.href = baseFavicon(favicon);
  };
  image.src = baseFavicon(favicon);
};

// The larger icons of the page (192 and 512 px, used by the browser when it prefers a
// bigger image) show the account's icon too, and go back to their own without one
const setLargeIcons = () => {
  document.querySelectorAll('link[rel~="icon"]:not(.favicon)').forEach(icon => {
    if (!icon.dataset.defaultHref) {
      icon.dataset.defaultHref = icon.getAttribute('href') || '';
    }
    icon.href = customFaviconUrl || icon.dataset.defaultHref;
  });
};

const restoreFavicons = () => {
  setLargeIcons();
  if (unreadCount > 0) {
    document.querySelectorAll('.favicon').forEach(setCounterFavicon);
  } else {
    setFavicons(baseFavicon);
  }
};

export const setCustomFavicon = url => {
  customFaviconUrl = url || null;
  restoreFavicons();
};

export const setUnreadFaviconCount = count => {
  if (count === unreadCount) return;
  unreadCount = count;
  restoreFavicons();
};

export const showBadgeOnFavicon = () => {
  // The counter already tells there is something new
  if (customFaviconUrl || unreadCount > 0) return;
  setFavicons(favicon => `/favicon-badge-${favicon.getAttribute('sizes')}.png`);
};

export const initFaviconSwitcher = () => {
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible') restoreFavicons();
  });
};
