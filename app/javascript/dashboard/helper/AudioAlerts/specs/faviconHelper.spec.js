import { setCustomFavicon } from '../faviconHelper';

describe('faviconHelper', () => {
  beforeEach(() => {
    document.head.innerHTML =
      '<link class="favicon" rel="icon" sizes="32x32" href="/favicon-32x32.png">' +
      '<link rel="icon" sizes="512x512" href="/logo-512.png">';
  });

  it("shows the account's icon on the tab and goes back to the default without it", () => {
    const favicon = document.querySelector('.favicon');
    const largeIcon = document.querySelector('link[sizes="512x512"]');

    setCustomFavicon('/rails/active_storage/blobs/proxy/abc/logo.png');
    expect(favicon.getAttribute('href')).toBe(
      '/rails/active_storage/blobs/proxy/abc/logo.png'
    );
    expect(largeIcon.getAttribute('href')).toBe(
      '/rails/active_storage/blobs/proxy/abc/logo.png'
    );

    setCustomFavicon(null);
    expect(favicon.getAttribute('href')).toBe('/favicon-32x32.png');
    expect(largeIcon.getAttribute('href')).toBe('/logo-512.png');
  });
});
