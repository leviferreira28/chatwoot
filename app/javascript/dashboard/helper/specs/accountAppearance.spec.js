import { hexToRgbChannels, sidebarStyle } from '../accountAppearance';

describe('accountAppearance helper', () => {
  it('converts hex colors to rgb channels', () => {
    expect(hexToRgbChannels('#1F7A4D')).toBe('31 122 77');
    expect(hexToRgbChannels('green')).toBeNull();
    expect(hexToRgbChannels(null)).toBeNull();
  });

  it('builds sidebar variables only for colors that are set', () => {
    expect(sidebarStyle({})).toEqual({});
    expect(
      sidebarStyle({ sidebar_background: '#0F2A1D', sidebar_text: '#E7F4EC' })
    ).toEqual({
      '--sidebar-background': '15 42 29',
      '--slate-10': '231 244 236',
      '--slate-11': '231 244 236',
      '--slate-12': '231 244 236',
      '--alpha-1': '231, 244, 236, 0.1',
      '--alpha-2': '231, 244, 236, 0.16',
      '--button-color': '41 66 54',
    });
  });

  it('keeps the default buttons when only the background is set', () => {
    expect(sidebarStyle({ sidebar_background: '#0F2A1D' })).toEqual({
      '--sidebar-background': '15 42 29',
    });
  });
});
