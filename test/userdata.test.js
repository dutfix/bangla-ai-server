'use strict';

// Sync, push, server-side reminders and routines, proactive messages, the
// vault and approval cards. Runs on memory.
const test = require('node:test');
const assert = require('node:assert');
const http = require('node:http');
const { createUserData, nextAt, looksSecret } = require('../userdata');
const { createApps } = require('../apps');

function bad(message, status = 400) {
  return Object.assign(new Error(message), { status });
}
function send(res, status, body) {
  res.writeHead(status, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(body));
}
function readJson(req) {
  return new Promise((resolve) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => resolve(chunks.length ? JSON.parse(Buffer.concat(chunks).toString()) : {}));
  });
}
// Signed in as whoever the x-user header names.
const auth = {
  userOf: async (req) => (req.headers['x-user'] ? { id: req.headers['x-user'], email: `${req.headers['x-user']}@x.test` } : null),
  requireUser: async (req) => {
    if (!req.headers['x-user']) throw bad('Sign in first.', 401);
    return { user: { id: req.headers['x-user'], email: `${req.headers['x-user']}@x.test` } };
  },
};

const pushed = [];
const fakePush = {
  setVapidDetails() {},
  async sendNotification(sub, body) {
    if (sub.endpoint.includes('gone')) throw Object.assign(new Error('gone'), { statusCode: 410 });
    pushed.push({ endpoint: sub.endpoint, ...JSON.parse(body) });
  },
};
const started = [];

async function makeServer({ googleFetch } = {}) {
  const ud = createUserData({
    bad,
    send,
    readJson,
    auth,
    webpush: fakePush,
    vapid: async () => ({ publicKey: 'BPUB', privateKey: 'priv' }),
    deviceOf: (req) => req.headers['x-device'] || '',
    startTask: async (o) => {
      started.push(o);
      return { id: `t${started.length}`, token: 'tok', title: o.title };
    },
    proactive: async ({ agent, memory }) => `হাই! ${agent} ${memory.length}`,
  });
  await ud.init(null);
  const apps = createApps({ env: { GOOGLE_CLIENT_ID: 'cid', GOOGLE_CLIENT_SECRET: 'cs', PUBLIC_URL: 'https://ai.example.test' }, secret: 's', bad, send, readJson, auth, fetch: googleFetch });
  await apps.init(null);
  const server = http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://x');
    try {
      if (await apps.route(req, res, url.pathname, req.method, url)) return;
      if (await ud.route(req, res, url.pathname, req.method)) return;
      send(res, 404, { error: 'nf' });
    } catch (e) {
      send(res, e.status || 500, { error: e.message, code: e.code });
    }
  });
  await new Promise((r) => server.listen(0, r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = async (path, { user, device, body, method } = {}) => {
    const r = await fetch(base + path, {
      method: method || (body ? 'POST' : 'GET'),
      headers: { 'Content-Type': 'application/json', ...(user ? { 'x-user': user } : {}), ...(device ? { 'x-device': device } : {}) },
      body: body ? JSON.stringify(body) : undefined,
    });
    return { status: r.status, body: await r.json() };
  };
  return { ud, apps, server, call };
}

const SUB = (e) => ({ endpoint: `https://push.example.test/${e}`, keys: { p256dh: 'B'.repeat(87), auth: 'a'.repeat(22) } });

test('sync needs an account, merges newest edits, keeps deletions and refuses secrets in memory', async () => {
  const { server, call } = await makeServer();
  try {
    assert.equal((await call('/v1/sync')).status, 401);
    const t0 = Date.now();
    let r = await call('/v1/sync', {
      user: 'u1',
      body: {
        items: [
          { id: 'm1', kind: 'memory', u: t0, data: { text: 'নাম দারায়', agent: 'mita', shared: true } },
          { id: 'm2', kind: 'memory', u: t0, data: { text: 'my password is hunter2', agent: 'mita' } },
          { id: 'm3', kind: 'memory', u: t0, data: { text: 'card 4111 1111 1111 1111', agent: 'mita' } },
          { id: 'n1', kind: 'note', u: t0, data: { title: 'Plan', content: 'v1' } },
        ],
        settings: { proactive: false, improveModels: true },
      },
    });
    assert.equal(r.status, 200);
    const ids = r.body.items.map((i) => i.id).sort();
    assert.deepEqual(ids, ['m1', 'n1']);
    assert.equal(r.body.settings.proactive, false);
    assert.equal(r.body.settings.improveModels, true);
    // A second device: an older edit loses, a newer edit and a deletion win.
    r = await call('/v1/sync', {
      user: 'u1',
      body: { items: [{ id: 'n1', kind: 'note', u: t0 - 5, data: { title: 'Plan', content: 'old' } }, { id: 'm1', kind: 'memory', u: t0 + 5, del: true }] },
    });
    const n1 = r.body.items.find((i) => i.id === 'n1');
    assert.equal(n1.data.content, 'v1');
    assert.equal(r.body.items.find((i) => i.id === 'm1').del, true);
    r = await call('/v1/sync', { user: 'u1', body: { items: [{ id: 'n1', kind: 'note', u: t0 + 10, data: { title: 'Plan', content: 'v2' } }] } });
    assert.equal(r.body.items.find((i) => i.id === 'n1').data.content, 'v2');
    // Another user sees nothing of it.
    r = await call('/v1/sync', { user: 'u2' });
    assert.equal(r.body.items.length, 0);
  } finally {
    server.close();
  }
});

test('a due reminder rings on the server, repeats, and a routine starts its job and reports back', async () => {
  pushed.length = 0;
  started.length = 0;
  const { ud, server, call } = await makeServer();
  try {
    assert.equal((await call('/v1/push/subscribe', { user: 'u3', body: { subscription: SUB('phone') } })).status, 200);
    await call('/v1/push/subscribe', { user: 'u3', body: { subscription: SUB('gone') } });
    const now = Date.now();
    await call('/v1/sync', {
      user: 'u3',
      body: {
        items: [
          { id: 'r1', kind: 'reminder', u: now, data: { text: 'ওষুধ খান', at: now - 1000, repeat: 'daily', agent: 'mita' } },
          { id: 'r2', kind: 'reminder', u: now, data: { text: 'খবর', at: now - 2000, repeat: 'none', agent: 'onnesha', task: 'Top 5 Bangladesh news' } },
          { id: 'r3', kind: 'reminder', u: now, data: { text: 'later', at: now + 3600e3, repeat: 'none' } },
        ],
      },
    });
    const out = await ud.tick({ force: true });
    assert.equal(out.reminders, 2);
    const bodies = pushed.map((p) => p.body);
    assert.ok(bodies.includes('ওষুধ খান') && bodies.includes('খবর'));
    assert.ok(!bodies.includes('later'));
    assert.equal(started.length, 1);
    assert.equal(started[0].goal, 'Top 5 Bangladesh news');
    assert.deepEqual(started[0].owner, { userId: 'u3' });
    const r = await call('/v1/sync', { user: 'u3' });
    const r1 = r.body.items.find((i) => i.id === 'r1').data;
    assert.ok(r1.at > now && r1.at - (now - 1000) === 86400e3, 'daily reminder moved one day on');
    assert.equal(r.body.items.find((i) => i.id === 'r2').data.done, true);
    assert.ok(r.body.items.find((i) => i.id === 't1' && i.kind === 'task'));
    // The dead subscription was removed: the next notification only reaches the phone.
    pushed.length = 0;
    await ud.taskFinished({ id: 't1', status: 'done', title: 'খবর', result: '১. ...', owner: { userId: 'u3' } });
    assert.equal(pushed.length, 1);
    assert.match(pushed[0].url, /open=task/);
    const after = await call('/v1/sync', { user: 'u3' });
    const t1 = after.body.items.find((i) => i.id === 't1').data;
    assert.equal(t1.status, 'done');
    assert.equal(t1.result, '১. ...');
    // Nothing is due now: a second tick does nothing.
    assert.equal((await ud.tick({ force: true })).reminders, 0);
  } finally {
    server.close();
  }
});

test('a signed-out device gets its own task notifications only', async () => {
  pushed.length = 0;
  const { ud, server, call } = await makeServer();
  try {
    assert.equal((await call('/v1/push/subscribe', { body: { subscription: SUB('anon') } })).status, 400);
    assert.equal((await call('/v1/push/subscribe', { device: 'dev1', body: { subscription: SUB('anon') } })).status, 200);
    await ud.taskFinished({ id: 'tx', status: 'done', title: 'research', owner: { device: 'dev2' } });
    assert.equal(pushed.length, 0);
    await ud.taskFinished({ id: 'tx', status: 'done', title: 'research', owner: { device: 'dev1' } });
    assert.equal(pushed.length, 1);
  } finally {
    server.close();
  }
});

test('one proactive message a day at most, only when it is on', async () => {
  pushed.length = 0;
  const { ud, server, call } = await makeServer();
  try {
    // UTC offset chosen so it is mid-afternoon for the user right now.
    const h = new Date().getUTCHours();
    const offset = (((19 - h) % 24) + 24) % 24 * 60;
    const off = offset > 14 * 60 ? offset - 24 * 60 : offset;
    await call('/v1/sync', { user: 'p1', body: { items: [{ id: 'm1', kind: 'memory', u: Date.now(), data: { text: 'likes cricket', agent: 'rongon' } }], settings: { utcOffsetMin: off } } });
    await call('/v1/sync', { user: 'p2', body: { items: [{ id: 'm1', kind: 'memory', u: Date.now(), data: { text: 'x', agent: 'mita' } }], settings: { utcOffsetMin: off, proactive: false } } });
    await ud.tick({ force: true });
    await ud.tick({ force: true });
    const p1 = (await call('/v1/sync', { user: 'p1' })).body.items.filter((i) => i.kind === 'message');
    const p2 = (await call('/v1/sync', { user: 'p2' })).body.items.filter((i) => i.kind === 'message');
    assert.equal(p1.length, 1);
    assert.equal(p1[0].data.agent, 'rongon');
    assert.equal(p2.length, 0);
  } finally {
    server.close();
  }
});

test('work-day reminders skip Friday and Saturday', () => {
  // 2026-11-12 is a Thursday. 08:00 Dhaka = 02:00 UTC.
  const thu = Date.UTC(2026, 10, 12, 2, 0);
  const next = nextAt(thu, 'weekdays', thu + 1000, 360);
  assert.equal(new Date(next).toISOString(), '2026-11-15T02:00:00.000Z'); // Sunday
  assert.equal(looksSecret('আমার পাসওয়ার্ড abc'), true);
  assert.equal(looksSecret('I like tea'), false);
});

test('vault keeps passwords encrypted and per user', async () => {
  const { apps, server, call } = await makeServer();
  try {
    let r = await call('/v1/vault', { user: 'v1', body: { site: 'https://www.example.com/login', username: 'daray', password: 's3cret!' } });
    assert.equal(r.status, 200);
    assert.equal(r.body.login.site, 'www.example.com');
    assert.equal(r.body.login.password, undefined);
    const id = r.body.login.id;
    r = await call('/v1/vault', { user: 'v1' });
    assert.equal(r.body.logins.length, 1);
    assert.ok(!JSON.stringify(r.body).includes('s3cret'));
    assert.equal((await call(`/v1/vault/${id}/reveal`, { user: 'v2', body: {} })).status, 404);
    r = await call(`/v1/vault/${id}/reveal`, { user: 'v1', body: {} });
    assert.equal(r.body.password, 's3cret!');
    const box = apps._seal('x');
    assert.ok(!box.includes('x') || box.startsWith('v1.'));
    assert.equal((await call(`/v1/vault/${id}/delete`, { user: 'v1', body: {} })).status, 200);
    assert.equal((await call('/v1/vault', { user: 'v1' })).body.logins.length, 0);
  } finally {
    server.close();
  }
});

test('an email is only sent after the user approves its card', async () => {
  const sent = [];
  const googleFetch = async (url, opts = {}) => {
    const u = String(url);
    if (u.includes('oauth2.googleapis.com/token')) {
      const b = new URLSearchParams(String(opts.body));
      if (b.get('grant_type') === 'authorization_code') {
        return new Response(JSON.stringify({ access_token: 'at', refresh_token: 'rt', expires_in: 3600, scope: 'openid email https://www.googleapis.com/auth/gmail.readonly https://www.googleapis.com/auth/gmail.send' }));
      }
      return new Response(JSON.stringify({ access_token: 'at2', expires_in: 3600 }));
    }
    if (u.includes('userinfo')) return new Response(JSON.stringify({ email: 'g@x.test' }));
    if (u.includes('/messages/send')) {
      sent.push(JSON.parse(opts.body));
      return new Response(JSON.stringify({ id: 'sent1' }));
    }
    throw new Error(`unexpected ${u}`);
  };
  const { apps, server, call } = await makeServer({ googleFetch });
  try {
    let r = await call('/v1/apps', { user: 'g1' });
    assert.equal(r.body.google.configured, true);
    assert.equal(r.body.google.connected, false);
    r = await call('/v1/apps/google/start', { user: 'g1', body: { services: ['gmail'] } });
    const state = new URL(r.body.url).searchParams.get('state');
    assert.match(r.body.url, /gmail\.send/);
    const cb = await fetch(`http://127.0.0.1:${server.address().port}/apps/google/callback?code=c&state=${encodeURIComponent(state)}`);
    assert.equal(cb.status, 200);
    r = await call('/v1/apps', { user: 'g1' });
    assert.equal(r.body.google.connected, true);
    assert.deepEqual(r.body.google.services, ['gmail']);
    assert.deepEqual(apps.toolsFor(r.body.google.services).map((t) => t.function.name), ['gmail_search', 'gmail_read', 'gmail_send']);

    const out = await apps.runTool('gmail_send', { to: 'friend@x.test', subject: 'হ্যালো', body: 'কেমন আছ?' }, { userId: 'g1', agent: { id: 'mita' } });
    assert.equal(out.result.pending_approval, true);
    assert.equal(out.action.action, 'approval');
    assert.equal(sent.length, 0, 'nothing sent before approval');
    const id = out.action.id;
    // Someone else cannot approve it.
    assert.equal((await call(`/v1/apps/actions/${id}`, { user: 'g2', body: { decision: 'approve' } })).status, 404);
    r = await call(`/v1/apps/actions/${id}`, { user: 'g1', body: { decision: 'approve' } });
    assert.equal(r.body.action.status, 'done');
    assert.equal(sent.length, 1);
    // Approving twice does not send twice.
    await call(`/v1/apps/actions/${id}`, { user: 'g1', body: { decision: 'approve' } });
    assert.equal(sent.length, 1);
    // A declined card sends nothing.
    const out2 = await apps.runTool('gmail_send', { to: 'friend@x.test', subject: 's', body: 'b' }, { userId: 'g1', agent: { id: 'mita' } });
    r = await call(`/v1/apps/actions/${out2.action.id}`, { user: 'g1', body: { decision: 'decline' } });
    assert.equal(r.body.action.status, 'declined');
    assert.equal(sent.length, 1);
  } finally {
    server.close();
  }
});
