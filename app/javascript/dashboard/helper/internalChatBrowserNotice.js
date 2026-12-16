// Internal chat messages as a system notification while the KzChat tab is in the
// background; the balloon under the Chat button covers the tab in view

const NOTICE_ICON = '/favicon-96x96.png';
const BODY_MAX_LENGTH = 140;

const supported = () =>
  typeof window !== 'undefined' && 'Notification' in window;

// Asked on a click on the Chat button, as browsers only ask after a gesture
export const askInternalChatNoticePermission = () => {
  if (!supported() || Notification.permission !== 'default') return;
  Notification.requestPermission().catch(() => {});
};

export const shouldShowBrowserNotice = ({ hidden, permission }) =>
  hidden && permission === 'granted';

export const noticeBody = message => {
  const text =
    message.content?.trim() || (message.attachments?.length ? '📎' : '');
  return text.length > BODY_MAX_LENGTH
    ? `${text.slice(0, BODY_MAX_LENGTH - 1)}…`
    : text;
};

export const showInternalChatNotice = ({ title, message, onOpen }) => {
  if (!supported()) return;
  if (
    !shouldShowBrowserNotice({
      hidden: document.hidden,
      permission: Notification.permission,
    })
  ) {
    return;
  }
  const notice = new Notification(title, {
    body: noticeBody(message),
    icon: NOTICE_ICON,
    // One notification per room: a new message replaces the last one
    tag: `kz-internal-chat-${message.room_id}`,
  });
  notice.onclick = () => {
    window.focus();
    onOpen();
    notice.close();
  };
};
