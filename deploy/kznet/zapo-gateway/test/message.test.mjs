import { test } from 'node:test';
import assert from 'node:assert/strict';
import { describeIncoming, jidFromPhone, phoneFromJid, fileName } from '../message.mjs';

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
  const event = { key: key(), pushName: 'Maria', message: { conversation: 'Oi' } };
  assert.deepEqual(describeIncoming(event), {
    id: 'ABC', phone: '5575999990000', from_me: false, push_name: 'Maria', text: 'Oi', media: null,
  });
});

test('takes the phone from the alternate address of LID chats', () => {
  const event = {
    key: key({ remoteJid: '123456@lid', remoteJidAlt: '5575988887777@s.whatsapp.net' }),
    message: { extendedTextMessage: { text: 'Olá' } },
  };
  assert.equal(describeIncoming(event).phone, '5575988887777');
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
