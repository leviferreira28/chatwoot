import { test } from 'node:test';
import assert from 'node:assert/strict';
import { copyButtonMessage, describeIncoming, jidFromPhone, phoneFromJid, fileName, outgoingMedia } from '../message.mjs';

const key = overrides => ({
  remoteJid: '5575999990000@s.whatsapp.net',
  id: 'ABC',
  fromMe: false,
  isGroup: false,
  isBroadcast: false,
  isNewsletter: false,
  ...overrides,
});

test('reads a text message from a contact', () => {
  const event = { key: key(), pushName: 'Maria', timestampSeconds: 1766451410, message: { conversation: 'Oi' } };
  assert.deepEqual(describeIncoming(event), {
    id: 'ABC', phone: '5575999990000', from_me: false, push_name: 'Maria', sent_at: 1766451410, text: 'Oi', media: null,
  });
});

test('takes the phone from the alternate address of LID chats', () => {
  const event = {
    key: key({ remoteJid: '123456@lid', remoteJidAlt: '5575988887777@s.whatsapp.net' }),
    message: { extendedTextMessage: { text: 'Olá' } },
  };
  assert.equal(describeIncoming(event).phone, '5575988887777');
});

test('describes a reaction to a message, and its removal', () => {
  const reacted = describeIncoming({
    key: key(), pushName: 'Maria',
    message: { reactionMessage: { text: '👍', key: { id: 'AGENT1' } } },
  });
  assert.deepEqual(reacted.reaction, { emoji: '👍', target_id: 'AGENT1' });
  assert.equal(reacted.text, null);

  const removed = describeIncoming({ key: key(), message: { reactionMessage: { text: '', key: { id: 'AGENT1' } } } });
  assert.deepEqual(removed.reaction, { emoji: '', target_id: 'AGENT1' });
});

test('skips groups and messages without content', () => {
  assert.equal(describeIncoming({ key: key({ isGroup: true }), message: { conversation: 'x' } }), null);
  assert.equal(describeIncoming({ key: key(), message: { protocolMessage: {} } }), null);
});

test('finds media inside a document with caption', () => {
  const event = {
    key: key(),
    message: { documentWithCaptionMessage: { message: { documentMessage: { caption: 'Boleto', mimetype: 'application/pdf' } } } },
  };
  const incoming = describeIncoming(event);
  assert.equal(incoming.text, 'Boleto');
  assert.equal(incoming.media.kind, 'file');
  assert.equal(fileName(incoming.media, 'ABC'), 'ABC.pdf');
});

test('converts between phones and WhatsApp addresses', () => {
  assert.equal(jidFromPhone('+55 75 99999-0000'), '5575999990000@s.whatsapp.net');
  assert.equal(phoneFromJid('5575999990000:12@s.whatsapp.net'), '5575999990000');
});

test('builds a PIX copy button the way the WhatsApp apps render it', () => {
  const secret = Buffer.alloc(32, 1);
  const content = copyButtonMessage({ text: 'Sua fatura', label: 'Copiar código PIX', code: '000201', secret, sentAt: 42 });
  const interactive = content.documentWithCaptionMessage.message.interactiveMessage;
  assert.equal(interactive.body.text, 'Sua fatura');
  assert.deepEqual(interactive.nativeFlowMessage.buttons, [
    { name: 'cta_copy', buttonParamsJson: '{"display_text":"Copiar código PIX","id":"copy_42","copy_code":"000201"}' },
  ]);
  assert.equal(content.messageContextInfo.messageSecret, secret);
});

test('an OGG audio from the dashboard goes out as a voice note the phone can play', () => {
  const bytes = Buffer.from('x');
  const content = outgoingMedia({ type: 'audio', bytes, mimetype: 'audio/ogg', caption: 'ignored' });
  assert.deepEqual(content, { type: 'audio', media: bytes, mimetype: 'audio/ogg; codecs=opus', ptt: true });
});

test('an MP3 stays a regular audio file', () => {
  const content = outgoingMedia({ type: 'audio', bytes: Buffer.from('x'), mimetype: 'audio/mpeg' });
  assert.equal(content.ptt, undefined);
  assert.equal(content.mimetype, 'audio/mpeg');
});

test('documents keep their name and caption', () => {
  const content = outgoingMedia({ type: 'document', bytes: Buffer.from('x'), mimetype: 'application/pdf', caption: 'Boleto', filename: 'b.pdf' });
  assert.equal(content.fileName, 'b.pdf');
  assert.equal(content.caption, 'Boleto');
});

test('a location, also one shared in real time, goes with its coordinates', () => {
  const pin = { key: key(), message: { locationMessage: { degreesLatitude: -11.66, degreesLongitude: -39.01, name: 'Casa' } } };
  assert.deepEqual(describeIncoming(pin).location, { latitude: -11.66, longitude: -39.01, name: 'Casa', address: null });

  const live = { key: key(), message: { liveLocationMessage: { degreesLatitude: -11.7, degreesLongitude: -39.1 } } };
  assert.equal(describeIncoming(live).location.latitude, -11.7);
});
