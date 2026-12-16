import {
  noticeBody,
  shouldShowBrowserNotice,
} from '../internalChatBrowserNotice';

describe('internal chat browser notice', () => {
  it('shows only with the tab in the background and permission given', () => {
    expect(
      shouldShowBrowserNotice({ hidden: true, permission: 'granted' })
    ).toBe(true);
    expect(
      shouldShowBrowserNotice({ hidden: false, permission: 'granted' })
    ).toBe(false);
    expect(
      shouldShowBrowserNotice({ hidden: true, permission: 'default' })
    ).toBe(false);
  });

  it('uses the message text, a clip for attachments, and cuts long texts', () => {
    expect(noticeBody({ content: ' Oi ' })).toBe('Oi');
    expect(noticeBody({ content: '', attachments: [{}] })).toBe('📎');
    expect(noticeBody({ content: 'a'.repeat(200) })).toHaveLength(140);
  });
});
