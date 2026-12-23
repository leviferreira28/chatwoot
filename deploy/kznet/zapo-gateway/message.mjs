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

// A reaction: the emoji (empty when it was removed) and the id of the message it targets
export const reactionOf = rawMessage => {
  const reaction = unwrap(rawMessage).reactionMessage;
  if (!reaction?.key?.id) return null;
  return { emoji: reaction.text || '', target_id: reaction.key.id };
};

// A location the customer sent: the current one or, shared in real time, its first point
export const locationOf = rawMessage => {
  const message = unwrap(rawMessage);
  const location = message.locationMessage || message.liveLocationMessage;
  if (location?.degreesLatitude == null || location?.degreesLongitude == null) return null;
  return {
    latitude: Number(location.degreesLatitude),
    longitude: Number(location.degreesLongitude),
    name: location.name || null,
    address: location.address || null,
  };
};

// null for what KzChat does not handle: groups, status, channels and protocol messages
export const describeIncoming = event => {
  const { key } = event;
  if (!key || key.isGroup || key.isBroadcast || key.isNewsletter) return null;
  const phone = chatPhone(key);
  if (!phone) return null;

  const text = textOf(event.message);
  const media = mediaOf(event.message);
  const reaction = reactionOf(event.message);
  const location = locationOf(event.message);
  if (!text && !media && !reaction && !location) return null;

  return {
    id: key.id,
    phone,
    from_me: key.fromMe === true,
    push_name: event.pushName || null,
    // When WhatsApp says it was sent (seconds): KzChat skips old ones a reconnect delivers
    sent_at: event.timestampSeconds ?? null,
    text,
    media,
    ...(reaction && { reaction }),
    ...(location && { location }),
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

// What WhatsApp on the phone plays as a voice note: OGG with the Opus codec, flagged as ptt.
// The dashboard records that format. Sent as plain "audio/ogg" without the flag, the phone
// receives nothing (WhatsApp Web may still show it).
const VOICE_NOTE_MIMETYPE = 'audio/ogg; codecs=opus';
const VOICE_NOTE_SOURCES = ['audio/ogg', 'audio/opus'];

// Message content for a file KzChat sends: type is image, video, audio or document
export const outgoingMedia = ({ type, bytes, mimetype, caption, filename }) => {
  const content = { type, media: bytes, mimetype };
  if (type === 'audio' && VOICE_NOTE_SOURCES.includes(mimetype)) {
    content.mimetype = VOICE_NOTE_MIMETYPE;
    content.ptt = true;
  }
  if (caption && type !== 'audio') content.caption = caption;
  if (type === 'document') content.fileName = filename || 'arquivo';
  return content;
};
