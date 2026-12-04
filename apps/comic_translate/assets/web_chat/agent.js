// Comic Translate Screen: the page agent of the web chat translator.
//
// Runs the steps of a site recipe (docs/WEB_CHAT.ru.md) in the page of a
// chat site: finds the chat's field, puts the pictures and the prompt in,
// sends, waits for the whole answer and reads it. The same file runs in the
// program's browser window (WebView2) and, through the extension, in the
// user's Chrome or Edge.
//
// The agent keeps no timers of its own: browsers slow the timers of hidden
// tabs and windows down to once a minute. The program calls step() a few
// times a second and keeps the state between the calls ("memo"), so a step
// also survives the page loading anew after "send".
//
// No innerHTML anywhere: sites such as Google enforce Trusted Types.
(() => {
  'use strict';
  const VERSION = 1;
  if (window.__cts && window.__cts.version >= VERSION) return;

  // Where this document is, taken before the page's own scripts run (the
  // program puts the agent into a document first), and the built-in
  // methods the check uses: what the page changes later cannot make another
  // site look like the recipe's one.
  const callOf = Function.prototype.call;
  const bindTo = (f) => callOf.bind(f);
  const sliceOf = bindTo(String.prototype.slice);
  const lowerOf = bindTo(String.prototype.toLowerCase);
  const hostnameOf = bindTo(Object.getOwnPropertyDescriptor(URL.prototype, 'hostname').get);
  const NewUrl = URL;
  const Str = String;
  const HOST = lowerOf(location.hostname);
  // The exact address (scheme, host, port) the permission to send names.
  const ORIGIN = lowerOf(Str(location.origin));
  const WEB = location.protocol === 'https:' || location.protocol === 'http:';
  // For "transfer the sign-in", taken before the page's scripts too.
  const setCookie = bindTo(Object.getOwnPropertyDescriptor(Document.prototype, 'cookie').set);
  const getCookie = bindTo(Object.getOwnPropertyDescriptor(Document.prototype, 'cookie').get);
  const setItem = bindTo(Storage.prototype.setItem);
  const getItem = bindTo(Storage.prototype.getItem);
  const keyOf = bindTo(Storage.prototype.key);
  const lengthOf = bindTo(Object.getOwnPropertyDescriptor(Storage.prototype, 'length').get);
  // Pages without storage (sandboxed, data:) refuse even to show it.
  let pageStorage = null;
  try {
    pageStorage = window.localStorage;
  } catch (e) {
    pageStorage = null;
  }
  const NewDate = Date;
  const toUtc = bindTo(Date.prototype.toUTCString);
  const testOf = bindTo(RegExp.prototype.test);
  const indexOf = bindTo(String.prototype.indexOf);

  /** The recipe's sites: as the program sends them, else from the recipe. */
  function domainsOf(args) {
    if (args.domains) return args.domains;
    const recipe = args.recipe || {};
    if (recipe.domains) return recipe.domains;
    try {
      return [hostnameOf(new NewUrl(Str(recipe.start)))];
    } catch (e) {
      return [];
    }
  }

  /** Whether [host] is [domain] or under it. */
  const under = (host, domain) =>
    host === domain || (host.length > domain.length && sliceOf(host, host.length - domain.length - 1) === '.' + domain);

  /** Whether this document is at one of [origins] exactly. */
  function allowedHere(origins) {
    for (let i = 0; i < origins.length; i++) if (lowerOf(Str(origins[i])) === ORIGIN) return true;
    return false;
  }

  /** Whether this document is on one of [domains] (a domain covers its subdomains). */
  function onSite(domains) {
    for (let i = 0; i < domains.length; i++) {
      const d = lowerOf(Str(domains[i]));
      if (HOST === d || (HOST.length > d.length && sliceOf(HOST, HOST.length - d.length - 1) === '.' + d)) return true;
    }
    return false;
  }

  // A new id for every document: an answer element of an earlier document
  // cannot be "the same" as one of this one.
  const docId = Math.random().toString(36).slice(2) + Date.now().toString(36);
  const KINDS = new Set(['css', 'aria', 'placeholder', 'text', 'role', 'url', 'auto']);
  const LABEL = /[\[［【]\s*\d{1,4}\s*[-‐‑‒–—―−－]\s*\d{1,4}\s*[\]］】]/g;
  const local = { before: null, beforeDoc: null, banner: null, action: null, files: null, sent: null };

  // ---- Finding elements ----------------------------------------------------

  // Open shadow roots, found once per call of step() (the page may change in
  // between, not during one).
  let shadowRoots = null;
  function roots() {
    if (shadowRoots) return shadowRoots;
    const out = [document];
    const walk = (node) => {
      const walker = document.createTreeWalker(node, NodeFilter.SHOW_ELEMENT);
      for (let n = walker.currentNode; n; n = walker.nextNode()) {
        if (n.shadowRoot) {
          out.push(n.shadowRoot);
          walk(n.shadowRoot);
        }
      }
    };
    walk(document);
    shadowRoots = out;
    return out;
  }

  /** Every element of the document and of its open shadow roots that fits. */
  function deepAll(selector) {
    const out = [];
    for (const root of roots()) {
      let found;
      try {
        found = root.querySelectorAll(selector);
      } catch (e) {
        throw new Error('bad CSS selector: ' + selector);
      }
      for (const el of found) out.push(el);
    }
    return out;
  }

  function visible(el) {
    if (!el || !el.isConnected) return false;
    const r = el.getBoundingClientRect();
    if (r.width < 1 || r.height < 1) return false;
    const cs = getComputedStyle(el);
    return cs.visibility !== 'hidden' && cs.display !== 'none' && Number(cs.opacity) > 0.01;
  }

  function parse(locator) {
    const s = String(locator).trim();
    const m = /^([a-z]+):([\s\S]*)$/.exec(s);
    return m && KINDS.has(m[1]) ? [m[1], m[2].trim()] : ['css', s];
  }

  const lower = (s) => String(s || '').toLowerCase();

  function nameOf(el) {
    const labelled = el.getAttribute('aria-labelledby');
    let byId = '';
    if (labelled) {
      byId = labelled
        .split(/\s+/)
        .map((id) => document.getElementById(id))
        .filter(Boolean)
        .map((n) => n.innerText || n.textContent || '')
        .join(' ');
    }
    return [el.getAttribute('aria-label'), el.getAttribute('title'), byId, el.getAttribute('alt')]
      .filter(Boolean)
      .join(' ')
      .trim();
  }

  function placeholderOf(el) {
    return [el.getAttribute('placeholder'), el.getAttribute('aria-placeholder'), el.getAttribute('data-placeholder')]
      .filter(Boolean)
      .join(' ');
  }

  const EDITABLE =
    'textarea, input:not([type]), input[type=text], input[type=search], [contenteditable=""], ' +
    '[contenteditable=true], [contenteditable=plaintext-only], [role=textbox]';
  const BUTTONS = 'button, [role=button], input[type=submit], input[type=button], a[href]';
  const ROLES = {
    textbox: EDITABLE,
    button: 'button, [role=button], input[type=submit], input[type=button]',
    link: 'a[href], [role=link]',
  };

  function byText(value) {
    const want = lower(value);
    const out = [];
    for (const el of deepAll(BUTTONS + ', label, span, div, p, h1, h2, h3')) {
      const t = lower(el.innerText || el.textContent);
      if (t.includes(want)) out.push(el);
    }
    // The innermost first: a button rather than the page around it.
    return out.filter((el) => !out.some((o) => o !== el && el.contains(o)));
  }

  function autoInput() {
    const all = deepAll(EDITABLE).filter((el) => visible(el) && !el.disabled && !el.readOnly);
    const focused = all.find((el) => el === document.activeElement || el.contains(document.activeElement));
    if (focused) return [focused];
    return all.sort((a, b) => area(b) - area(a)).slice(0, 1);
  }

  const area = (el) => {
    const r = el.getBoundingClientRect();
    return r.width * r.height;
  };

  // Whole words only ("go" is no part of "Google products"); never a
  // button of feedback, menus, products or settings.
  const SEND_NAME = /\b(send|submit|ask)\b|отправ|спрос|送信|发送|전송/i;
  const NOT_SEND = /feedback|отзыв|product|продукт|menu|меню|setting|настро|share|поделит|apps|приложени/i;
  // Never a link (by tag or role), nor anything in the page's navigation,
  // menus or side panels.
  const NOT_SEND_PLACE = 'nav, [role=navigation], [role=menu], [role=menubar], aside, header, footer';
  const sendable = (b) =>
    !b.matches('a[href], [role=link]') &&
    !b.closest(NOT_SEND_PLACE) &&
    !NOT_SEND.test(nameOf(b) + ' ' + String(b.innerText || '').slice(0, 60));

  /** The block above [n], across a shadow root's boundary too. */
  const up = (n) => n.parentElement || (n.parentNode && n.parentNode.host) || null;

  /** The block that holds both [a] and [b]. */
  function common(a, b) {
    const above = new Set();
    for (let n = b; n; n = up(n)) above.add(n);
    for (let n = a; n; n = up(n)) if (above.has(n)) return n;
    return null;
  }

  /** How far [el] is from [input] in the page's tree (the levels up to their common block). */
  function treeDistance(input, el) {
    const c = common(input, el);
    let d = 0;
    for (let n = input; n && n !== c; n = up(n)) d++;
    return c ? d : Infinity;
  }

  // Blocks that are parts of a page of their own: a control in one that does
  // not hold the field belongs to that part, not to the field.
  const PAGE_PART =
    'section, article, aside, nav, header, footer, main, form, dialog, [role=region], [role=main], ' +
    '[role=navigation], [role=complementary], [role=banner], [role=contentinfo], [role=form], ' +
    '[role=search], [role=dialog], [role=article], [role=menu], [role=menubar]';

  const isPage = (n) => !n || n === document.body || n === document.documentElement;

  /**
   * Whether [el] belongs with the chat's field [input]: in its form; else no
   * part of the page of its own between [el] and the block they share; and
   * when only the page holds both, [el] lies loose in it or in the block
   * right next to the field's.
   */
  function withField(input, el) {
    if (input.form && el.form === input.form) return true;
    if (input.form && el.form) return false;
    const c = common(input, el);
    if (!c) return false;
    for (let n = up(el); n && n !== c; n = up(n)) if (n.matches(PAGE_PART)) return false;
    if (!isPage(c)) return true;
    const branch = (n) => {
      while (n && up(n) !== c) n = up(n);
      return n;
    };
    const mine = branch(el);
    if (mine === el) return true;
    const theirs = branch(input);
    return mine.nextElementSibling === theirs || mine.previousElementSibling === theirs;
  }

  /** [els] that belong with the chat's field, the nearest first. Without a field: as they are. */
  function nearField(els) {
    const input = autoInput()[0];
    if (!input) return els;
    return els
      .filter((el) => withField(input, el))
      .map((el, i) => [treeDistance(input, el), i, el])
      .sort((a, b) => a[0] - b[0] || a[1] - b[1])
      .map((x) => x[2]);
  }

  /**
   * The chat's send button: by its name, in the field's form, else among the
   * buttons that belong with the field at most six levels above it (the
   * nearest first, then the closest on screen): never one elsewhere on the page.
   */
  function autoSend() {
    const input = autoInput()[0];
    if (!input) return [];
    const named = (b) => visible(b) && sendable(b) && SEND_NAME.test(nameOf(b) + ' ' + (b.innerText || ''));
    if (input.form) {
      const own = deepAll(ROLES.button).filter((b) => b.form === input.form && named(b));
      if (own.length) return own;
    }
    const c = input.getBoundingClientRect();
    const dist = (b) => {
      const r = b.getBoundingClientRect();
      return Math.hypot(r.left + r.width / 2 - (c.left + c.width / 2), r.top + r.height / 2 - (c.top + c.height / 2));
    };
    return deepAll(ROLES.button)
      .filter((b) => named(b) && withField(input, b))
      .map((b) => [treeDistance(input, b), dist(b), b])
      .filter((x) => x[0] <= 6)
      .sort((a, b) => a[0] - b[0] || a[1] - b[1])
      .map((x) => x[2]);
  }

  function autoFile() {
    const all = deepAll('input[type=file]');
    return all.sort((a, b) => Number(/image/.test(b.accept || '')) - Number(/image/.test(a.accept || '')));
  }

  /** The elements [locator] finds (visible ones unless [hidden]). */
  function locate(locator, { hidden = false, marker = null } = {}) {
    const [kind, value] = parse(locator);
    let found;
    switch (kind) {
      case 'css':
        found = deepAll(value);
        break;
      case 'aria': {
        // The exact name first, then one that starts with it, then any that
        // has it ("Send" before "Send feedback").
        const want = lower(value);
        const score = (el) => {
          const n = lower(nameOf(el)).trim();
          return n === want ? 0 : n.startsWith(want) ? 1 : 2;
        };
        found = deepAll('[aria-label], [title], [aria-labelledby], [alt]')
          .filter((el) => lower(nameOf(el)).includes(want))
          .map((el, i) => [score(el), i, el])
          .sort((a, b) => a[0] - b[0] || a[1] - b[1])
          .map((x) => x[2]);
        break;
      }
      case 'placeholder':
        found = deepAll('[placeholder], [aria-placeholder], [data-placeholder]').filter((el) =>
          lower(placeholderOf(el)).includes(lower(value)),
        );
        break;
      case 'text':
        found = byText(value);
        break;
      case 'role':
        found = deepAll(ROLES[value] || `[role="${value}"]`);
        break;
      case 'url':
        return new RegExp(value, 'i').test(location.href) ? [document.documentElement] : [];
      case 'auto':
        if (value === 'input') found = autoInput();
        else if (value === 'send') found = autoSend();
        else if (value === 'file') return autoFile();
        else if (value === 'answer') return answerCandidates(marker).map((c) => c.el);
        else found = [];
        break;
      default:
        found = [];
    }
    return hidden ? found : found.filter(visible);
  }

  /** The first element the first fitting locator of [locators] finds. */
  function find(locators, options = {}) {
    for (const l of [].concat(locators || [])) {
      let els = locate(l, options);
      // Sending is never a link nor a button of feedback or a menu, and it
      // belongs with the chat's field.
      if (options.send) els = nearField(els.filter(sendable));
      if (els.length) return { el: options.last ? els[els.length - 1] : els[0], locator: l };
    }
    return null;
  }

  // ---- The answer ----------------------------------------------------------

  /** Distinct labels such as [01-003] in [text]. */
  function labelsIn(text) {
    const m = String(text || '').match(LABEL);
    return m ? new Set(m.map((s) => s.replace(/\s+/g, '').replace(/[［【]/g, '[').replace(/[］】]/g, ']'))) : new Set();
  }

  /** Text nodes of the document and its shadow roots whose text passes [test]. */
  function textNodes(test) {
    const out = [];
    for (const root of roots()) {
      const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
      for (let n = walker.nextNode(); n; n = walker.nextNode()) {
        if (test(n.data)) out.push(n);
      }
    }
    return out;
  }

  const inField = (el) => !!el.closest('textarea, input, [contenteditable=""], [contenteditable=true], [contenteditable=plaintext-only]');

  /**
   * The chat's copy of the user's message (the newest one): the element
   * that holds the beginning of the prompt ([marker.start], spaces made
   * single) and its end ([marker.tail], without spaces), or the beginning's
   * own block when the chat shortens long messages.
   */
  function echoOf(marker) {
    if (!marker || !marker.start) return null;
    let echo = null;
    for (const n of textNodes((t) => t.replace(/\s+/g, ' ').includes(marker.start))) {
      const el = n.parentElement;
      if (!el || inField(el)) continue;
      let found = null;
      let cur = el;
      for (let i = 0; cur && cur !== document.body && i < 14; i++, cur = cur.parentElement) {
        if (marker.tail && squash(cur.textContent).includes(marker.tail)) {
          found = cur;
          break;
        }
      }
      // Without the end (a shortened copy) only the beginning's own element:
      // its parent may hold the answer too.
      echo = found || el;
    }
    return echo;
  }

  /**
   * Elements that hold labelled lines of an answer, after the user's
   * message and outside it: most labels first, the innermost of equals
   * first. Found from the text nodes with a label up, so a page of
   * thousands of elements stays quick.
   */
  function answerCandidates(marker) {
    const echo = echoOf(marker);
    const seen = new Set();
    for (const n of textNodes((t) => {
      LABEL.lastIndex = 0;
      return LABEL.test(t);
    })) {
      let el = n.parentElement;
      for (let i = 0; el && el !== document.body && el !== document.documentElement && i < 12; i++) {
        seen.add(el);
        el = el.parentElement;
      }
    }
    LABEL.lastIndex = 0;
    const out = [];
    for (const el of seen) {
      if (echo && (echo === el || echo.contains(el) || el.contains(echo))) continue;
      if (echo && !(echo.compareDocumentPosition(el) & Node.DOCUMENT_POSITION_FOLLOWING)) continue;
      if (inField(el) || !visible(el)) continue;
      const text = el.innerText || '';
      const labels = labelsIn(text).size;
      if (labels) out.push({ el, labels, size: text.length });
    }
    return out.sort((a, b) => b.labels - a.labels || a.size - b.size);
  }

  function isNew(el) {
    return !(local.before && local.beforeDoc === docId && local.before.has(el));
  }

  /** The text of the newest answer: by the step's own locators, else by labels. */
  function readAnswer(from, marker) {
    const own = [].concat(from || []).filter((l) => parse(l)[0] !== 'auto');
    for (const l of own) {
      const els = locate(l).filter(isNew);
      if (els.length) return clean(els[els.length - 1].innerText || els[els.length - 1].textContent);
    }
    const best = answerCandidates(marker).filter((c) => isNew(c.el));
    return best.length ? clean(best[0].el.innerText) : '';
  }

  const clean = (s) => String(s || '').replace(/ /g, ' ').replace(/\n{3,}/g, '\n\n').trim();

  /** Remembers the answers already on the page before sending. */
  function snapshot(from, marker) {
    const els = new Set();
    for (const l of [].concat(from || [])) {
      for (const el of parse(l)[0] === 'auto' ? answerCandidates(marker).map((c) => c.el) : locate(l)) els.add(el);
    }
    local.before = els;
    local.beforeDoc = docId;
  }

  // ---- Acting --------------------------------------------------------------

  function setText(el, text) {
    el.focus();
    if (el instanceof HTMLTextAreaElement || el instanceof HTMLInputElement) {
      const proto = el instanceof HTMLTextAreaElement ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
      Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, text);
      el.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: text }));
      el.dispatchEvent(new Event('change', { bubbles: true }));
      return;
    }
    const target = el.isContentEditable ? el : el.querySelector('[contenteditable]') || el;
    target.focus();
    const range = document.createRange();
    range.selectNodeContents(target);
    const sel = getSelection();
    sel.removeAllRanges();
    sel.addRange(range);
    let ok = false;
    try {
      ok = document.execCommand('insertText', false, text);
    } catch (e) {
      ok = false;
    }
    if (!ok || !typed(target, text)) {
      const dt = new DataTransfer();
      dt.setData('text/plain', text);
      target.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
    }
    if (!typed(target, text)) {
      target.textContent = text;
      target.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: text }));
    }
  }

  const squash = (s) => String(s || '').replace(/\s+/g, '');

  function typed(el, text) {
    const now = squash(el.value !== undefined && !el.isContentEditable ? el.value : el.innerText || el.textContent);
    const want = squash(text);
    return now.includes(want.slice(0, 40)) && now.length >= Math.min(want.length, 40);
  }

  function files(images) {
    if (local.files && local.files.key === images.map((i) => i.name + i.base64.length).join('|')) return local.files.list;
    const list = images.map((img) => {
      const bin = atob(img.base64);
      const bytes = new Uint8Array(bin.length);
      for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
      return new File([bytes], img.name, { type: img.type || 'image/png' });
    });
    local.files = { key: images.map((i) => i.name + i.base64.length).join('|'), list };
    return list;
  }

  function attach(step, images, memo) {
    const list = files(images);
    const dt = new DataTransfer();
    for (const f of list) dt.items.add(f);
    const ways = [].concat(step.via || ['input', 'paste', 'drop']);
    const errors = [];
    for (const way of ways) {
      try {
        if (way === 'input') {
          const hit = find([].concat(step.into || []).concat(['auto:file']), { hidden: true });
          if (!hit) throw new Error('no file field');
          hit.el.files = dt.files;
          hit.el.dispatchEvent(new Event('input', { bubbles: true }));
          hit.el.dispatchEvent(new Event('change', { bubbles: true }));
        } else if (way === 'paste') {
          const hit = find([].concat(step.target || []).concat(['auto:input']));
          if (!hit) throw new Error('no field to paste into');
          hit.el.focus();
          hit.el.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
        } else if (way === 'drop') {
          const hit = find([].concat(step.target || []).concat(['auto:input']));
          if (!hit) throw new Error('no place to drop on');
          for (const type of ['dragenter', 'dragover', 'drop']) {
            hit.el.dispatchEvent(new DragEvent(type, { dataTransfer: dt, bubbles: true, cancelable: true }));
          }
        } else {
          throw new Error('unknown way ' + way);
        }
        memo.attachedBy = way;
        return null;
      } catch (e) {
        errors.push(way + ': ' + e.message);
      }
    }
    return errors.join('; ');
  }

  function disabled(el) {
    return el.disabled || el.getAttribute('aria-disabled') === 'true';
  }

  function press(el, key) {
    const code = key === 'Enter' ? 13 : 0;
    for (const type of ['keydown', 'keypress', 'keyup']) {
      el.dispatchEvent(new KeyboardEvent(type, { key, code: key, keyCode: code, which: code, bubbles: true, cancelable: true }));
    }
  }

  // ---- Problems and the banner ---------------------------------------------

  function problem(recipe, domains) {
    if (WEB && !onSite(domains || domainsOf({ recipe }))) return { kind: 'error', detail: 'the page left the site: ' + HOST };
    const problems = recipe.problems || {};
    for (const kind of ['check', 'consent', 'login', 'limit', 'error']) {
      for (const l of [].concat(problems[kind] || [])) {
        const [k, v] = parse(l);
        const hit = k === 'text' ? lower(document.body && document.body.innerText).includes(lower(v)) : locate(l).length > 0;
        if (hit) return { kind, detail: l };
      }
    }
    return null;
  }

  function banner(args) {
    removeBanner();
    local.action = null;
    // In a corner, small: a check the user must pass stays clickable.
    const host = document.createElement('div');
    host.style.cssText = 'position:fixed;right:16px;bottom:16px;max-width:420px;z-index:2147483647;';
    const root = host.attachShadow({ mode: 'open' });
    const box = document.createElement('div');
    box.style.cssText =
      'padding:12px 16px;border-radius:10px;font:14px/1.4 system-ui,sans-serif;background:#1f2a44;color:#fff;' +
      'box-shadow:0 4px 18px rgba(0,0,0,.35);display:flex;flex-wrap:wrap;gap:10px;align-items:center;';
    const text = document.createElement('div');
    text.style.flex = '1';
    const title = document.createElement('b');
    title.textContent = args.title || 'Comic Translate';
    const body = document.createElement('div');
    body.textContent = args.text || '';
    text.append(title, body);
    box.append(text);
    for (const [action, label] of [
      ['continue', args.continueLabel],
      ['resend', args.resendLabel],
      ['cancel', args.cancelLabel],
    ]) {
      if (!label) continue;
      const b = document.createElement('button');
      b.textContent = label;
      b.style.cssText =
        'font:inherit;padding:6px 14px;border-radius:6px;border:0;cursor:pointer;' +
        (action === 'continue' ? 'background:#8ab4f8;color:#0b1b33;' : 'background:#3b4761;color:#fff;');
      b.addEventListener('click', () => {
        local.action = action;
        removeBanner();
      });
      box.append(b);
    }
    root.append(box);
    (document.body || document.documentElement).append(host);
    local.banner = host;
    return { shown: true };
  }

  function removeBanner() {
    if (local.banner) local.banner.remove();
    local.banner = null;
  }

  // ---- Steps ---------------------------------------------------------------

  const DEFAULT_TIMEOUT_S = { wait: 180, attach: 60 };

  /**
   * Does what step [args.index] of [args.recipe] can do now. Returns
   * {state, index, memo, ...}: "next" (go on with [index]), "wait" (call
   * again soon), "navigate" (open [url], then go on), "done" ([text]),
   * "problem" ([problem]) or "fail" ([error]).
   */
  function step(args) {
    // First of all, before anything of the page has seen the message, its
    // marks or the pictures: this document must be on the recipe's sites.
    const domains = domainsOf(args);
    if (!WEB) return { state: 'wait', index: args.index || 0, memo: args.memo || {}, doc: docId, why: 'no page yet' };
    if (!onSite(domains)) {
      return {
        state: 'problem',
        index: args.index || 0,
        memo: args.memo || {},
        doc: docId,
        problem: { kind: 'error', detail: 'the page left the site: ' + HOST },
      };
    }
    shadowRoots = null;
    const recipe = args.recipe;
    const memo = Object.assign({}, args.memo || {});
    const now = Date.now();
    const index = args.index || 0;
    const marker = args.marker || null;
    const out = (state, extra = {}) => Object.assign({ state, index, memo, doc: docId }, extra);
    const trouble = problem(recipe, domains);
    if (trouble) return out('problem', { problem: trouble });
    const steps = recipe.steps || [];
    if (index >= steps.length) return out('fail', { error: 'the recipe ended without "read"' });
    const s = steps[index];
    // The message is typed, attached and sent only on an address the user
    // allowed (the program checks the page too, and sends nothing for it
    // elsewhere).
    if ((s.do === 'type' || s.do === 'attach' || s.do === 'send') && args.origins && !allowedHere(args.origins)) {
      return out('wait', { why: 'not an allowed address: ' + ORIGIN });
    }
    const started = (memo.started = memo.started || {});
    if (!started[index]) started[index] = now;
    const elapsed = now - started[index];
    const timeout = (s.timeoutS != null ? s.timeoutS : DEFAULT_TIMEOUT_S[s.do] || 30) * 1000;
    const late = elapsed > timeout;
    const next = (extra = {}) => out('next', Object.assign({ index: index + 1 }, extra));
    const wait = (why) => (late ? out('fail', { error: `step ${index + 1} (${s.do}): ${why}` }) : out('wait', { why }));
    try {
      switch (s.do) {
        case 'open':
          return next({ state: 'navigate', url: s.url || recipe.start });
        case 'pause':
          return elapsed >= (s.ms || 0) ? next() : out('wait', { why: 'pause' });
        case 'waitFor':
          return find(s.for) ? next() : wait('nothing found by ' + JSON.stringify(s.for));
        case 'click': {
          const hit = find(s.click);
          if (!hit) return s.optional && late ? next() : wait('nothing to click: ' + JSON.stringify(s.click));
          if (disabled(hit.el)) return wait('the button is disabled');
          hit.el.click();
          return next();
        }
        case 'attach': {
          if (!args.images || !args.images.length) return next();
          if (!memo.attached) {
            if (s.button && !memo.opened) {
              const b = find(s.button);
              if (!b) return wait('no attach button: ' + JSON.stringify(s.button));
              b.el.click();
              memo.opened = now;
              return out('wait', { why: 'attach menu' });
            }
            const error = attach(s, args.images, memo);
            if (error) return wait('the pictures did not go in (' + error + ')');
            memo.attached = now;
          }
          if (s.ready) {
            return find(s.ready) ? next() : wait('the pictures are not shown: ' + JSON.stringify(s.ready));
          }
          return now - memo.attached >= (s.ms != null ? s.ms : 1500) ? next() : out('wait', { why: 'upload' });
        }
        case 'type': {
          const hit = find([].concat(s.into || []).concat(s.into ? [] : ['auto:input']));
          if (!hit) return wait('no field for the prompt: ' + JSON.stringify(s.into || 'auto:input'));
          setText(hit.el, args.prompt || '');
          if (!typed(hit.el.isContentEditable ? hit.el : hit.el, args.prompt || '') && !s.unchecked) {
            return wait('the prompt did not go into the field');
          }
          return next();
        }
        case 'send': {
          const from = readStepFrom(recipe);
          // Sent already in this document (the answer saying so was lost):
          // the same message is not sent twice.
          const same = local.sent && marker && local.sent.start === marker.start && local.sent.tail === marker.tail;
          if (!memo.sent && same) {
            memo.sent = local.sent.at;
            memo.sentDoc = docId;
            return next();
          }
          if (!memo.sent) {
            const hit = s.click ? find(s.click, { send: true }) : null;
            if (hit && disabled(hit.el)) return wait('the send button is disabled');
            snapshot(from, marker);
            if (hit) {
              // For the log: which locator found what (no text of the page).
              memo.sentVia = {
                locator: hit.locator,
                tag: hit.el.tagName.toLowerCase(),
                role: hit.el.getAttribute('role') || undefined,
              };
              hit.el.click();
            } else if (s.submit) {
              const field = find(s.into || ['auto:input']);
              if (!field || !field.el.form) return wait('no form to submit');
              field.el.form.requestSubmit();
            } else if (s.press) {
              const field = find(s.into || ['auto:input']);
              if (!field) return wait('no field to press ' + s.press + ' in');
              memo.sentVia = { press: s.press, locator: field.locator };
              press(field.el, s.press);
            } else {
              return wait('no send button: ' + JSON.stringify(s.click));
            }
            memo.sent = now;
            memo.sentDoc = docId;
            local.sent = { start: marker ? marker.start : '', tail: marker ? marker.tail : '', at: now };
          }
          return next();
        }
        case 'wait': {
          const busy = s.busy ? find(s.busy) : null;
          const text = readAnswer(readStepFrom(recipe), marker);
          if (busy) {
            memo.changed = now;
            return wait('the chat is still writing');
          }
          if (!text) return wait('no answer yet');
          if (text !== memo.last) {
            memo.last = text;
            memo.changed = now;
            return out('wait', { why: 'the answer grows', length: text.length });
          }
          const stable = s.stableMs != null ? s.stableMs : 2500;
          const min = s.minMs != null ? s.minMs : 0;
          if (now - memo.changed < stable || now - (memo.sent || started[index]) < min) {
            return out('wait', { why: 'the answer may grow' });
          }
          return next();
        }
        case 'read': {
          const text = readAnswer(s.from, marker);
          return text ? out('done', { text }) : wait('no answer found by ' + JSON.stringify(s.from || 'auto:answer'));
        }
        default:
          return out('fail', { error: 'unknown step ' + s.do });
      }
    } catch (e) {
      return out('fail', { error: `step ${index + 1} (${s.do}): ${e && e.message ? e.message : e}` });
    }
  }

  /** Where the recipe reads its answer (the "read" step's locators). */
  function readStepFrom(recipe) {
    const read = (recipe.steps || []).find((s) => s.do === 'read');
    return read && read.from ? read.from : ['auto:answer'];
  }

  /**
   * "Transfer the sign-in": the cookies and local storage a user signed in
   * elsewhere pasted, set in this document of the recipe's site (the
   * program opens the page again after). A cookie of another subdomain, or
   * with a name or value that would break the cookie line, is left out.
   */
  function session(args) {
    if (!WEB || !onSite(domainsOf(args))) return { ok: false, error: 'the page is not on the site: ' + HOST };
    if (args.origin && lowerOf(Str(args.origin)) !== ORIGIN) return { ok: false, error: 'another origin: ' + ORIGIN };
    // Counted only when the browser shows it took them (read back); a
    // cookie it refused (a path elsewhere, a "secure" rule) is "failed".
    let cookies = 0;
    let storage = 0;
    let skipped = 0;
    let failed = 0;
    const plain = /^[^;\r\n]*$/;
    for (const c of args.cookies || []) {
      const name = Str(c.name);
      const value = Str(c.value);
      const domain = c.domain ? lowerOf(Str(c.domain)) : '';
      const fits = name && testOf(plain, name) && testOf(plain, value) && indexOf(name, '=') < 0 && c.httpOnly !== true;
      if (!fits || (domain && !under(HOST, domain))) {
        skipped++;
        continue;
      }
      let line = name + '=' + value + '; path=' + (c.path ? Str(c.path) : '/');
      // __Host- cookies may not name a domain.
      if (domain && sliceOf(name, 0, 7) !== '__Host-') line += '; domain=' + domain;
      if (c.expires) line += '; expires=' + toUtc(new NewDate(Str(c.expires)));
      if (location.protocol === 'https:' && (c.secure !== false || c.sameSite === 'None')) line += '; secure';
      if (c.sameSite) line += '; samesite=' + Str(c.sameSite);
      setCookie(document, line);
      if (indexOf('; ' + Str(getCookie(document)) + ';', '; ' + name + '=' + value + ';') >= 0) {
        cookies++;
      } else {
        failed++;
      }
    }
    const entries = args.storage || {};
    if (!pageStorage && Object.keys(entries).length) return { ok: false, error: 'the page keeps no local storage' };
    for (const key in entries) {
      const k = Str(key);
      const v = Str(entries[key]);
      try {
        setItem(pageStorage, k, v);
      } catch (e) {
        // Full, or refused: counted as failed below.
      }
      if (getItem(pageStorage, k) === v) {
        storage++;
      } else {
        failed++;
      }
    }
    return { ok: true, cookies, storage, skipped, failed };
  }

  /**
   * The sign-in kept in the page's local storage, read for the user's own
   * copy of it (a settings file locked with a password, or "Copy the
   * sign-in"): every entry of this document of the recipe's site.
   */
  function signInStorage(args) {
    if (!WEB || !onSite(domainsOf(args))) return { ok: false, error: 'the page is not on the site: ' + HOST };
    // The exact origin the program checked, in this very call (the document
    // may have changed since).
    if (args.origin && lowerOf(Str(args.origin)) !== ORIGIN) return { ok: false, error: 'another origin: ' + ORIGIN };
    if (!pageStorage) return { ok: true, storage: {} };
    const out = {};
    const n = lengthOf(pageStorage);
    for (let i = 0; i < n; i++) {
      const k = keyOf(pageStorage, i);
      if (k !== null) out[k] = getItem(pageStorage, k);
    }
    return { ok: true, storage: out };
  }

  /**
   * What the page offers, for fixing a recipe ("a package for an AI"): the
   * fields and buttons by their names, roles and attributes. Nothing the
   * user wrote or asked goes into it: not the address's query or hash (a
   * search page keeps the question there), not the page's title, not the
   * text of fields; a button's own words only when it is no field.
   */
  function probe() {
    shadowRoots = null;
    const short = (s, n) => (s ? String(s).trim().slice(0, n) : undefined) || undefined;
    const describe = (el, own) => ({
      tag: el.tagName.toLowerCase(),
      id: short(el.id, 60),
      name: short(nameOf(el), 60),
      placeholder: short(placeholderOf(el), 60),
      role: el.getAttribute('role') || undefined,
      type: el.getAttribute('type') || undefined,
      accept: el.getAttribute('accept') || undefined,
      testid: short(el.getAttribute('data-testid'), 60),
      text: own && !inField(el) && !el.isContentEditable ? short(el.innerText, 40) : undefined,
    });
    return {
      url: location.origin + location.pathname,
      inputs: deepAll(EDITABLE).filter(visible).slice(0, 20).map((el) => describe(el, false)),
      files: deepAll('input[type=file]').slice(0, 10).map((el) => describe(el, false)),
      buttons: deepAll(ROLES.button).filter(visible).slice(0, 60).map((el) => describe(el, true)),
    };
  }

  // ------------------------------------------------------------ recording
  //
  // "Record what I do" (a recipe for a site of one's own): which fields and
  // buttons the user clicks, types into and sends from, as locators. Never
  // what is typed, nor any answer; the address keeps only its path and the
  // query's number values (udm=50 chooses Google's mode; a question in it
  // does not stay). Kept in the tab's sessionStorage, so it goes on after a
  // page of the same site loads anew.
  const REC_KEY = '__cts_record';
  let recStore = null;
  try {
    recStore = window.sessionStorage;
  } catch (e) {
    recStore = null;
  }
  let rec = null;
  let recOn = false;

  function recLoad() {
    try {
      const v = recStore && getItem(recStore, REC_KEY);
      rec = v ? JSON.parse(v) : null;
    } catch (e) {
      rec = null;
    }
  }

  function recSave() {
    try {
      if (!recStore) return;
      if (rec) setItem(recStore, REC_KEY, JSON.stringify(rec));
      else recStore.removeItem(REC_KEY);
    } catch (e) {
      // No storage: the recording lives as long as the page.
    }
  }

  /** [href] without what the user may have written into it. */
  function recUrl(href) {
    try {
      const u = new NewUrl(Str(href));
      const kept = [];
      for (const [k, v] of u.searchParams) if (/^\d{1,6}$/.test(v) && /^[\w-]{1,20}$/.test(k)) kept.push(k + '=' + v);
      return u.origin + u.pathname + (kept.length ? '?' + kept.join('&') : '');
    } catch (e) {
      return '';
    }
  }

  const SEND_WORDS = /send|submit|ask|отправ|спрос|送信|发送|전송/i;

  // Where controls are named by what the user wrote: links (a past chat),
  // lists and side panels (the chats' history).
  const USER_NAMED = 'a[href], [role=link]';
  const USER_LISTS = 'nav, aside, [role=navigation], [role=list], [role=listitem], [role=tree], [role=treeitem], li';

  /** Locators that find [el] again, the steadiest first. */
  function recLocators(el, editable) {
    const out = [];
    const testid = el.getAttribute('data-testid');
    if (testid && testid.length <= 60) out.push('css:[data-testid="' + testid.replace(/["\\]/g, '') + '"]');
    // A link or an item of a list may be named by the user's own words (a
    // chat's title): found again only by its structure, never its name.
    const structural = !editable && (el.matches(USER_NAMED) || !!el.closest(USER_LISTS));
    if (!structural) {
      // The control's own label only: aria-labelledby may point at the
      // page's text.
      const name = [el.getAttribute('aria-label'), el.getAttribute('title')].filter(Boolean).join(' ').trim();
      if (name && name.length <= 60) out.push('aria:' + name);
    }
    const ph = placeholderOf(el);
    if (ph && ph.length <= 60) out.push('placeholder:' + ph);
    // A button's own words; never a link's (a past chat's title is the
    // user's question), never a field's.
    if (!structural && !editable && !inField(el) && el.matches(BUTTON_LIKE)) {
      const t = String(el.innerText || '').trim();
      if (t && t.length <= 30 && t.indexOf('\n') < 0) out.push('text:' + t);
    }
    // An id that does not look made up by the site's build.
    if (el.id && el.id.length <= 40 && !/\d{3,}|[:]|[a-z0-9]{12,}/i.test(el.id)) out.push('css:#' + CSS.escape(el.id));
    if (editable) out.push('auto:input');
    return out.slice(0, 4);
  }

  function recDescribe(el) {
    const short = (s, n) => (s ? String(s).trim().slice(0, n) : undefined) || undefined;
    const structural = el.matches(USER_NAMED) || !!el.closest(USER_LISTS);
    return {
      tag: el.tagName.toLowerCase(),
      role: el.getAttribute('role') || undefined,
      // Never the name of a link or a list item (the user's words).
      name: structural ? undefined : short(el.getAttribute('aria-label') || el.getAttribute('title'), 60),
      placeholder: short(placeholderOf(el), 60),
      testid: short(el.getAttribute('data-testid'), 60),
      type: el.getAttribute('type') || undefined,
    };
  }

  function recPush(action, el) {
    if (!rec) return;
    action.part = rec.part;
    action.url = recUrl(location.href);
    if (el) action.el = recDescribe(el);
    rec.actions.push(action);
    if (rec.actions.length > 200) rec.actions.shift();
    recSave();
  }

  const recTarget = (e) => {
    const t = (e.composedPath && e.composedPath()[0]) || e.target;
    return t && t.nodeType === 1 ? t : t && t.parentElement;
  };
  const BUTTON_LIKE =
    'button, [role=button], input[type=submit], input[type=button], [role=tab], [role=menuitem], [role=option], ' +
    '[role=radio], [role=switch], [role=checkbox]';
  const CLICKABLE = BUTTON_LIKE + ', a[href], [role=link]';

  function recClick(e) {
    const t = recTarget(e);
    if (!rec || !t || (local.banner && local.banner.contains(t))) return;
    const field = t.closest(EDITABLE);
    if (field) return; // A click into the field: typing records it.
    // Only a control: a click on the question, the answer or the page
    // around them is nothing to record (and its text is the user's).
    const el = t.closest(CLICKABLE);
    if (!el) return;
    const locators = recLocators(el, false);
    if (!locators.length) return; // Nothing to find it again by.
    const last = rec.actions[rec.actions.length - 1];
    const words = nameOf(el) + ' ' + (el.matches(BUTTON_LIKE) ? String(el.innerText || '').slice(0, 40) : '');
    if (last && last.do === 'type' && (el.getAttribute('type') === 'submit' || SEND_WORDS.test(words))) {
      recPush({ do: 'send', click: locators }, el);
    } else {
      recPush({ do: 'click', click: locators }, el);
    }
  }

  function recInput(e) {
    const t = recTarget(e);
    const el = t && t.closest(EDITABLE);
    if (!rec || !el) return;
    const last = rec.actions[rec.actions.length - 1];
    if (last && last.do === 'type') return; // Still the same typing.
    recPush({ do: 'type', into: recLocators(el, true) }, el);
  }

  function recKey(e) {
    if (!rec || e.key !== 'Enter' || e.shiftKey || e.isComposing) return;
    const t = recTarget(e);
    if (!t || !t.closest(EDITABLE)) return;
    recPush({ do: 'send', press: 'Enter' }, null);
  }

  function recListen(on) {
    if (on === recOn) return;
    recOn = on;
    const f = on ? document.addEventListener : document.removeEventListener;
    f.call(document, 'click', recClick, true);
    f.call(document, 'input', recInput, true);
    f.call(document, 'keydown', recKey, true);
  }

  function record(args) {
    switch (args.op) {
      case 'start':
        rec = { part: 'setup', start: recUrl(location.href), actions: [] };
        recSave();
        recListen(true);
        return rec;
      case 'mark':
        if (rec) {
          rec.part = 'steps';
          recSave();
        }
        return rec;
      case 'stop': {
        const out = rec;
        rec = null;
        recSave();
        recListen(false);
        return out;
      }
      default:
        return rec;
    }
  }

  // A recording going on in this tab goes on in this page.
  recLoad();
  if (rec) recListen(true);

  // Neither replaced nor deleted by the page's own scripts (the program puts
  // the agent into a document before them).
  const api = Object.freeze({
    version: VERSION,
    doc: () => docId,
    ready: () => ({ ready: document.readyState !== 'loading', url: location.href, doc: docId }),
    step,
    probe,
    record,
    session,
    signInStorage,
    // Whether one of [locators] finds something on the page (a sign-in put
    // back: the site's sign of a signed-in user).
    present: (args) => {
      shadowRoots = null;
      if (args.origin && lowerOf(Str(args.origin)) !== ORIGIN) return { present: false, error: 'another origin' };
      try {
        return { present: !!find(args.locators || []) };
      } catch (e) {
        return { present: false, error: String(e && e.message) };
      }
    },
    problem: (args) => {
      shadowRoots = null;
      return problem(args.recipe, domainsOf(args));
    },
    banner,
    bannerState: () => {
      const action = local.action;
      local.action = null;
      return { action, shown: !!local.banner };
    },
    removeBanner: () => {
      removeBanner();
      return {};
    },
  });
  Object.defineProperty(window, '__cts', { value: api, writable: false, configurable: false, enumerable: false });
})();
