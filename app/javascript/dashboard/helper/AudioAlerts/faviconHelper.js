// Set when the account uploads its own favicon; the unread badge then stays off
// because the badge images only exist for the default icon
let customFaviconUrl = null;

const setFavicons = buildHref => {
  document.querySelectorAll('.favicon').forEach(favicon => {
    favicon.href = buildHref(favicon);
  });
};

const defaultFavicon = favicon => `/favicon-${favicon.sizes[[0]]}.png`;

export const setCustomFavicon = url => {
  customFaviconUrl = url || null;
  setFavicons(favicon => customFaviconUrl || defaultFavicon(favicon));
};

export const showBadgeOnFavicon = () => {
  if (customFaviconUrl) return;
  setFavicons(favicon => `/favicon-badge-${favicon.sizes[[0]]}.png`);
};

export const initFaviconSwitcher = () => {
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible') {
      setFavicons(favicon => customFaviconUrl || defaultFavicon(favicon));
    }
  });
};
