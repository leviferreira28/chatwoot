// KzChat gateway for zapo-js: one WhatsApp Web session per instance, managed over HTTP
// with the server key and reporting messages and connection changes to each instance's
// webhook. Sessions live in postgres (zapo's store plus a small instance table) and are
// resumed when the gateway starts.
import http from 'node:http';
import { randomBytes, randomUUID, timingSafeEqual } from 'node:crypto';
import pg from 'pg';
import QRCode from 'qrcode';
import { createStore, downloadMediaMessage, WaClient } from 'zapo-js';
import { createPostgresStore } from '@zapo-js/store-postgres';
import { copyButtonMessage, describeIncoming, fileName, jidFromPhone, outgoingMedia, phoneFromJid } from './message.mjs';

const PORT = Number(process.env.PORT || 8080);
const API_KEY = process.env.API_KEY;
const DATABASE_URL = process.env.DATABASE_URL;
const TABLE_PREFIX = 'zapo_';
const MAX_BODY_BYTES = 1024 * 1024;
const MAX_MEDIA_BYTES = 64 * 1024 * 1024;
const WEBHOOK_TIMEOUT_MS = 15000;
const RECONNECT_DELAYS_MS = [2000, 5000, 15000, 30000];
const PAIRING_READY_TIMEOUT_MS = 20000;
// How long a logout waits for WhatsApp to close the session it removed
const LOGOUT_WAIT_MS = 10000;

if (!API_KEY || !DATABASE_URL) {
  console.error('API_KEY and DATABASE_URL are required');
  process.exit(1);
}

const pool = new pg.Pool({ connectionString: DATABASE_URL });
const pgStore = createPostgresStore({ pool, tablePrefix: TABLE_PREFIX });
const store = createStore({
  backends: { pg: pgStore },
  providers: {
    auth: 'pg',
    signal: 'pg',
    preKey: 'pg',
    session: 'pg',
    identity: 'pg',
    senderKey: 'pg',
    appState: 'pg',
    privacyToken: 'pg',
    messages: 'none',
    threads: 'none',
    contacts: 'none',
  },
});

// id -> { client, status: 'connecting'|'qr'|'open'|'logged_out', qr, phone, attempt, cleanup, pairingReady }
const sessions = new Map();

const log = (message, extra = {}) => {
  console.log(JSON.stringify({ at: new Date().toISOString(), message, ...extra }));
};

// ---------- instance table ----------

const migrate = async () => {
  await pool.query(`create table if not exists ${TABLE_PREFIX}gateway_instances (
    id text primary key,
    name text not null,
    webhook_url text,
    created_at timestamptz not null default now()
  )`);
  // A paused instance keeps its keys but stays off, also after a restart, until resumed
  await pool.query(`alter table ${TABLE_PREFIX}gateway_instances add column if not exists paused boolean not null default false`);
};

const findInstance = async id => {
  const { rows } = await pool.query(`select * from ${TABLE_PREFIX}gateway_instances where id = $1`, [id]);
  return rows[0] || null;
};

// ---------- webhook ----------

// KzChat may be restarting (a deploy): an undelivered event is tried again a few times
const WEBHOOK_RETRY_DELAYS_MS = [5000, 15000, 45000];

const notify = async (id, event, data = {}, attempt = 0) => {
  const instance = await findInstance(id);
  if (!instance?.webhook_url) return;
  let delivered = false;
  try {
    const response = await fetch(instance.webhook_url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ event, instance: id, data }),
      signal: AbortSignal.timeout(WEBHOOK_TIMEOUT_MS),
    });
    delivered = response.ok;
    if (!delivered) log('webhook refused', { id, event, status: response.status, attempt });
  } catch (error) {
    log('webhook failed', { id, event, error: error.message, attempt });
  }
  if (!delivered && attempt < WEBHOOK_RETRY_DELAYS_MS.length) {
    setTimeout(() => notify(id, event, data, attempt + 1), WEBHOOK_RETRY_DELAYS_MS[attempt]);
  }
};

const streamToBase64 = async stream => {
  const chunks = [];
  let size = 0;
  for await (const chunk of stream) {
    size += chunk.length;
    if (size > MAX_MEDIA_BYTES) {
      stream.destroy();
      return null;
    }
    chunks.push(chunk);
  }
  return Buffer.concat(chunks).toString('base64');
};

const incomingPayload = async event => {
  const incoming = describeIncoming(event);
  if (!incoming) return null;
  const { media, ...message } = incoming;
  if (!media) return { ...message, media: null };

  let base64 = null;
  try {
    base64 = await streamToBase64(await downloadMediaMessage(event, { maxBytes: MAX_MEDIA_BYTES }));
  } catch (error) {
    log('media download failed', { id: incoming.id, error: error.message });
  }
  return {
    ...message,
    media: base64 && {
      file_type: media.kind,
      base64,
      mime_type: (media.content?.mimetype || 'application/octet-stream').split(';')[0],
      filename: fileName(media, incoming.id),
    },
  };
};

// ---------- sessions ----------

const ownPhone = client => phoneFromJid(client.getCredentials()?.meJid);

const scheduleReconnect = (id, session) => {
  const delay = RECONNECT_DELAYS_MS[Math.min(session.attempt, RECONNECT_DELAYS_MS.length - 1)];
  session.attempt += 1;
  session.status = 'connecting';
  setTimeout(() => {
    if (sessions.get(id) !== session) return;
    session.client.connect().catch(error => {
      log('reconnect failed', { id, error: error.message });
      scheduleReconnect(id, session);
    });
  }, delay);
};

const startSession = async id => {
  if (sessions.has(id)) return sessions.get(id);

  const client = new WaClient({ store, sessionId: id });
  const session = { client, status: 'connecting', qr: null, phone: null, attempt: 0 };
  session.cleanup = pgStore.startCleanup(id);
  sessions.set(id, session);

  client.on('auth_qr', async ({ qr }) => {
    session.status = 'qr';
    session.pairingReady = true;
    session.qr = await QRCode.toDataURL(qr, { margin: 1, width: 300 });
  });

  client.on('auth_pairing_required', () => {
    session.pairingReady = true;
  });

  client.on('connection', event => {
    // A stopped session (logout, pause) must not report over the one that replaced it
    if (sessions.get(id) !== session) return;
    if (event.status === 'open') {
      session.status = 'open';
      session.pairingReady = false;
      session.qr = null;
      session.attempt = 0;
      session.phone = ownPhone(client);
      notify(id, 'connected', { phone: session.phone });
      return;
    }
    if (event.isLogout) {
      session.status = 'logged_out';
      session.qr = null;
      session.phone = null;
      notify(id, 'disconnected');
      return;
    }
    log('session closed, reconnecting', { id, reason: event.reason });
    scheduleReconnect(id, session);
  });

  // "Delete for everyone": the chat marks the message as deleted
  client.on('message_protocol', event => {
    const { protocolMessage } = event;
    const revoked = protocolMessage?.type === 0 || protocolMessage?.type === 'REVOKE';
    if (revoked && protocolMessage.key?.id) notify(id, 'revoked', { id: protocolMessage.key.id });
  });

  client.on('message', async event => {
    const payload = await incomingPayload(event);
    if (payload) await notify(id, 'message', payload);
  });

  client.connect().catch(error => {
    log('connect failed', { id, error: error.message });
    scheduleReconnect(id, session);
  });
  return session;
};

const stopSession = async id => {
  const session = sessions.get(id);
  if (!session) return;
  sessions.delete(id);
  session.cleanup?.stop();
  await session.client.disconnect().catch(() => undefined);
};

// zapo answers a send after WhatsApp's server <ack>; an ack carrying an error means the server
// refused the message, so the send fails (KzChat then uses the official API) instead of
// reporting an id of a message that never went out
const sentId = result => {
  if (result?.ack?.error) {
    throw Object.assign(new Error(`WhatsApp refused the message (ack error ${result.ack.error})`), { status: 502 });
  }
  return { id: result.id };
};

const requireOpenSession = id => {
  const session = sessions.get(id);
  if (!session || session.status !== 'open') {
    const error = new Error('Connection Closed: the WhatsApp session is not connected');
    error.status = 409;
    throw error;
  }
  return session;
};

// Removes every key of a session from zapo's tables (rows of that session_id), and drops the
// store's cached bundle, so the next connect asks for a new QR code
const wipeStoredSession = async id => {
  const { rows } = await pool.query(
    `select table_name from information_schema.columns
     where table_schema = current_schema() and column_name = 'session_id' and table_name like $1`,
    [`${TABLE_PREFIX}%`]
  );
  for (const { table_name: table } of rows) {
    await pool.query(`delete from "${table}" where session_id = $1`, [id]);
  }
  await store.session(id).destroy();
  log('session keys wiped', { id });
};

const waitUntil = async (condition, timeoutMs) => {
  const deadline = Date.now() + timeoutMs;
  while (!condition() && Date.now() < deadline) {
    await new Promise(resolve => setTimeout(resolve, 200));
  }
};

// "Desconectar": asks WhatsApp to remove the device, gives it a moment to close the session,
// then stops it and wipes its keys here too. The session's own logout handling runs after
// that close and may be cut short by the stop; without the wipe a later connect would
// resume a device WhatsApp already removed, and drop seconds after showing connected.
const logoutSession = async id => {
  const session = sessions.get(id);
  if (session?.status === 'open') {
    await session.client.logout().catch(error => log('logout request failed', { id, error: error.message }));
    await waitUntil(() => session.status === 'logged_out', LOGOUT_WAIT_MS);
  }
  await stopSession(id);
  await wipeStoredSession(id);
};

// The pairing screen is ready once WhatsApp offers a QR code or asks for pairing
const waitForPairing = async session => {
  const deadline = Date.now() + PAIRING_READY_TIMEOUT_MS;
  while (!session.pairingReady) {
    if (session.status === 'open') throw Object.assign(new Error('WhatsApp is already connected'), { status: 409 });
    if (Date.now() > deadline) throw Object.assign(new Error('WhatsApp did not offer pairing yet, try again'), { status: 409 });
    await new Promise(resolve => setTimeout(resolve, 500));
  }
};

// A reply to a message: { id, from_me } of the quoted one
const quoteOption = (number, quoted) =>
  quoted?.id ? { quote: { key: { id: String(quoted.id), remoteJid: jidFromPhone(number), fromMe: quoted.from_me === true } } } : {};

// ---------- media to send ----------

const SEND_TYPES = { image: 'image', video: 'video', audio: 'audio', file: 'document' };

const downloadToSend = async url => {
  const response = await fetch(url, { signal: AbortSignal.timeout(60000) });
  if (!response.ok) throw Object.assign(new Error(`could not download the file (${response.status})`), { status: 422 });
  const bytes = Buffer.from(await response.arrayBuffer());
  if (bytes.length > MAX_MEDIA_BYTES) throw Object.assign(new Error('file too large'), { status: 422 });
  const mimetype = (response.headers.get('content-type') || 'application/octet-stream').split(';')[0];
  return { bytes, mimetype };
};

// ---------- http ----------

const sameKey = given => {
  const expected = Buffer.from(API_KEY);
  const actual = Buffer.from(String(given || ''));
  return actual.length === expected.length && timingSafeEqual(actual, expected);
};

const readJson = request =>
  new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    request.on('data', chunk => {
      size += chunk.length;
      if (size > MAX_BODY_BYTES) {
        reject(Object.assign(new Error('body too large'), { status: 413 }));
        request.destroy();
        return;
      }
      chunks.push(chunk);
    });
    request.on('end', () => {
      if (!chunks.length) return resolve({});
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      } catch {
        reject(Object.assign(new Error('invalid JSON'), { status: 400 }));
      }
    });
    request.on('error', reject);
  });

const send = (response, status, body) => {
  response.writeHead(status, { 'Content-Type': 'application/json' });
  response.end(JSON.stringify(body));
};

const routes = [
  ['GET', /^\/health$/, async () => ({ ok: true }), { public: true }],

  ['GET', /^\/instances$/, async () => {
    const { rows } = await pool.query(`select id, name from ${TABLE_PREFIX}gateway_instances order by created_at`);
    return { instances: rows.map(row => ({ ...row, status: sessions.get(row.id)?.status || 'stopped' })) };
  }],

  ['POST', /^\/instances$/, async ({ body }) => {
    const id = randomUUID();
    await pool.query(`insert into ${TABLE_PREFIX}gateway_instances (id, name) values ($1, $2)`, [id, String(body.name || id)]);
    return { id };
  }],

  ['DELETE', /^\/instances\/([\w-]+)$/, async ({ params: [id] }) => {
    await logoutSession(id);
    await pool.query(`delete from ${TABLE_PREFIX}gateway_instances where id = $1`, [id]);
    return { ok: true };
  }],

  ['POST', /^\/instances\/([\w-]+)\/connect$/, async ({ params: [id], body }) => {
    if (!(await findInstance(id))) throw Object.assign(new Error('instance not found'), { status: 404 });
    await pool.query(`update ${TABLE_PREFIX}gateway_instances set webhook_url = $2, paused = false where id = $1`, [id, body.webhook_url || null]);
    const current = sessions.get(id);
    if (current?.status === 'logged_out') await stopSession(id);
    await startSession(id);
    return { ok: true };
  }],

  ['GET', /^\/instances\/([\w-]+)\/state$/, async ({ params: [id] }) => {
    const session = sessions.get(id);
    if (!session) return { status: 'stopped', qr: null, phone: null };
    return { status: session.status, qr: session.qr, phone: session.phone };
  }],

  // Pause: closes the connection but keeps the session keys, so resuming needs no QR code
  ['POST', /^\/instances\/([\w-]+)\/pause$/, async ({ params: [id] }) => {
    if (!(await findInstance(id))) throw Object.assign(new Error('instance not found'), { status: 404 });
    await pool.query(`update ${TABLE_PREFIX}gateway_instances set paused = true where id = $1`, [id]);
    await stopSession(id);
    return { ok: true };
  }],

  ['POST', /^\/instances\/([\w-]+)\/resume$/, async ({ params: [id] }) => {
    if (!(await findInstance(id))) throw Object.assign(new Error('instance not found'), { status: 404 });
    await pool.query(`update ${TABLE_PREFIX}gateway_instances set paused = false where id = $1`, [id]);
    await startSession(id);
    return { ok: true };
  }],

  ['POST', /^\/instances\/([\w-]+)\/logout$/, async ({ params: [id] }) => {
    await logoutSession(id);
    return { ok: true };
  }],

  ['POST', /^\/instances\/([\w-]+)\/send\/text$/, async ({ params: [id], body }) => {
    const session = requireOpenSession(id);
    const result = await session.client.message.send(
      jidFromPhone(body.number),
      { type: 'text', text: String(body.text || '') },
      quoteOption(body.number, body.quoted)
    );
    return sentId(result);
  }],

  ['POST', /^\/instances\/([\w-]+)\/send\/media$/, async ({ params: [id], body }) => {
    const session = requireOpenSession(id);
    const { bytes, mimetype } = await downloadToSend(body.url);
    const type = SEND_TYPES[body.file_type] || 'document';
    const content = outgoingMedia({ type, bytes, mimetype, caption: body.caption, filename: body.filename });
    const result = await session.client.message.send(jidFromPhone(body.number), content, quoteOption(body.number, body.quoted));
    return sentId(result);
  }],

  ['POST', /^\/instances\/([\w-]+)\/send\/reaction$/, async ({ params: [id], body }) => {
    const session = requireOpenSession(id);
    const jid = jidFromPhone(body.number);
    const result = await session.client.message.send(jid, {
      type: 'reaction',
      emoji: String(body.emoji || ''),
      target: { remoteJid: jid, id: String(body.message_id), fromMe: body.from_me === true },
    });
    return sentId(result);
  }],

  ['POST', /^\/instances\/([\w-]+)\/send\/copy$/, async ({ params: [id], body }) => {
    const session = requireOpenSession(id);
    const content = copyButtonMessage({
      text: body.text,
      label: body.label,
      code: body.code,
      secret: randomBytes(32),
    });
    const result = await session.client.message.send(jidFromPhone(body.number), content);
    return sentId(result);
  }],

  ['POST', /^\/instances\/([\w-]+)\/send\/revoke$/, async ({ params: [id], body }) => {
    const session = requireOpenSession(id);
    const jid = jidFromPhone(body.number);
    const result = await session.client.message.send(jid, {
      type: 'revoke',
      target: { remoteJid: jid, id: String(body.message_id), fromMe: true },
    });
    return sentId(result);
  }],

  ['GET', /^\/instances\/([\w-]+)\/profile-picture$/, async ({ params: [id], query }) => {
    const session = requireOpenSession(id);
    try {
      const picture = await session.client.profile.getProfilePicture(jidFromPhone(query.get('number')), 'image');
      return { url: picture?.url || null };
    } catch (error) {
      // Hidden pictures and numbers without WhatsApp simply have none
      return { url: null };
    }
  }],

  // Whether a number has WhatsApp (usync). exists is null when the server gave no verdict,
  // and the corrected number comes back (Brazilian 9th digit added)
  ['POST', /^\/instances\/([\w-]+)\/check-number$/, async ({ params: [id], body }) => {
    const session = requireOpenSession(id);
    const [result] = await session.client.profile.getLidsByPhoneNumbers([String(body.number || '').replace(/\D/g, '')]);
    if (!result || result.status === 'unanswered' || result.status === 'error') return { exists: null };
    return { exists: result.exists === true, number: phoneFromJid(result.phoneJid) };
  }],

  ['POST', /^\/instances\/([\w-]+)\/pairing-code$/, async ({ params: [id], body }) => {
    const session = sessions.get(id) || (await startSession(id));
    await waitForPairing(session);
    const code = await session.client.auth.requestPairingCode(String(body.phone || '').replace(/\D/g, ''));
    return { code };
  }],
];

const server = http.createServer(async (request, response) => {
  const url = new URL(request.url, 'http://gateway');
  const route = routes.find(([method, pattern]) => method === request.method && pattern.test(url.pathname));
  if (!route) return send(response, 404, { error: 'not found' });

  const [, pattern, handler, options = {}] = route;
  if (!options.public && !sameKey(request.headers.apikey)) return send(response, 401, { error: 'invalid api key' });

  try {
    const body = request.method === 'GET' ? {} : await readJson(request);
    const params = pattern.exec(url.pathname).slice(1);
    send(response, 200, await handler({ params, body, query: url.searchParams }));
  } catch (error) {
    log('request failed', { path: url.pathname, error: error.message });
    send(response, error.status || 500, { error: error.message });
  }
});

const resumeSessions = async () => {
  const { rows } = await pool.query(`select id from ${TABLE_PREFIX}gateway_instances where webhook_url is not null and not paused`);
  rows.forEach(({ id }) => startSession(id).catch(error => log('resume failed', { id, error: error.message })));
};

const shutdown = async () => {
  server.close();
  await Promise.all([...sessions.keys()].map(stopSession));
  await pgStore.destroy();
  process.exit(0);
};
process.on('SIGTERM', shutdown);
process.on('SIGINT', shutdown);

await migrate();
server.listen(PORT, () => log('zapo gateway listening', { port: PORT }));
await resumeSessions();
