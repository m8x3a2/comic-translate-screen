// Comic Translate Screen: the extension's side of the chat sites.
//
// Connects to the program on this computer (ws://127.0.0.1:<port>/cts) and
// does what it asks in one tab of a window of its own: open a page of the
// chat site, call the page agent (agent.js, the same one as in the
// program's own window), show or minimise the window. It never touches the
// user's other tabs.
//
// Safety:
// - The code (port and secret) never goes over the connection. Each side
//   proves it knows the secret (HMAC-SHA-256 over both sides' random
//   numbers), the program first: something else listening on the port gets
//   nothing, and the extension takes no request before the program proved
//   itself. After that every message both ways is sealed (signed with a key
//   of this connection, numbered): one put in, changed or played again ends
//   the connection.
// - The agent runs in the extension's isolated world: the page's scripts
//   cannot reach it or put something in its place.
// - Before a request goes into the page, the tab's document (as the browser
//   reports it) must be on one of the recipe's sites, and the agent is called
//   in exactly that document.
// - Sites: Google and this computer from the start; any other one only
//   after the user allowed it in the extension's window.
'use strict';

let socket = null;
let work = null; // { windowId, tabId }

const enc = new TextEncoder();
const b64 = (bytes) => btoa(String.fromCharCode(...new Uint8Array(bytes)));

async function hmacRaw(secret, text) {
  const key = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return crypto.subtle.sign('HMAC', key, enc.encode(text));
}

async function hmac(secret, text) {
  return b64(await hmacRaw(secret, text));
}

const unb64 = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));

/** [obj] sealed and numbered, to the program; in the order called. */
function send(ws, session, obj) {
  session.out = session.out.then(async () => {
    const p = JSON.stringify(Object.assign({}, obj, { seq: ++session.sent }));
    const m = b64(await crypto.subtle.sign('HMAC', session.key, enc.encode('ext|' + p)));
    if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ p, m }));
  });
  return session.out;
}

/** A sealed message of the program, or null when its seal or number does not hold. */
async function unseal(session, data) {
  try {
    const env = JSON.parse(data);
    if (typeof env.p !== 'string' || typeof env.m !== 'string') return null;
    if (!(await crypto.subtle.verify('HMAC', session.key, unb64(env.m), enc.encode('app|' + env.p)))) return null;
    const m = JSON.parse(env.p);
    if (m.seq !== session.received + 1) return null;
    session.received = m.seq;
    return m;
  } catch (e) {
    return null;
  }
}

async function setState(state) {
  await chrome.storage.local.set({ state });
}

async function connect() {
  if (socket && (socket.readyState === WebSocket.OPEN || socket.readyState === WebSocket.CONNECTING)) return;
  const { code } = await chrome.storage.local.get('code');
  const m = /^(\d{2,5})-([a-z0-9]{8,64})$/.exec((code || '').trim());
  if (!m) return;
  const [, port, secret] = m;
  let ws;
  try {
    ws = new WebSocket(`ws://127.0.0.1:${port}/cts`);
  } catch (e) {
    return;
  }
  socket = ws;
  const session = {
    secret,
    nonce: b64(crypto.getRandomValues(new Uint8Array(16))),
    trusted: false,
    key: null,
    sent: 0,
    received: 0,
    in: Promise.resolve(),
    out: Promise.resolve(),
  };
  ws.onopen = () =>
    ws.send(
      JSON.stringify({
        type: 'hello',
        nonce: session.nonce,
        version: chrome.runtime.getManifest().version,
        browser: navigator.userAgent,
      }),
    );
  // One message at a time: the seal and the number are checked in order.
  ws.onmessage = (e) => {
    session.in = session.in.then(() => receive(ws, session, e.data));
  };
  ws.onclose = (e) => {
    if (socket === ws) socket = null;
    setState(e.code === 4001 ? 'wrong' : 'waiting');
    // Again soon (the program may be starting or restarting), not only on
    // the next alarm; not with a code the program refused or after another
    // connection took over.
    if (e.code !== 4001 && e.code !== 4002) setTimeout(connect, 2000);
  };
  ws.onerror = () => {};
}

async function receive(ws, session, data) {
  if (session.trusted) {
    const m = await unseal(session, data);
    if (!m) {
      ws.close(4003, 'not sealed');
      return;
    }
    // Not awaited: a long request does not hold up the next message.
    handle(ws, session, m);
    return;
  }
  let m;
  try {
    m = JSON.parse(data);
  } catch (e) {
    ws.close(4001, 'not the program');
    return;
  }
  {
    // The program proves it knows the secret first; anything else ends it.
    const expected = m && m.type === 'challenge' && (await hmac(session.secret, `app|${session.nonce}|${m.nonce}`));
    if (!expected || expected !== m.proof) {
      ws.close(4001, 'not the program');
      return;
    }
    session.key = await crypto.subtle.importKey(
      'raw',
      await hmacRaw(session.secret, `session|${session.nonce}|${m.nonce}`),
      { name: 'HMAC', hash: 'SHA-256' },
      false,
      ['sign', 'verify'],
    );
    session.trusted = true;
    ws.send(JSON.stringify({ type: 'proof', proof: await hmac(session.secret, `ext|${session.nonce}|${m.nonce}`) }));
  }
}

async function handle(ws, session, m) {
  if (m.type === 'welcome') return setState('connected');
  if (m.type === 'ping') return;
  const reply = (body) => send(ws, session, Object.assign({ id: m.id }, body));
  try {
    switch (m.type) {
      case 'open':
        return reply(await open(m.url, m.domains || []));
      case 'call':
        return reply({ ok: true, result: await call(m.method, m.args, m.domains || []) });
      case 'url': {
        const frame = work && (await chrome.webNavigation.getFrame({ tabId: work.tabId, frameId: 0 }).catch(() => null));
        return reply({ ok: true, result: frame ? frame.url : null });
      }
      case 'show': {
        const w = await ensureWork();
        await chrome.windows.update(w.windowId, { focused: true, state: 'normal' });
        await chrome.tabs.update(w.tabId, { active: true });
        return reply({ ok: true, result: null });
      }
      case 'hide': {
        if (work) await chrome.windows.update(work.windowId, { state: 'minimized' }).catch(() => {});
        return reply({ ok: true, result: null });
      }
      default:
        return reply({ ok: false, error: 'unknown request ' + m.type });
    }
  } catch (e) {
    const message = String((e && e.message) || e);
    // A page in the middle of loading cannot run scripts: the program asks again.
    const busy = /Frame|navigat|loading|No tab|showing error page|Cannot access|context|document/i.test(message);
    return reply({ ok: false, busy, notRun: !!(e && e.notRun), error: message });
  }
}

/** Whether [url] is a page of one of [domains] (a domain covers its subdomains). */
function covered(url, domains) {
  let u;
  try {
    u = new URL(url);
  } catch (e) {
    return false;
  }
  if (u.protocol !== 'https:' && !(u.protocol === 'http:' && ['127.0.0.1', 'localhost'].includes(u.hostname))) return false;
  const host = u.hostname.toLowerCase();
  return domains.some((d) => host === d || host.endsWith('.' + d));
}

const originOf = (url) => {
  try {
    const u = new URL(url);
    return `${u.protocol}//${u.hostname}/*`;
  } catch (e) {
    return 'not an address';
  }
};

/** The extension's own tab (a new window when it was closed). */
async function ensureWork(url) {
  if (work) {
    try {
      const tab = await chrome.tabs.get(work.tabId);
      if (tab && tab.windowId === work.windowId) return work;
    } catch (e) {
      // closed
    }
  }
  const w = await chrome.windows.create({ url: url || 'about:blank', focused: false, width: 1100, height: 820 });
  work = { windowId: w.id, tabId: w.tabs[0].id };
  return work;
}

async function open(url, domains) {
  if (!covered(url, domains)) return { ok: false, refused: true, error: 'not a page of the recipe: ' + originOf(url) };
  const origin = originOf(url);
  if (!(await chrome.permissions.contains({ origins: [origin] }))) {
    // The user allows a new site in the extension's window (a click there).
    const { pending = [] } = await chrome.storage.local.get('pending');
    if (!pending.includes(origin)) await chrome.storage.local.set({ pending: [...pending, origin] });
    return { ok: false, permission: origin, error: 'the site is not allowed in the extension: ' + origin };
  }
  const had = work;
  const w = await ensureWork(url);
  if (had) await chrome.tabs.update(w.tabId, { url });
  return { ok: true, result: null };
}

/** An error before the request reached the page: asking again is safe. */
function notRun(message) {
  const e = new Error(message);
  e.notRun = true;
  return e;
}

async function call(method, args, domains) {
  if (!work) throw notRun('No tab yet');
  // The document the tab shows now, as the browser knows it: the request goes
  // only there, and only on the recipe's sites.
  let target;
  try {
    const frame = await chrome.webNavigation.getFrame({ tabId: work.tabId, frameId: 0 });
    if (!frame || !covered(frame.url, domains)) {
      throw notRun('the tab is not on the site (loading or left): ' + (frame ? originOf(frame.url) : 'none'));
    }
    target = { tabId: work.tabId, documentIds: [frame.documentId] };
    const [{ result: present } = {}] = await chrome.scripting.executeScript({ target, func: () => !!globalThis.__cts });
    if (!present) await chrome.scripting.executeScript({ target, files: ['agent.js'] });
  } catch (e) {
    throw e && e.notRun ? e : notRun(String((e && e.message) || e));
  }
  const [{ result } = {}] = await chrome.scripting.executeScript({
    target,
    func: (m, a) => globalThis.__cts[m](a),
    args: [method, args],
  });
  return result === undefined ? null : result;
}

chrome.tabs.onRemoved.addListener((tabId) => {
  if (work && work.tabId === tabId) work = null;
});
chrome.runtime.onMessage.addListener((m) => {
  if (m && m.type === 'reconnect') {
    if (socket) socket.close();
    socket = null;
    connect();
  }
});
chrome.runtime.onStartup.addListener(connect);
chrome.runtime.onInstalled.addListener(connect);
chrome.alarms.create('cts-connect', { periodInMinutes: 0.5 });
chrome.alarms.onAlarm.addListener(connect);
connect();
