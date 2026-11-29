'use strict';

// What a signed-in user keeps across devices, and the work the server does
// for them while every app is closed:
//
//  - sync: memory, notes and files, reminders and routines, skills, finished
//    background tasks and agent messages, merged item by item (newest edit
//    wins, deletions travel as tombstones). Signed-out devices keep
//    everything on the device, as before.
//  - push: Web Push subscriptions (website and installed web app), for
//    signed-in users and for signed-out devices (task results only).
//  - schedules: reminders and routines run on the server at their time. A
//    routine with a job starts it as a background task; the result comes back
//    into the user's synced data and as a notification.
//  - proactive: at most one short message a day from an agent the user talks
//    to, when the user left it on.
//  - privacy settings, and deleting everything when the account is deleted.
//
// The server has no clock of its own while Render's free plan sleeps, so
// /v1/cron/tick runs whatever is due; a GitHub Actions schedule calls it every
// few minutes (see .github/workflows/tick.yml), and the server also ticks
// every minute while it is awake.
//
// Routes:
//   GET  /v1/sync                 (signed in) -> {items, settings, time}
//   POST /v1/sync                 (signed in) {items, settings?} -> {items, settings, time}
//   GET  /v1/push/key             -> {publicKey}
//   POST /v1/push/subscribe       {subscription, device?} (signed in or a device)
//   POST /v1/push/unsubscribe     {endpoint}
//   POST /v1/push/test            (signed in or a device) sends a test notification
//   GET|POST /v1/cron/tick        runs what is due (safe to call by anyone)

const crypto = require('node:crypto');

const KINDS = new Set(['memory', 'note', 'reminder', 'skill', 'task', 'message', 'settings']);
const MAX_ITEMS = 3000;
const MAX_ITEM_BYTES = 120 * 1024;
const MAX_DOC_BYTES = 4 * 1024 * 1024;
const TOMBSTONE_DAYS = 45;
const TICK_MIN_GAP_MS = 20e3;
const MAX_JOBS_PER_TICK = 25;

const sha = (s) => crypto.createHash('sha256').update(String(s)).digest('hex');
const newId = (p) => `${p}${crypto.randomBytes(6).toString('hex')}`;

/** A password, a one-time code or a card number never goes into memory. */
function looksSecret(text) {
  const t = String(text || '');
  if (/\b(password|passcode|passwd|otp|cvv|cvc|pin)\b|পাসওয়ার্ড|পিন কোড|ওটিপি/i.test(t)) return true;
  const digits = t.replace(/[ -]/g, '');
  return /(?<!\d)\d{12,19}(?!\d)/.test(digits);
}

/** Default privacy and app settings for an account. */
const DEFAULT_SETTINGS = Object.freeze({
  proactive: true, // one short message a day at most
  tips: true,
  improveModels: false, // "use my data to improve Bangla AI": off unless the user turns it on
  memoryOn: true,
  utcOffsetMin: 360, // Asia/Dhaka until the app says otherwise
});

function cleanSettings(raw, old) {
  const s = { ...DEFAULT_SETTINGS, ...(old || {}) };
  if (!raw || typeof raw !== 'object') return s;
  for (const k of ['proactive', 'tips', 'improveModels', 'memoryOn']) if (typeof raw[k] === 'boolean') s[k] = raw[k];
  if (Number.isInteger(raw.utcOffsetMin) && Math.abs(raw.utcOffsetMin) <= 14 * 60) s.utcOffsetMin = raw.utcOffsetMin;
  return s;
}

/** Checks one item from an app. Returns the clean item or null. */
function cleanItem(it) {
  if (!it || typeof it !== 'object') return null;
  const id = String(it.id || '');
  if (!/^[\w-]{1,60}$/.test(id)) return null;
  const kind = String(it.kind || '');
  if (!KINDS.has(kind) || kind === 'settings') return null;
  const u = Number(it.u);
  if (!Number.isFinite(u) || u <= 0) return null;
  if (it.del === true) return { id, kind, u, del: true };
  const data = it.data && typeof it.data === 'object' && !Array.isArray(it.data) ? it.data : null;
  if (!data) return null;
  if (JSON.stringify(data).length > MAX_ITEM_BYTES) return null;
  if (kind === 'memory' && looksSecret(data.text)) return null;
  return { id, kind, u, data: { ...data, id } };
}

/** Merges items into a document. Newest edit wins; returns true if changed. */
function mergeItems(doc, items) {
  let changed = false;
  for (const raw of items) {
    const it = cleanItem(raw);
    if (!it) continue;
    const old = doc.items[it.id];
    if (old && old.u >= it.u) continue;
    doc.items[it.id] = it;
    changed = true;
  }
  return changed;
}

function pruneDoc(doc, now = Date.now()) {
  const cutoff = now - TOMBSTONE_DAYS * 86400e3;
  for (const [id, it] of Object.entries(doc.items)) if (it.del && it.u < cutoff) delete doc.items[id];
  let list = Object.values(doc.items);
  if (list.length > MAX_ITEMS) {
    list.sort((a, b) => a.u - b.u);
    for (const it of list.slice(0, list.length - MAX_ITEMS)) delete doc.items[it.id];
  }
  // Old finished tasks and messages go first when the document is too big.
  while (JSON.stringify(doc).length > MAX_DOC_BYTES) {
    list = Object.values(doc.items).filter((i) => i.kind === 'task' || i.kind === 'message' || i.del);
    if (!list.length) break;
    list.sort((a, b) => a.u - b.u);
    delete doc.items[list[0].id];
  }
}

// ---------------------------------------------------------------- reminders

/** The next time a repeating reminder rings after `from` (ms), in the user's
 * own clock (fixed UTC offset; Bangladesh has no daylight saving). Work days
 * are Sunday to Thursday. */
function nextAt(at, repeat, from, offsetMin) {
  const step = repeat === 'weekly' ? 7 * 86400e3 : 86400e3;
  let t = at;
  if (t <= from) t += Math.ceil((from - t + 1) / step) * step;
  if (repeat === 'weekdays') {
    for (let i = 0; i < 7; i++) {
      const wd = new Date(t + offsetMin * 60e3).getUTCDay(); // 5 Fri, 6 Sat
      if (wd !== 5 && wd !== 6) break;
      t += 86400e3;
    }
  }
  return t;
}

function dueOf(item) {
  if (!item || item.del || item.kind !== 'reminder') return null;
  const d = item.data || {};
  if (d.done) return null;
  const at = Number(d.at);
  return Number.isFinite(at) && at > 0 ? at : null;
}

// ---------------------------------------------------------------- storage

class PgUserData {
  constructor(pool, prefix) {
    this.pool = pool;
    this.t = { docs: `${prefix}_udata`, jobs: `${prefix}_ujobs`, push: `${prefix}_push` };
    this.kind = 'postgres';
  }
  async init() {
    const { docs, jobs, push } = this.t;
    await this.pool.query(`CREATE TABLE IF NOT EXISTS ${docs} (user_id TEXT PRIMARY KEY, data JSONB NOT NULL, updated_at TIMESTAMPTZ NOT NULL DEFAULT now())`);
    await this.pool.query(`CREATE TABLE IF NOT EXISTS ${jobs} (user_id TEXT NOT NULL, item_id TEXT NOT NULL, due_at TIMESTAMPTZ NOT NULL, PRIMARY KEY (user_id, item_id))`);
    await this.pool.query(`CREATE INDEX IF NOT EXISTS ${jobs}_due_idx ON ${jobs}(due_at)`);
    await this.pool.query(`CREATE TABLE IF NOT EXISTS ${push} (endpoint_hash TEXT PRIMARY KEY, user_id TEXT, device TEXT, sub JSONB NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT now())`);
    await this.pool.query(`CREATE INDEX IF NOT EXISTS ${push}_user_idx ON ${push}(user_id)`);
    await this.pool.query(`CREATE INDEX IF NOT EXISTS ${push}_device_idx ON ${push}(device)`);
    await this.pool.query(`CREATE TABLE IF NOT EXISTS ${this.t.docs}_share (id TEXT PRIMARY KEY, owner TEXT, data JSONB NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT now())`);
  }
  async putShare(id, owner, data) {
    await this.pool.query(`INSERT INTO ${this.t.docs}_share (id, owner, data) VALUES ($1, $2, $3) ON CONFLICT (id) DO UPDATE SET data = EXCLUDED.data`, [id, owner, data]);
  }
  async getShare(id) {
    const r = await this.pool.query(`SELECT data FROM ${this.t.docs}_share WHERE id = $1`, [id]);
    return r.rows[0] ? r.rows[0].data : null;
  }
  async countShares(owner) {
    const r = await this.pool.query(`SELECT count(*)::int AS n FROM ${this.t.docs}_share WHERE owner = $1 AND created_at > now() - interval '1 day'`, [owner]);
    return r.rows[0].n;
  }
  async getDoc(userId) {
    const r = await this.pool.query(`SELECT data FROM ${this.t.docs} WHERE user_id = $1`, [userId]);
    return r.rows[0] ? r.rows[0].data : null;
  }
  async putDoc(userId, doc) {
    await this.pool.query(
      `INSERT INTO ${this.t.docs} (user_id, data, updated_at) VALUES ($1, $2, now()) ON CONFLICT (user_id) DO UPDATE SET data = EXCLUDED.data, updated_at = now()`,
      [userId, doc],
    );
  }
  async setJobs(userId, jobs) {
    const c = await this.pool.connect();
    try {
      await c.query('BEGIN');
      await c.query(`DELETE FROM ${this.t.jobs} WHERE user_id = $1`, [userId]);
      for (const j of jobs) {
        await c.query(`INSERT INTO ${this.t.jobs} (user_id, item_id, due_at) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING`, [userId, j.itemId, new Date(j.due)]);
      }
      await c.query('COMMIT');
    } catch (e) {
      await c.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      c.release();
    }
  }
  async dueJobs(now, limit) {
    const r = await this.pool.query(`SELECT user_id, item_id FROM ${this.t.jobs} WHERE due_at <= $1 ORDER BY due_at LIMIT $2`, [new Date(now), limit]);
    return r.rows.map((x) => ({ userId: x.user_id, itemId: x.item_id }));
  }
  async activeUsers(sinceMs) {
    const r = await this.pool.query(`SELECT user_id FROM ${this.t.docs} WHERE updated_at > $1 LIMIT 500`, [new Date(sinceMs)]);
    return r.rows.map((x) => x.user_id);
  }
  async addPush(sub, userId, device) {
    await this.pool.query(
      `INSERT INTO ${this.t.push} (endpoint_hash, user_id, device, sub) VALUES ($1, $2, $3, $4)
       ON CONFLICT (endpoint_hash) DO UPDATE SET user_id = EXCLUDED.user_id, device = EXCLUDED.device, sub = EXCLUDED.sub`,
      [sha(sub.endpoint), userId || null, device || null, sub],
    );
  }
  async dropPush(endpoint) {
    await this.pool.query(`DELETE FROM ${this.t.push} WHERE endpoint_hash = $1`, [sha(endpoint)]);
  }
  async pushFor({ userId, device }) {
    const r = userId
      ? await this.pool.query(`SELECT sub FROM ${this.t.push} WHERE user_id = $1`, [userId])
      : await this.pool.query(`SELECT sub FROM ${this.t.push} WHERE device = $1 AND user_id IS NULL`, [device]);
    return r.rows.map((x) => x.sub);
  }
  async deleteUser(userId) {
    await this.pool.query(`DELETE FROM ${this.t.docs} WHERE user_id = $1`, [userId]);
    await this.pool.query(`DELETE FROM ${this.t.jobs} WHERE user_id = $1`, [userId]);
    await this.pool.query(`DELETE FROM ${this.t.push} WHERE user_id = $1`, [userId]);
  }
}

class MemoryUserData {
  constructor() {
    this.docs = new Map();
    this.jobs = new Map(); // `${user}|${item}` -> {userId, itemId, due}
    this.push = new Map();
    this.touched = new Map();
    this.shares = new Map();
    this.kind = 'memory';
  }
  async putShare(id, owner, data) {
    this.shares.set(id, { owner, data, at: Date.now() });
  }
  async getShare(id) {
    const x = this.shares.get(id);
    return x ? x.data : null;
  }
  async countShares(owner) {
    return [...this.shares.values()].filter((x) => x.owner === owner && x.at > Date.now() - 86400e3).length;
  }
  async init() {}
  async getDoc(userId) {
    const d = this.docs.get(userId);
    return d ? JSON.parse(JSON.stringify(d)) : null;
  }
  async putDoc(userId, doc) {
    this.docs.set(userId, JSON.parse(JSON.stringify(doc)));
    this.touched.set(userId, Date.now());
  }
  async setJobs(userId, jobs) {
    for (const k of [...this.jobs.keys()]) if (k.startsWith(`${userId}|`)) this.jobs.delete(k);
    for (const j of jobs) this.jobs.set(`${userId}|${j.itemId}`, { userId, itemId: j.itemId, due: j.due });
  }
  async dueJobs(now, limit) {
    return [...this.jobs.values()].filter((j) => j.due <= now).sort((a, b) => a.due - b.due).slice(0, limit).map(({ userId, itemId }) => ({ userId, itemId }));
  }
  async activeUsers(sinceMs) {
    return [...this.touched.entries()].filter(([, t]) => t > sinceMs).map(([u]) => u);
  }
  async addPush(sub, userId, device) {
    this.push.set(sha(sub.endpoint), { sub, userId: userId || null, device: device || null });
  }
  async dropPush(endpoint) {
    this.push.delete(sha(endpoint));
  }
  async pushFor({ userId, device }) {
    return [...this.push.values()].filter((p) => (userId ? p.userId === userId : !p.userId && p.device === device)).map((p) => p.sub);
  }
  async deleteUser(userId) {
    this.docs.delete(userId);
    await this.setJobs(userId, []);
    for (const [k, p] of this.push) if (p.userId === userId) this.push.delete(k);
  }
}

// ---------------------------------------------------------------- the service

/**
 * @param {object} o
 * @param {Function} o.bad, o.send, o.readJson, o.clientIp
 * @param {object} o.auth            the accounts service (userOf, requireUser)
 * @param {Function} o.vapid         async () -> {publicKey, privateKey, subject}
 * @param {Function} o.startTask     async ({agent,title,goal,ctx,ip,owner}) -> {id, token, title}
 * @param {Function} o.proactive     async ({agent, memory, settings, now}) -> text or ''
 * @param {Function} [o.webpush]     the web-push module (tests pass a fake)
 * @param {Function} [o.deviceOf]    req -> hashed device id or ''
 */
function createUserData(o) {
  const { bad, send, readJson } = o;
  const webpush = o.webpush || require('web-push');
  let store = null;
  let ready = false;
  let lastTick = 0;
  let ticking = null;
  const locks = new Map(); // userId -> promise chain, so merges never interleave

  async function init(pool, prefix) {
    store = pool ? new PgUserData(pool, prefix) : new MemoryUserData();
    try {
      await store.init();
      ready = true;
    } catch (e) {
      ready = false;
      console.error(`User data unavailable: ${e.message}`);
    }
    return ready;
  }

  function need() {
    if (!store || !ready) throw Object.assign(bad('সিঙ্ক এখন বন্ধ আছে, একটু পরে আবার চেষ্টা করুন। Sync is unavailable right now.', 503), { code: 'sync_unavailable' });
    return store;
  }

  /** Runs fn(doc) for one user with no other change in between; saves when
   * fn returns true. */
  function withDoc(userId, fn) {
    const prev = locks.get(userId) || Promise.resolve();
    const next = prev.catch(() => {}).then(async () => {
      const s = need();
      const doc = (await s.getDoc(userId)) || { items: {}, settings: { ...DEFAULT_SETTINGS }, meta: {} };
      doc.items ||= {};
      doc.meta ||= {};
      doc.settings = cleanSettings(null, doc.settings);
      const out = await fn(doc);
      if (out && out.save) {
        pruneDoc(doc);
        await s.putDoc(userId, doc);
        if (out.jobs) await s.setJobs(userId, jobsOf(doc));
      }
      return out && 'value' in out ? out.value : doc;
    });
    locks.set(userId, next);
    next.finally(() => {
      if (locks.get(userId) === next) locks.delete(userId);
    });
    return next;
  }

  function jobsOf(doc) {
    const out = [];
    for (const it of Object.values(doc.items)) {
      const due = dueOf(it);
      if (due) out.push({ itemId: it.id, due });
    }
    return out;
  }

  const view = (doc) => ({ items: Object.values(doc.items), settings: doc.settings, time: Date.now() });

  async function getSync(req, res) {
    const { user } = await o.auth.requireUser(req);
    const doc = await withDoc(user.id, () => null);
    return send(res, 200, view(doc));
  }

  async function postSync(req, res) {
    const { user } = await o.auth.requireUser(req);
    const body = await readJson(req);
    const items = Array.isArray(body.items) ? body.items.slice(0, MAX_ITEMS) : [];
    const doc = await withDoc(user.id, (d) => {
      const changed = mergeItems(d, items);
      let sChanged = false;
      if (body.settings && typeof body.settings === 'object') {
        const next = cleanSettings(body.settings, d.settings);
        sChanged = JSON.stringify(next) !== JSON.stringify(d.settings);
        d.settings = next;
      }
      d.meta.lastSyncAt = Date.now();
      return { save: true, jobs: changed };
    });
    return send(res, 200, view(doc));
  }

  // ------------------------------------------------ push

  let vapidSet = '';
  async function vapid() {
    const v = await o.vapid();
    if (!v || !v.publicKey || !v.privateKey) throw bad('Push is not set up on the server.', 503);
    if (vapidSet !== v.publicKey) {
      webpush.setVapidDetails(v.subject || 'mailto:admin@banglaai.cloud', v.publicKey, v.privateKey);
      vapidSet = v.publicKey;
    }
    return v;
  }

  function cleanSub(s) {
    if (!s || typeof s !== 'object') return null;
    const endpoint = String(s.endpoint || '');
    let u;
    try {
      u = new URL(endpoint);
    } catch {
      return null;
    }
    if (u.protocol !== 'https:' || endpoint.length > 1000) return null;
    const keys = s.keys && typeof s.keys === 'object' ? s.keys : {};
    const p256dh = String(keys.p256dh || '');
    const authKey = String(keys.auth || '');
    if (!/^[A-Za-z0-9_=-]{40,200}$/.test(p256dh) || !/^[A-Za-z0-9_=-]{10,60}$/.test(authKey)) return null;
    return { endpoint, keys: { p256dh, auth: authKey } };
  }

  async function subscribe(req, res) {
    const body = await readJson(req);
    const sub = cleanSub(body.subscription);
    if (!sub) throw bad('That push subscription is not valid.');
    const user = await o.auth.userOf(req);
    const device = o.deviceOf ? o.deviceOf(req) : '';
    if (!user && !device) throw bad('Sign in, or send this device id, to get notifications.');
    await need().addPush(sub, user && user.id, device);
    return send(res, 200, { ok: true, signedIn: Boolean(user) });
  }

  async function unsubscribe(req, res) {
    const body = await readJson(req);
    if (body.endpoint) await need().dropPush(String(body.endpoint));
    return send(res, 200, { ok: true });
  }

  /** Sends one notification to every subscription of a user or a device.
   * Returns how many went out. Dead subscriptions are removed. */
  async function notify(to, payload) {
    if (!store || !ready) return 0;
    let subs;
    try {
      await vapid();
      subs = await store.pushFor(to);
    } catch (e) {
      console.error(`Push skipped: ${e.message}`);
      return 0;
    }
    let sent = 0;
    const body = JSON.stringify({ title: 'Bangla AI', ...payload });
    for (const sub of subs) {
      try {
        await webpush.sendNotification(sub, body, { TTL: 24 * 3600, urgency: 'high' });
        sent += 1;
      } catch (e) {
        if (e && (e.statusCode === 404 || e.statusCode === 410)) await store.dropPush(sub.endpoint).catch(() => {});
        else console.error(`Push failed (${e && e.statusCode}): ${(e && e.message) || e}`);
      }
    }
    return sent;
  }

  async function pushTest(req, res) {
    const user = await o.auth.userOf(req);
    const device = o.deviceOf ? o.deviceOf(req) : '';
    if (!user && !device) throw bad('Sign in first.', 401);
    const sent = await notify(user ? { userId: user.id } : { device }, {
      title: 'Bangla AI',
      body: 'নোটিফিকেশন চালু আছে। Notifications are on.',
      tag: 'test',
      url: '/',
    });
    return send(res, 200, { sent });
  }

  // ------------------------------------------------ the clock

  /** Rings one due reminder: notification, its job as a background task,
   * then the next time (or done). */
  async function runJob({ userId, itemId }) {
    let fire = null;
    await withDoc(userId, (doc) => {
      const it = doc.items[itemId];
      const due = dueOf(it);
      const now = Date.now();
      if (!due || due > now) return { save: true, jobs: true }; // stale job: rebuild
      const d = { ...it.data };
      fire = { ...d, due };
      if (d.repeat && d.repeat !== 'none') d.at = nextAt(due, d.repeat, now, doc.settings.utcOffsetMin);
      else d.done = true;
      d.firedAt = now;
      doc.items[itemId] = { ...it, u: now, data: d };
      return { save: true, jobs: true };
    });
    if (!fire) return false;
    // Skip a reminder that is more than a day late (the server was down).
    if (Date.now() - fire.due > 86400e3) return false;
    await notify({ userId }, {
      title: '⏰ মনে করিয়ে দিচ্ছি',
      body: String(fire.text || '').slice(0, 200),
      tag: `r-${itemId}`,
      url: '/?open=reminders',
      kind: 'reminder',
    });
    if (fire.task && o.startTask) {
      try {
        const doc = await withDoc(userId, () => null);
        const memory = Object.values(doc.items)
          .filter((i) => !i.del && i.kind === 'memory' && (i.data.shared || i.data.agent === fire.agent))
          .map((i) => ({ id: i.id, text: String(i.data.text || ''), shared: Boolean(i.data.shared) }));
        const skills = Object.values(doc.items)
          .filter((i) => !i.del && i.kind === 'skill' && i.data.agent === fire.agent)
          .map((i) => ({ id: i.id, title: String(i.data.title || ''), text: String(i.data.text || '') }));
        const now = new Date(Date.now() + doc.settings.utcOffsetMin * 60e3).toISOString().replace('Z', '').slice(0, 16);
        const t = await o.startTask({
          agent: fire.agent || 'mita',
          title: String(fire.text || '').slice(0, 120),
          goal: String(fire.task),
          ctx: { now, memory, skills },
          ip: `user:${userId}`,
          owner: { userId },
        });
        await putTaskItem(userId, { id: t.id, token: t.token, title: t.title, agent: fire.agent || 'mita', goal: String(fire.task), status: 'queued', created: Date.now(), fromReminder: itemId });
      } catch (e) {
        console.error(`Routine task did not start: ${e.message}`);
      }
    }
    return true;
  }

  /** Puts (or updates) a background task in the user's synced data. */
  async function putTaskItem(userId, data) {
    if (!store || !ready) return;
    await withDoc(userId, (doc) => {
      const old = doc.items[data.id];
      const merged = { ...(old && !old.del ? old.data : {}), ...data };
      doc.items[data.id] = { id: data.id, kind: 'task', u: Date.now(), data: merged };
      return { save: true };
    });
  }

  /** Adds a message from an agent to the user's synced data. */
  async function putMessage(userId, { agent, text, kind = 'proactive' }) {
    const id = newId('msg');
    await withDoc(userId, (doc) => {
      doc.items[id] = { id, kind: 'message', u: Date.now(), data: { id, agent, text, kind, at: Date.now() } };
      return { save: true };
    });
    return id;
  }

  /** A background task finished: tell its owner. */
  async function taskFinished(t) {
    const owner = t.owner || {};
    const ok = t.status === 'done';
    const payload = {
      title: ok ? '✅ কাজ শেষ' : '⚠️ কাজটি শেষ হয়নি',
      body: String(t.title || '').slice(0, 160),
      tag: `t-${t.id}`,
      url: `/?open=task&id=${t.id}`,
      kind: 'task',
    };
    if (owner.userId) {
      await putTaskItem(owner.userId, {
        id: t.id,
        status: t.status,
        result: t.result || '',
        error: t.error || '',
        finished: Date.now(),
      }).catch((e) => console.error(`Task result not synced: ${e.message}`));
      await notify({ userId: owner.userId }, payload);
    } else if (owner.device) {
      await notify({ device: owner.device }, payload);
    }
  }

  /** One proactive message a day, at most, for users who left it on and
   * were active in the last week, between 10 AM and 8 PM their time. */
  async function proactiveRound(now) {
    if (!o.proactive) return 0;
    let sent = 0;
    const users = await store.activeUsers(now - 7 * 86400e3);
    for (const userId of users.slice(0, 50)) {
      let pick = null;
      await withDoc(userId, (doc) => {
        const s = doc.settings;
        if (!s.proactive) return null;
        const local = new Date(now + s.utcOffsetMin * 60e3);
        const hour = local.getUTCHours();
        const day = local.toISOString().slice(0, 10);
        if (hour < 10 || hour >= 20 || doc.meta.proactiveDay === day) return null;
        // Spread users over the day: each gets a fixed hour of their own.
        const myHour = 10 + (parseInt(sha(userId).slice(0, 6), 16) % 9);
        if (hour < myHour) return null;
        doc.meta.proactiveDay = day;
        const counts = {};
        for (const i of Object.values(doc.items)) if (!i.del && i.kind === 'memory') counts[i.data.agent] = (counts[i.data.agent] || 0) + 1;
        const agent = Object.keys(counts).sort((a, b) => counts[b] - counts[a])[0] || 'mita';
        const memory = Object.values(doc.items)
          .filter((i) => !i.del && i.kind === 'memory' && (i.data.shared || i.data.agent === agent))
          .map((i) => String(i.data.text || ''))
          .slice(-30);
        pick = { agent, memory, settings: s, now: local.toISOString().slice(0, 16) };
        return { save: true };
      });
      if (!pick || !pick.memory.length) continue;
      try {
        const text = String((await o.proactive(pick)) || '').trim();
        if (!text) continue;
        await putMessage(userId, { agent: pick.agent, text: text.slice(0, 1200) });
        await notify({ userId }, { title: 'Bangla AI', body: text.slice(0, 160), tag: 'proactive', url: `/?open=agent&id=${pick.agent}`, kind: 'message' });
        sent += 1;
      } catch (e) {
        console.error(`Proactive message failed: ${e.message}`);
      }
    }
    return sent;
  }

  /** Runs everything that is due. Safe to call often and by anyone: it only
   * does work whose time has come, and at most once every 20 seconds. */
  async function tick({ force = false } = {}) {
    if (!store || !ready) return { skipped: 'not ready' };
    const now = Date.now();
    if (ticking) return ticking;
    if (!force && now - lastTick < TICK_MIN_GAP_MS) return { skipped: 'too soon' };
    lastTick = now;
    ticking = (async () => {
      let reminders = 0;
      let proactive = 0;
      try {
        const jobs = await store.dueJobs(now, MAX_JOBS_PER_TICK);
        for (const j of jobs) {
          try {
            if (await runJob(j)) reminders += 1;
          } catch (e) {
            console.error(`Reminder ${j.itemId} failed: ${e.message}`);
          }
        }
        // Proactive messages at most every 10 minutes.
        if (force || now - (tick.lastProactive || 0) > 10 * 60e3) {
          tick.lastProactive = now;
          proactive = await proactiveRound(now);
        }
      } finally {
        ticking = null;
      }
      return { reminders, proactive, at: new Date(now).toISOString() };
    })();
    return ticking;
  }

  async function deleteUser(userId) {
    if (!store || !ready) return;
    await store.deleteUser(userId);
  }

  // ------------------------------------------------ share links
  // A page or document the user chose to share gets a public, unguessable
  // link: ${PUBLIC_URL}/s/<id>. Pages are served in a sandbox (no scripts
  // can reach the site), documents as plain readable text.

  const escapeHtml = (t) => String(t).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

  async function share(req, res) {
    const user = await o.auth.userOf(req);
    const device = o.deviceOf ? o.deviceOf(req) : '';
    const owner = user ? `u:${user.id}` : device ? `d:${device}` : '';
    if (!owner) throw bad('Sign in, or send this device id, to share.', 401);
    const body = await readJson(req);
    const kind = body.kind === 'page' ? 'page' : 'document';
    const title = String(body.title || '').trim().slice(0, 120) || 'Bangla AI';
    const content = typeof body.content === 'string' ? body.content.slice(0, 400000) : '';
    if (!content.trim()) throw bad('Nothing to share.');
    if ((await need().countShares(owner)) >= 100) throw bad('Too many shares today.', 429);
    const id = crypto.randomBytes(12).toString('base64url');
    await store.putShare(id, owner, { kind, title, content, at: Date.now() });
    const base = String(process.env.PUBLIC_URL || 'https://ai.banglaai.cloud').replace(/\/+$/, '');
    return send(res, 200, { url: `${base}/s/${id}` });
  }

  async function showShare(res, id) {
    const d = store && ready ? await store.getShare(id) : null;
    if (!d) {
      res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
      return res.end('Not found');
    }
    const headers = {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'public, max-age=300',
      'X-Content-Type-Options': 'nosniff',
      'Referrer-Policy': 'no-referrer',
    };
    if (d.kind === 'page') {
      // Its own origin-less sandbox: it can draw, it cannot touch the site.
      headers['Content-Security-Policy'] = "sandbox allow-popups allow-popups-to-escape-sandbox; default-src 'none'; img-src * data:; style-src 'unsafe-inline' *; font-src * data:; media-src * data:";
      res.writeHead(200, headers);
      return res.end(d.content);
    }
    headers['Content-Security-Policy'] = "default-src 'none'; style-src 'unsafe-inline'; img-src * data:";
    res.writeHead(200, headers);
    return res.end(`<!doctype html><html lang="bn"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${escapeHtml(d.title)}</title>
<style>body{margin:0;background:#f7f5ef;color:#14211a;font:17px/1.7 "Noto Sans Bengali",system-ui,sans-serif}main{max-width:760px;margin:0 auto;padding:28px 20px 60px}h1{font-size:26px;line-height:1.3}pre{white-space:pre-wrap;font:inherit}footer{margin-top:40px;color:#5b6b62;font-size:13px}</style></head>
<body><main><h1>${escapeHtml(d.title)}</h1><pre>${escapeHtml(d.content)}</pre><footer>Bangla AI</footer></main></body></html>`);
  }

  async function route(req, res, p, m) {
    if (p === '/v1/share' && m === 'POST') return await share(req, res), true;
    const sm = p.match(/^\/s\/([A-Za-z0-9_-]{16})$/);
    if (sm && m === 'GET') return await showShare(res, sm[1]), true;
    if (p === '/v1/sync' && m === 'GET') return await getSync(req, res), true;
    if (p === '/v1/sync' && m === 'POST') return await postSync(req, res), true;
    if (p === '/v1/push/key' && m === 'GET') {
      const v = await vapid();
      return send(res, 200, { publicKey: v.publicKey }), true;
    }
    if (p === '/v1/push/subscribe' && m === 'POST') return await subscribe(req, res), true;
    if (p === '/v1/push/unsubscribe' && m === 'POST') return await unsubscribe(req, res), true;
    if (p === '/v1/push/test' && m === 'POST') return await pushTest(req, res), true;
    if (p === '/v1/cron/tick' && (m === 'GET' || m === 'POST')) return send(res, 200, await tick()), true;
    return false;
  }

  return {
    init,
    route,
    tick,
    notify,
    taskFinished,
    putMessage,
    putTaskItem,
    deleteUser,
    get ready() {
      return ready;
    },
    _store: () => store,
  };
}

module.exports = { createUserData, nextAt, looksSecret, cleanItem, mergeItems, DEFAULT_SETTINGS };
