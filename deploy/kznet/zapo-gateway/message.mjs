// Turns a zapo incoming message into the shape KzChat expects, and back from phone
// numbers to WhatsApp addresses. Kept free of I/O so it can be tested on its own.

const MEDIA_KINDS = {
  imageMessage: 'image',
  stickerMessage: 'image',
  videoMessage: 'video',
  audioMessage: 'audio',
  documentMessage: 'file',
};

const PHONE_SERVER = '@s.whatsapp.net';

// "5575999990000:12@s.whatsapp.net" -> "5575999990000"
export const phoneFromJid = jid => {
  if (!jid || !jid.endsWith(PHONE_SERVER)) return null;
  return jid.split('@')[0].split(':')[0];
};

export const jidFromPhone = phone => `${String(phone).replace(/\D/g, '')}${PHONE_SERVER}`;

// Chats addressed by LID carry the phone number as the alternate address
export const chatPhone = key =>
  phoneFromJid(key.remoteJid) || phoneFromJid(key.remoteJidAlt) || null;

// Documents with a caption come wrapped in documentWithCaptionMessage
const unwrap = message =>
  message?.documentWithCaptionMessage?.message ||
  message?.ephemeralMessage?.message ||
  message?.viewOnceMessage?.message ||
  message?.viewOnceMessageV2?.message ||
  message ||
  {};

export const mediaOf = rawMessage => {
  const message = unwrap(rawMessage);
  const key = Object.keys(MEDIA_KINDS).find(name => message[name]);
  if (!key) return null;
  return { key, kind: MEDIA_KINDS[key], content: message[key] };
};

export const textOf = rawMessage => {
  const message = unwrap(rawMessage);
  const media = mediaOf(message);
  return (
    message.conversation ||
    message.extendedTextMessage?.text ||
    media?.content?.caption ||
    null
  );
};

// null for what KzChat does not handle: groups, status, channels and protocol messages
export const describeIncoming = event => {
  const { key } = event;
  if (!key || key.isGroup || key.isBroadcast || key.isNewsletter) return null;
  const phone = chatPhone(key);
  if (!phone) return null;

  const text = textOf(event.message);
  const media = mediaOf(event.message);
  if (!text && !media) return null;

  return {
    id: key.id,
    phone,
    from_me: key.fromMe === true,
    push_name: event.pushName || null,
    text,
    media,
  };
};

export const fileName = (media, id) => {
  const name = media.content?.fileName;
  if (name) return name;
  const extension = (media.content?.mimetype || '').split('/')[1]?.split(';')[0];
  return extension ? `${id}.${extension}` : id;
};

// Text with a button that copies a code (the PIX copy-and-paste), built like Evolution Go
// builds it so it renders on Android, iPhone and WhatsApp Web: the interactive message
// inside documentWithCaptionMessage and a random message secret, which iPhones require.
export const copyButtonMessage = ({ text, label, code, secret, sentAt = Date.now() }) => ({
  documentWithCaptionMessage: {
    message: {
      interactiveMessage: {
        body: { text: String(text || code) },
        nativeFlowMessage: {
          buttons: [
            {
              name: 'cta_copy',
              buttonParamsJson: JSON.stringify({
                display_text: String(label),
                id: `copy_${sentAt}`,
                copy_code: String(code),
              }),
            },
          ],
          messageParamsJson: JSON.stringify({ from: 'api', templateId: sentAt }),
          messageVersion: 1,
        },
      },
    },
  },
  messageContextInfo: { messageSecret: secret },
});
