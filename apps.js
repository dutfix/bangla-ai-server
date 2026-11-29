'use strict';

// Connected apps (Gmail, Google Calendar, Google Drive), approval cards for
// anything that sends or creates, and the vault for saved logins.
//
// Google: the user connects from the agent's Apps page. The server keeps the
// refresh token encrypted (AES-256-GCM, key from TOKEN_SECRET) in Postgres.
// Agents can read (search mail, list events, find files) on their own; a send
// or a new event becomes a pending action that the user approves or declines
// on a card in the chat, and only an approved card runs.
//
// Needs GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET (the same OAuth client as
// Google sign-in) with the redirect URI ${PUBLIC_URL}/apps/google/callback,
// and the Gmail, Calendar and Drive APIs turned on in that Google Cloud
// project.
//
// Routes (signed in):
//   GET  /v1/apps                         -> {google:{configured, connected, email, services}}
//   POST /v1/apps/google/start {services} -> {url}   open it in a browser
//   GET  /apps/google/callback            (Google comes back here)
//   POST /v1/apps/google/disconnect
//   GET  /v1/apps/actions                 -> pending approval cards
//   POST /v1/apps/actions/:id {decision: 'approve'|'decline'}
//   GET  /v1/vault                        -> [{id, site, username, note, updated}]  (no passwords)
//   POST /v1/vault {site, username, password, note, id?}
//   POST /v1/vault/:id/reveal {password?}  -> {password}  (the account password again, for a password account)
//   POST /v1/vault/:id/delete

const crypto = require('node:crypto');

const SERVICES = {
  gmail: ['https://www.googleapis.com/auth/gmail.readonly', 'https://www.googleapis.com/auth/gmail.send'],
  calendar: ['https://www.googleapis.com/auth/calendar.events'],
  drive: ['https://www.googleapis.com/auth/drive.readonly'],
};
const ACTION_TTL_MS = 60 * 60e3;

const b64url = (b) => Buffer.from(b).toString('base64url');
const str = (v, n) => (typeof v === 'string' ? v.trim().slice(0, n) : '');

class PgApps {
  constructor(pool, prefix) {
    this.pool = pool;
    this.t = { conn: `${prefix}_apps`, acts: `${prefix}_actions`, vault: `${prefix}_vault` };
  }
  async init() {
    const { conn, acts, vault } = this.t;
    await this.pool.query(`CREATE TABLE IF NOT EXISTS ${conn} (user_id TEXT NOT NULL, provider TEXT NOT NULL, data JSONB NOT NULL, updated_at TIMESTAMPTZ NOT NULL DEFAULT now(), PRIMARY KEY (user_id, provider))`);
    await this.pool.query(`CREATE TABLE IF NOT EXISTS ${acts} (id TEXT PRIMARY KEY, user_id TEXT NOT NULL, data JSONB NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT now())`);
    await this.pool.query(`CREATE TABLE IF NOT EXISTS ${vault} (id TEXT PRIMARY KEY, user_id TEXT NOT NULL, data JSONB NOT NULL, updated_at TIMESTAMPTZ NOT NULL DEFAULT now())`);
    await this.pool.query(`DELETE FROM ${acts} WHERE created_at < now() - interval '2 days'`);
  }
  async getConn(userId, provider) {
    const r = await this.pool.query(`SELECT data FROM ${this.t.conn} WHERE user_id = $1 AND provider = $2`, [userId, provider]);
    return r.rows[0] ? r.rows[0].data : null;
  }
  async putConn(userId, provider, data) {
    await this.pool.query(
      `INSERT INTO ${this.t.conn} (user_id, provider, data, updated_at) VALUES ($1, $2, $3, now()) ON CONFLICT (user_id, provider) DO UPDATE SET data = EXCLUDED.data, updated_at = now()`,
      [userId, provider, data],
    );
  }
  async dropConn(userId, provider) {
    await this.pool.query(`DELETE FROM ${this.t.conn} WHERE user_id = $1 AND provider = $2`, [userId, provider]);
  }
  async putAction(a) {
    await this.pool.query(`INSERT INTO ${this.t.acts} (id, user_id, data) VALUES ($1, $2, $3) ON CONFLICT (id) DO UPDATE SET data = EXCLUDED.data`, [a.id, a.userId, a]);
  }
  async getAction(id) {
    const r = await this.pool.query(`SELECT data FROM ${this.t.acts} WHERE id = $1`, [id]);
    return r.rows[0] ? r.rows[0].data : null;
  }
  async actionsOf(userId) {
    const r = await this.pool.query(`SELECT data FROM ${this.t.acts} WHERE user_id = $1 ORDER BY created_at DESC LIMIT 30`, [userId]);
    return r.rows.map((x) => x.data);
  }
  async vaultOf(userId) {
    const r = await this.pool.query(`SELECT data FROM ${this.t.vault} WHERE user_id = $1 ORDER BY updated_at DESC LIMIT 300`, [userId]);
    return r.rows.map((x) => x.data);
  }
  async putVault(e) {
    await this.pool.query(`INSERT INTO ${this.t.vault} (id, user_id, data, updated_at) VALUES ($1, $2, $3, now()) ON CONFLICT (id) DO UPDATE SET data = EXCLUDED.data, updated_at = now()`, [e.id, e.userId, e]);
  }
  async dropVault(userId, id) {
    const r = await this.pool.query(`DELETE FROM ${this.t.vault} WHERE id = $1 AND user_id = $2`, [id, userId]);
    return r.rowCount > 0;
  }
  async deleteUser(userId) {
    for (const t of Object.values(this.t)) await this.pool.query(`DELETE FROM ${t} WHERE user_id = $1`, [userId]);
  }
}

class MemoryApps {
  constructor() {
    this.conn = new Map();
    this.acts = new Map();
    this.vault = new Map();
  }
  async init() {}
  async getConn(u, p) {
    return this.conn.get(`${u}|${p}`) || null;
  }
  async putConn(u, p, d) {
    this.conn.set(`${u}|${p}`, d);
  }
  async dropConn(u, p) {
    this.conn.delete(`${u}|${p}`);
  }
  async putAction(a) {
    this.acts.set(a.id, a);
  }
  async getAction(id) {
    return this.acts.get(id) || null;
  }
  async actionsOf(u) {
    return [...this.acts.values()].filter((a) => a.userId === u).reverse().slice(0, 30);
  }
  async vaultOf(u) {
    return [...this.vault.values()].filter((e) => e.userId === u);
  }
  async putVault(e) {
    this.vault.set(e.id, e);
  }
  async dropVault(u, id) {
    const e = this.vault.get(id);
    if (!e || e.userId !== u) return false;
    return this.vault.delete(id);
  }
  async deleteUser(u) {
    for (const k of [...this.conn.keys()]) if (k.startsWith(`${u}|`)) this.conn.delete(k);
    for (const [k, a] of this.acts) if (a.userId === u) this.acts.delete(k);
    for (const [k, e] of this.vault) if (e.userId === u) this.vault.delete(k);
  }
}

/**
 * @param {object} o  {env, secret, bad, send, readJson, auth, fetch?}
 */
function createApps(o) {
  const { env, bad, send, readJson } = o;
  const http = o.fetch || ((...a) => fetch(...a));
  let store = null;
  let ready = false;
  const key = crypto.createHash('sha256').update(`${o.secret}:apps-vault:v1`).digest();

  const seal = (text) => {
    const iv = crypto.randomBytes(12);
    const c = crypto.createCipheriv('aes-256-gcm', key, iv);
    const enc = Buffer.concat([c.update(String(text), 'utf8'), c.final()]);
    return `v1.${b64url(iv)}.${b64url(c.getAuthTag())}.${b64url(enc)}`;
  };
  const open = (box) => {
    const [v, iv, tag, enc] = String(box || '').split('.');
    if (v !== 'v1') throw new Error('bad box');
    const d = crypto.createDecipheriv('aes-256-gcm', key, Buffer.from(iv, 'base64url'));
    d.setAuthTag(Buffer.from(tag, 'base64url'));
    return Buffer.concat([d.update(Buffer.from(enc, 'base64url')), d.final()]).toString('utf8');
  };
  const sign = (data) => {
    const body = b64url(JSON.stringify(data));
    return `${body}.${b64url(crypto.createHmac('sha256', key).update(body).digest())}`;
  };
  const unsign = (s) => {
    const [body, mac] = String(s || '').split('.');
    if (!body || !mac) return null;
    const want = b64url(crypto.createHmac('sha256', key).update(body).digest());
    if (want.length !== mac.length || !crypto.timingSafeEqual(Buffer.from(want), Buffer.from(mac))) return null;
    try {
      const d = JSON.parse(Buffer.from(body, 'base64url').toString('utf8'));
      return d.exp > Date.now() ? d : null;
    } catch {
      return null;
    }
  };

  const publicUrl = () => String(env.PUBLIC_URL || 'https://ai.banglaai.cloud').replace(/\/+$/, '');
  const clientId = () => String(env.GOOGLE_CLIENT_ID || '').trim();
  const clientSecret = () => String(env.GOOGLE_CLIENT_SECRET || '').trim();
  const configured = () => Boolean(clientId() && clientSecret());
  const redirectUri = () => `${publicUrl()}/apps/google/callback`;

  async function init(pool, prefix) {
    store = pool ? new PgApps(pool, prefix) : new MemoryApps();
    try {
      await store.init();
      ready = true;
    } catch (e) {
      ready = false;
      console.error(`Apps store unavailable: ${e.message}`);
    }
  }
  const need = () => {
    if (!ready) throw bad('This is unavailable right now. Try again in a minute.', 503);
    return store;
  };

  // ------------------------------------------------ Google

  async function connection(userId) {
    if (!ready || !userId) return null;
    const c = await store.getConn(userId, 'google');
    return c && c.refresh ? c : null;
  }

  /** Services the user connected, for the agent's tool list. */
  async function connectedServices(userId) {
    const c = await connection(userId).catch(() => null);
    return c ? c.services || [] : [];
  }

  async function accessToken(userId) {
    const c = await connection(userId);
    if (!c) throw new Error('Google is not connected. The user can connect it on the agent\'s Apps page.');
    if (c.access && c.accessExp > Date.now() + 60e3) return open(c.access);
    const r = await http('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ client_id: clientId(), client_secret: clientSecret(), refresh_token: open(c.refresh), grant_type: 'refresh_token' }),
      signal: AbortSignal.timeout(15000),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok || !j.access_token) {
      if (j.error === 'invalid_grant') await store.dropConn(userId, 'google');
      throw new Error('Google did not accept the saved connection. The user needs to connect Google again on the Apps page.');
    }
    await store.putConn(userId, 'google', { ...c, access: seal(j.access_token), accessExp: Date.now() + (j.expires_in || 3000) * 1000 });
    return j.access_token;
  }

  async function g(userId, url, init = {}) {
    const token = await accessToken(userId);
    const r = await http(url, {
      ...init,
      headers: { Authorization: `Bearer ${token}`, ...(init.body ? { 'Content-Type': 'application/json' } : {}), ...(init.headers || {}) },
      signal: AbortSignal.timeout(20000),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw new Error(`Google answered ${r.status}: ${(j.error && j.error.message) || 'error'}`);
    return j;
  }

  async function appsRoute(req, res) {
    const { user } = await o.auth.requireUser(req);
    const c = await connection(user.id);
    return send(res, 200, {
      google: { configured: configured(), connected: Boolean(c), email: c ? c.email || '' : '', services: c ? c.services || [] : [] },
    });
  }

  async function startGoogle(req, res) {
    const { user } = await o.auth.requireUser(req);
    if (!configured()) {
      throw Object.assign(bad('Google is not set up on the server yet (GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET).', 503), { code: 'google_not_configured' });
    }
    const body = await readJson(req);
    let services = (Array.isArray(body.services) ? body.services : Object.keys(SERVICES)).filter((s) => SERVICES[s]);
    if (!services.length) services = Object.keys(SERVICES);
    const scope = ['openid', 'email', ...services.flatMap((s) => SERVICES[s])].join(' ');
    const state = sign({ u: user.id, s: services, exp: Date.now() + 15 * 60e3, n: b64url(crypto.randomBytes(8)) });
    const params = new URLSearchParams({
      client_id: clientId(),
      redirect_uri: redirectUri(),
      response_type: 'code',
      scope,
      access_type: 'offline',
      prompt: 'consent',
      include_granted_scopes: 'true',
      state,
    });
    if (user.email) params.set('login_hint', user.email);
    return send(res, 200, { url: `https://accounts.google.com/o/oauth2/v2/auth?${params}` });
  }

  function page(res, ok, msg) {
    const html = `<!doctype html><html lang="bn"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Bangla AI</title>
<style>body{font-family:system-ui,sans-serif;background:#0f1a14;color:#f3efe6;display:grid;place-items:center;min-height:100vh;margin:0}main{max-width:420px;padding:28px;text-align:center}h1{font-size:22px}a{display:inline-block;margin-top:18px;background:#c8102e;color:#fff;padding:12px 22px;border-radius:999px;text-decoration:none}</style></head>
<body><main><h1>${ok ? '✅ সংযুক্ত হয়েছে' : '⚠️ সংযুক্ত হয়নি'}</h1><p>${msg}</p><a href="${publicUrl()}/?open=apps">Bangla AI-তে ফিরুন</a></main></body></html>`;
    res.writeHead(ok ? 200 : 400, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
    res.end(html);
  }

  async function googleCallback(req, res, url) {
    const st = unsign(url.searchParams.get('state'));
    if (!st) return page(res, false, 'লিংকের মেয়াদ শেষ। অ্যাপ থেকে আবার চেষ্টা করুন। The link expired; try again from the app.');
    if (url.searchParams.get('error')) return page(res, false, 'আপনি অনুমতি দেননি। Access was not granted.');
    const code = url.searchParams.get('code');
    const r = await http('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ code, client_id: clientId(), client_secret: clientSecret(), redirect_uri: redirectUri(), grant_type: 'authorization_code' }),
      signal: AbortSignal.timeout(15000),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok || !j.access_token) return page(res, false, 'Google সংযোগ দেয়নি। Google did not complete the connection.');
    const old = await store.getConn(st.u, 'google');
    const refresh = j.refresh_token ? seal(j.refresh_token) : old && old.refresh;
    if (!refresh) return page(res, false, 'Google অফলাইন অনুমতি দেয়নি, আবার চেষ্টা করুন। Try again.');
    const granted = String(j.scope || '').split(' ');
    const services = Object.keys(SERVICES).filter((s) => SERVICES[s].every((sc) => granted.includes(sc)));
    let email = '';
    try {
      const info = await http('https://openidconnect.googleapis.com/v1/userinfo', { headers: { Authorization: `Bearer ${j.access_token}` } });
      email = String((await info.json()).email || '');
    } catch {}
    await need().putConn(st.u, 'google', { refresh, access: seal(j.access_token), accessExp: Date.now() + (j.expires_in || 3000) * 1000, services, email, at: Date.now() });
    return page(res, true, `${email || 'Google'}: ${services.map((s) => ({ gmail: 'Gmail', calendar: 'Calendar', drive: 'Drive' })[s]).join(', ') || '—'}`);
  }

  async function disconnect(req, res) {
    const { user } = await o.auth.requireUser(req);
    const c = await connection(user.id);
    if (c) {
      try {
        await http(`https://oauth2.googleapis.com/revoke?token=${encodeURIComponent(open(c.refresh))}`, { method: 'POST', signal: AbortSignal.timeout(10000) });
      } catch {}
      await store.dropConn(user.id, 'google');
    }
    return send(res, 200, { ok: true });
  }

  // ------------------------------------------------ the agents' tools

  const fn = (name, description, properties, required = []) => ({
    type: 'function',
    function: { name, description, parameters: { type: 'object', properties, required } },
  });
  const TOOL_DEFS = {
    gmail: [
      fn('gmail_search', 'Search the user\'s Gmail. Uses Gmail search words (from:, subject:, newer_than:2d, is:unread). Returns sender, subject, date, snippet and id.', {
        query: { type: 'string' },
        max: { type: 'integer', description: '1 to 15, default 8' },
      }, ['query']),
      fn('gmail_read', 'Read one email in full by id.', { message_id: { type: 'string' } }, ['message_id']),
      fn('gmail_send', 'Prepare an email to send from the user\'s Gmail. It is NOT sent until the user taps Approve on the card in the chat, so tell them to check the card.', {
        to: { type: 'string', description: 'One or more addresses, comma separated.' },
        subject: { type: 'string' },
        body: { type: 'string', description: 'Plain text body.' },
        reply_to_message_id: { type: 'string', description: 'Optional: the id of the email this answers.' },
      }, ['to', 'subject', 'body']),
    ],
    calendar: [
      fn('calendar_events', 'List events in the user\'s Google Calendar between two times.', {
        from: { type: 'string', description: 'ISO 8601 with offset; default now.' },
        to: { type: 'string', description: 'ISO 8601 with offset; default 7 days later.' },
        query: { type: 'string', description: 'Optional words to match.' },
      }),
      fn('calendar_create', 'Prepare a new Google Calendar event. It is NOT created until the user taps Approve on the card in the chat.', {
        title: { type: 'string' },
        start: { type: 'string', description: 'ISO 8601 with offset.' },
        end: { type: 'string', description: 'ISO 8601 with offset.' },
        location: { type: 'string' },
        description: { type: 'string' },
        attendees: { type: 'string', description: 'Optional emails, comma separated (they get an invitation).' },
      }, ['title', 'start', 'end']),
    ],
    drive: [
      fn('drive_search', 'Find files in the user\'s Google Drive by name or content. Returns name, type, link, modified date.', {
        query: { type: 'string' },
      }, ['query']),
      fn('drive_read', 'Read the text of a Google Doc, Sheet (as CSV) or text file in Drive by id.', { file_id: { type: 'string' } }, ['file_id']),
    ],
  };
  const TOOL_NAMES = new Set(Object.values(TOOL_DEFS).flat().map((t) => t.function.name));

  function toolsFor(services) {
    return services.flatMap((s) => TOOL_DEFS[s] || []);
  }

  const header = (msg, name) => ((msg.payload && msg.payload.headers) || []).find((h) => h.name.toLowerCase() === name)?.value || '';
  function bodyText(part) {
    if (!part) return '';
    if (part.mimeType === 'text/plain' && part.body && part.body.data) return Buffer.from(part.body.data, 'base64url').toString('utf8');
    for (const p of part.parts || []) {
      const t = bodyText(p);
      if (t) return t;
    }
    if (part.mimeType === 'text/html' && part.body && part.body.data) {
      return Buffer.from(part.body.data, 'base64url').toString('utf8').replace(/<style[\s\S]*?<\/style>|<script[\s\S]*?<\/script>/gi, '').replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ');
    }
    return '';
  }

  const emailOk = (e) => /^[^\s@<>,]+@[^\s@<>,]+\.[^\s@<>,]+$/.test(e);

  async function newAction(userId, kind, card, payload) {
    const a = { id: `a${crypto.randomBytes(8).toString('hex')}`, userId, kind, card, payload, status: 'pending', created: Date.now() };
    await need().putAction(a);
    return a;
  }

  /** Runs one app tool. Returns {result, action?} like agents.runTool. */
  async function runTool(name, args, env) {
    const userId = env.userId;
    if (!userId) return { result: { error: 'The user is not signed in, so connected apps are not available.' } };
    switch (name) {
      case 'gmail_search': {
        const max = Math.min(15, Math.max(1, Number(args.max) || 8));
        const list = await g(userId, `https://gmail.googleapis.com/gmail/v1/users/me/messages?maxResults=${max}&q=${encodeURIComponent(str(args.query, 300))}`);
        const out = [];
        for (const m of list.messages || []) {
          const msg = await g(userId, `https://gmail.googleapis.com/gmail/v1/users/me/messages/${m.id}?format=metadata&metadataHeaders=From&metadataHeaders=Subject&metadataHeaders=Date`);
          out.push({ id: m.id, from: header(msg, 'from'), subject: header(msg, 'subject'), date: header(msg, 'date'), snippet: msg.snippet || '', unread: (msg.labelIds || []).includes('UNREAD') });
        }
        return { result: { emails: out } };
      }
      case 'gmail_read': {
        const id = str(args.message_id, 40).replace(/[^\w-]/g, '');
        const msg = await g(userId, `https://gmail.googleapis.com/gmail/v1/users/me/messages/${id}?format=full`);
        return { result: { id, from: header(msg, 'from'), to: header(msg, 'to'), subject: header(msg, 'subject'), date: header(msg, 'date'), body: bodyText(msg.payload).slice(0, 12000) } };
      }
      case 'gmail_send': {
        const to = str(args.to, 600).split(/[,;]\s*/).filter(Boolean);
        if (!to.length || !to.every(emailOk)) throw new Error('Give valid email addresses in to.');
        const subject = str(args.subject, 200);
        const body = typeof args.body === 'string' ? args.body.slice(0, 20000) : '';
        if (!body.trim()) throw new Error('The email has no body.');
        const a = await newAction(
          userId,
          'gmail_send',
          { title: 'ইমেইল পাঠান · Send email', app: 'Gmail', headline: subject, fields: [{ label: 'To', value: to.join(', ') }, { label: 'Subject', value: subject }], content: body },
          { to, subject, body, replyTo: str(args.reply_to_message_id, 40) },
        );
        return {
          result: { pending_approval: true, action_id: a.id, note: 'Shown to the user as a card with Approve and Decline. Nothing is sent until they approve. Tell them briefly to check the card.' },
          action: { action: 'approval', id: a.id, card: a.card, agent: env.agent && env.agent.id },
        };
      }
      case 'calendar_events': {
        const from = args.from ? new Date(args.from) : new Date();
        const to = args.to ? new Date(args.to) : new Date(from.getTime() + 7 * 86400e3);
        if (Number.isNaN(from.getTime()) || Number.isNaN(to.getTime())) throw new Error('from and to must be ISO 8601 times.');
        const q = str(args.query, 100);
        const j = await g(userId, `https://www.googleapis.com/calendar/v3/calendars/primary/events?singleEvents=true&orderBy=startTime&maxResults=40&timeMin=${encodeURIComponent(from.toISOString())}&timeMax=${encodeURIComponent(to.toISOString())}${q ? `&q=${encodeURIComponent(q)}` : ''}`);
        return {
          result: {
            events: (j.items || []).map((e) => ({ title: e.summary || '', start: (e.start && (e.start.dateTime || e.start.date)) || '', end: (e.end && (e.end.dateTime || e.end.date)) || '', location: e.location || '', attendees: (e.attendees || []).map((x) => x.email).slice(0, 10), link: e.htmlLink || '' })),
          },
        };
      }
      case 'calendar_create': {
        const title = str(args.title, 200);
        const start = new Date(str(args.start, 40));
        const end = new Date(str(args.end, 40));
        if (!title || Number.isNaN(start.getTime()) || Number.isNaN(end.getTime()) || end <= start) throw new Error('Give a title and a start before the end, as ISO 8601 times.');
        const attendees = str(args.attendees, 600).split(/[,;]\s*/).filter(Boolean);
        if (!attendees.every(emailOk)) throw new Error('An attendee email is not valid.');
        const payload = { title, start: str(args.start, 40), end: str(args.end, 40), location: str(args.location, 200), description: str(args.description, 4000), attendees };
        const fields = [{ label: 'When', value: `${payload.start} → ${payload.end}` }];
        if (payload.location) fields.push({ label: 'Where', value: payload.location });
        if (attendees.length) fields.push({ label: 'Guests', value: attendees.join(', ') });
        const a = await newAction(userId, 'calendar_create', { title: 'নতুন ইভেন্ট · New event', app: 'Google Calendar', headline: title, fields, content: payload.description }, payload);
        return {
          result: { pending_approval: true, action_id: a.id, note: 'Shown to the user as a card. Nothing is created until they approve.' },
          action: { action: 'approval', id: a.id, card: a.card, agent: env.agent && env.agent.id },
        };
      }
      case 'drive_search': {
        const q = str(args.query, 200).replace(/'/g, "\\'");
        const j = await g(userId, `https://www.googleapis.com/drive/v3/files?pageSize=15&fields=files(id,name,mimeType,webViewLink,modifiedTime)&q=${encodeURIComponent(`(name contains '${q}' or fullText contains '${q}') and trashed = false`)}`);
        return { result: { files: j.files || [] } };
      }
      case 'drive_read': {
        const id = str(args.file_id, 100).replace(/[^\w-]/g, '');
        const meta = await g(userId, `https://www.googleapis.com/drive/v3/files/${id}?fields=id,name,mimeType,size`);
        const token = await accessToken(userId);
        const exportAs = { 'application/vnd.google-apps.document': 'text/plain', 'application/vnd.google-apps.spreadsheet': 'text/csv', 'application/vnd.google-apps.presentation': 'text/plain' }[meta.mimeType];
        let url;
        if (exportAs) url = `https://www.googleapis.com/drive/v3/files/${id}/export?mimeType=${encodeURIComponent(exportAs)}`;
        else if (/^text\/|json|csv|xml/.test(meta.mimeType || '')) url = `https://www.googleapis.com/drive/v3/files/${id}?alt=media`;
        else return { result: { name: meta.name, mimeType: meta.mimeType, error: 'This file type cannot be read as text.' } };
        const r = await http(url, { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(20000) });
        if (!r.ok) throw new Error(`Google answered ${r.status}.`);
        return { result: { name: meta.name, text: (await r.text()).slice(0, 14000) } };
      }
    }
    throw new Error(`Unknown tool ${name}.`);
  }

  async function execute(a) {
    if (a.kind === 'gmail_send') {
      const p = a.payload;
      const subj = /^[\x20-\x7e]*$/.test(p.subject) ? p.subject : `=?UTF-8?B?${Buffer.from(p.subject).toString('base64')}?=`;
      const head = [`To: ${p.to.join(', ')}`, `Subject: ${subj}`, 'MIME-Version: 1.0', 'Content-Type: text/plain; charset=UTF-8', 'Content-Transfer-Encoding: base64'];
      let threadId;
      if (p.replyTo) {
        try {
          const orig = await g(a.userId, `https://gmail.googleapis.com/gmail/v1/users/me/messages/${p.replyTo}?format=metadata&metadataHeaders=Message-ID`);
          const mid = header(orig, 'message-id');
          if (mid) head.push(`In-Reply-To: ${mid}`, `References: ${mid}`);
          threadId = orig.threadId;
        } catch {}
      }
      const raw = b64url(`${head.join('\r\n')}\r\n\r\n${Buffer.from(p.body, 'utf8').toString('base64')}`);
      const j = await g(a.userId, 'https://gmail.googleapis.com/gmail/v1/users/me/messages/send', { method: 'POST', body: JSON.stringify(threadId ? { raw, threadId } : { raw }) });
      return { sent: true, id: j.id };
    }
    if (a.kind === 'calendar_create') {
      const p = a.payload;
      const ev = { summary: p.title, start: { dateTime: new Date(p.start).toISOString() }, end: { dateTime: new Date(p.end).toISOString() } };
      if (p.location) ev.location = p.location;
      if (p.description) ev.description = p.description;
      if (p.attendees.length) ev.attendees = p.attendees.map((email) => ({ email }));
      const j = await g(a.userId, `https://www.googleapis.com/calendar/v3/calendars/primary/events${p.attendees.length ? '?sendUpdates=all' : ''}`, { method: 'POST', body: JSON.stringify(ev) });
      return { created: true, link: j.htmlLink || '' };
    }
    throw new Error('Unknown action.');
  }

  const actionView = (a) => ({ id: a.id, kind: a.kind, card: a.card, status: a.status, result: a.result || null, error: a.error || '', created: a.created });

  async function decide(req, res, id) {
    const { user } = await o.auth.requireUser(req);
    const body = await readJson(req);
    const a = await need().getAction(id);
    if (!a || a.userId !== user.id) throw bad('That card was not found.', 404);
    if (a.status !== 'pending') return send(res, 200, { action: actionView(a) });
    if (Date.now() - a.created > ACTION_TTL_MS) {
      a.status = 'expired';
      await store.putAction(a);
      return send(res, 200, { action: actionView(a) });
    }
    if (body.decision === 'approve') {
      a.status = 'running';
      await store.putAction(a);
      try {
        a.result = await execute(a);
        a.status = 'done';
      } catch (e) {
        a.status = 'failed';
        a.error = String(e.message || e).slice(0, 300);
      }
    } else {
      a.status = 'declined';
    }
    a.decided = Date.now();
    await store.putAction(a);
    return send(res, 200, { action: actionView(a) });
  }

  // ------------------------------------------------ vault

  const vaultView = (e) => ({ id: e.id, site: e.site, username: e.username, note: e.note || '', updated: e.updated });

  async function vaultList(req, res) {
    const { user } = await o.auth.requireUser(req);
    return send(res, 200, { logins: (await need().vaultOf(user.id)).map(vaultView) });
  }

  async function vaultSave(req, res) {
    const { user } = await o.auth.requireUser(req);
    const b = await readJson(req);
    const site = str(b.site, 200).toLowerCase().replace(/^https?:\/\//, '').replace(/\/.*$/, '');
    const username = str(b.username, 200);
    const password = typeof b.password === 'string' ? b.password.slice(0, 500) : '';
    if (!site || !/^[\w.-]+(:\d+)?$/.test(site)) throw bad('Enter the site, like example.com.');
    if (!username && !password) throw bad('Enter a username or a password.');
    const list = await need().vaultOf(user.id);
    if (!b.id && list.length >= 300) throw bad('The vault is full (300 logins).');
    const old = b.id ? list.find((e) => e.id === b.id) : null;
    if (b.id && !old) throw bad('That login was not found.', 404);
    const e = {
      id: old ? old.id : `v${crypto.randomBytes(8).toString('hex')}`,
      userId: user.id,
      site,
      username,
      secret: password ? seal(password) : old ? old.secret : '',
      note: str(b.note, 300),
      updated: Date.now(),
    };
    await store.putVault(e);
    return send(res, 200, { login: vaultView(e) });
  }

  async function vaultReveal(req, res, id) {
    const { user } = await o.auth.requireUser(req);
    o.limit && o.limit(`vault:${user.id}`, 30, 600e3);
    const e = (await need().vaultOf(user.id)).find((x) => x.id === id);
    if (!e) throw bad('That login was not found.', 404);
    return send(res, 200, { password: e.secret ? open(e.secret) : '' });
  }

  async function vaultDelete(req, res, id) {
    const { user } = await o.auth.requireUser(req);
    if (!(await need().dropVault(user.id, id))) throw bad('That login was not found.', 404);
    return send(res, 200, { deleted: true });
  }

  async function route(req, res, p, m, url) {
    if (p === '/v1/apps' && m === 'GET') return await appsRoute(req, res), true;
    if (p === '/v1/apps/google/start' && m === 'POST') return await startGoogle(req, res), true;
    if (p === '/apps/google/callback' && m === 'GET') return await googleCallback(req, res, url), true;
    if (p === '/v1/apps/google/disconnect' && m === 'POST') return await disconnect(req, res), true;
    if (p === '/v1/apps/actions' && m === 'GET') {
      const { user } = await o.auth.requireUser(req);
      return send(res, 200, { actions: (await need().actionsOf(user.id)).map(actionView) }), true;
    }
    const am = p.match(/^\/v1\/apps\/actions\/(a[0-9a-f]{16})$/);
    if (am && m === 'POST') return await decide(req, res, am[1]), true;
    if (p === '/v1/vault' && m === 'GET') return await vaultList(req, res), true;
    if (p === '/v1/vault' && m === 'POST') return await vaultSave(req, res), true;
    const vm = p.match(/^\/v1\/vault\/(v[0-9a-f]{16})\/(reveal|delete)$/);
    if (vm && m === 'POST') return await (vm[2] === 'reveal' ? vaultReveal : vaultDelete)(req, res, vm[1]), true;
    return false;
  }

  async function deleteUser(userId) {
    const c = await connection(userId).catch(() => null);
    if (c) {
      try {
        await http(`https://oauth2.googleapis.com/revoke?token=${encodeURIComponent(open(c.refresh))}`, { method: 'POST', signal: AbortSignal.timeout(10000) });
      } catch {}
    }
    if (ready) await store.deleteUser(userId);
  }

  return { init, route, deleteUser, toolsFor, connectedServices, runTool, TOOL_NAMES, configured, _seal: seal, _open: open };
}

module.exports = { createApps, SERVICES };
