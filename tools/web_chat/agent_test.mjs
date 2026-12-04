// Checks the page agent (apps/comic_translate/assets/web_chat/agent.js) in
// Chromium against the mock chats in pages/: the same loop as the program
// (WebChatRunner in apps/comic_translate/lib/web_chat/web_chat_runner.dart)
// calls step() until the answer, a problem or a failure.
//
//   node tools/web_chat/agent_test.mjs
//
// Needs Playwright with Chromium (npm i -g playwright; npx playwright install
// chromium). Nothing leaves the computer: the pages are served on 127.0.0.1.
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { dirname, join, extname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execSync } from 'node:child_process';
import assert from 'node:assert/strict';

const here = dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
let chromium;
try {
  ({ chromium } = require('playwright'));
} catch {
  ({ chromium } = require(join(execSync('npm root -g').toString().trim(), 'playwright')));
}
const agent = readFileSync(join(here, '../../apps/comic_translate/assets/web_chat/agent.js'), 'utf8');

const server = createServer((req, res) => {
  const path = new URL(req.url, 'http://x').pathname;
  try {
    const body = readFileSync(join(here, 'pages', path.replace(/^\/+/, '') || 'index.html'));
    res.writeHead(200, { 'content-type': extname(path) === '.html' ? 'text/html; charset=utf-8' : 'text/plain' });
    res.end(body);
  } catch {
    res.writeHead(404);
    res.end('not found');
  }
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${server.address().port}/`;

/** As WebChatRunner.markerOf: the beginning (single spaces) and the end (no spaces) of the prompt. */
function markerOf(prompt) {
  const flat = prompt.replace(/\s+/g, ' ').trim();
  const squashed = prompt.replace(/\s+/g, '');
  return { start: flat.slice(0, 24), tail: squashed.slice(-40) };
}

/** The program's loop, in short. */
async function run(page, recipe, { prompt, images = [], onProblem } = {}) {
  let index = 0;
  let memo = {};
  const marker = markerOf(prompt);
  for (let n = 0; n < 400; n++) {
    const step = recipe.steps[index] || {};
    let r;
    try {
      r = await page.evaluate(
        ([src, args]) => {
          if (!window.__cts) (0, eval)(src);
          return window.__cts.step(args);
        },
        [
          agent,
          {
            recipe,
            index,
            memo,
            marker,
            prompt: step.do === 'type' ? prompt : undefined,
            images: step.do === 'attach' ? images : undefined,
          },
        ],
      );
    } catch (e) {
      // The page is loading anew (after "send"): the agent comes back with it.
      await page.waitForTimeout(150);
      continue;
    }
    memo = r.memo;
    if (r.state === 'next') {
      index = r.index;
      continue;
    }
    if (r.state === 'navigate') {
      await page.goto(new URL(r.url, page.url()).href);
      index = r.index;
      continue;
    }
    if (r.state === 'wait') {
      await page.waitForTimeout(120);
      continue;
    }
    if (r.state === 'problem' && onProblem && (await onProblem(r))) {
      index = 0;
      memo = {};
      continue;
    }
    return r;
  }
  throw new Error('no end');
}

const PNG =
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
const prompt = (labels) =>
  [
    'Translate these lines of a comic from Japanese into Russian.',
    'Answer with one line per label and nothing else:',
    '[01-003] translation',
    ...labels.map((l, i) => `[${l}] 原文 ${i + 1}`),
  ].join('\n');

const recipeOf = (start, steps, problems = {}) => ({
  format: 'cts-web-recipe',
  version: 1,
  id: 'test',
  name: 'test',
  start,
  domains: ['127.0.0.1'],
  steps,
  problems,
});

const browser = await chromium.launch();
const results = [];
async function check(name, fn) {
  const page = await browser.newPage();
  const started = Date.now();
  try {
    await fn(page);
    results.push(['ok', name, Date.now() - started]);
  } catch (e) {
    results.push(['FAIL', name, Date.now() - started, e.stack || String(e)]);
  } finally {
    await page.close();
  }
}

await check('textarea + button: the answer, not the echoed prompt with its labels', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  const recipe = recipeOf(base + 'textarea_chat.html', [
    { do: 'type', into: ['auto:input'] },
    { do: 'send', click: ['aria:Send'] },
    { do: 'wait', busy: ['aria:Stop'], stableMs: 600 },
    { do: 'read' },
  ]);
  const r = await run(page, recipe, { prompt: prompt(['01-001', '01-002', '01-003']) });
  assert.equal(r.state, 'done', JSON.stringify(r));
  // The mock answers every label of the prompt, the example one included.
  for (const l of ['01-001', '01-002', '01-003']) assert.match(r.text, new RegExp(`\\[${l}\\] Перевод \\d`));
  assert.doesNotMatch(r.text, /原文/, 'not the echo of the prompt');
});

await check('contenteditable + Enter + pictures through the hidden file field', async (page) => {
  await page.goto(base + 'editable_chat.html');
  const recipe = recipeOf(base + 'editable_chat.html', [
    { do: 'attach', via: ['input'], ready: ['css:#thumbs[data-count="2"]'] },
    { do: 'type', into: ['aria:Message'] },
    { do: 'send', press: 'Enter' },
    { do: 'wait', stableMs: 500 },
    { do: 'read', from: ['auto:answer'] },
  ]);
  const r = await run(page, recipe, {
    prompt: prompt(['01-001', '01-002']),
    images: [
      { name: 'sheet_01.png', type: 'image/png', base64: PNG },
      { name: 'sheet_02.png', type: 'image/png', base64: PNG },
    ],
  });
  assert.equal(r.state, 'done', JSON.stringify(r));
  assert.match(r.text, /\[01-002\] text \d --> перевод \d \(pictures: 2\)/);
});

await check('pictures by paste when there is no file field', async (page) => {
  await page.goto(base + 'editable_chat.html');
  await page.evaluate(() => document.getElementById('file').remove());
  const recipe = recipeOf(base + 'editable_chat.html', [
    { do: 'attach', via: ['input', 'paste'], ready: ['css:#thumbs[data-count="1"]'] },
    { do: 'type', into: ['auto:input'] },
    { do: 'send', press: 'Enter' },
    { do: 'wait', stableMs: 500 },
    { do: 'read' },
  ]);
  const r = await run(page, recipe, {
    prompt: prompt(['01-001']),
    images: [{ name: 'sheet_01.png', type: 'image/png', base64: PNG }],
  });
  assert.equal(r.state, 'done', JSON.stringify(r));
  assert.equal(r.memo.attachedBy, 'paste');
  assert.match(r.text, /pictures: 1/);
});

await check('the page loads anew after sending; its copy of the question is shortened', async (page) => {
  await page.goto(base + 'search_chat.html');
  const recipe = recipeOf(base + 'search_chat.html', [
    { do: 'type', into: ['placeholder:Задайте вопрос'] },
    { do: 'send', click: ['aria:Отправить'] },
    { do: 'wait', busy: ['aria:Остановить'], stableMs: 600, minMs: 300 },
    { do: 'read' },
  ]);
  const r = await run(page, recipe, { prompt: prompt(['01-001', '01-002', '02-001']) });
  assert.equal(r.state, 'done', JSON.stringify(r));
  // The example label of the instructions ([01-003]) is answered by the mock too.
  assert.deepEqual(r.text.split(/\n+/), ['[01-003] ответ', '[01-001] ответ', '[01-002] ответ', '[02-001] ответ']);
});

await check('a check page: the problem, the banner, then the answer once the user passed it', async (page) => {
  await page.goto(base + 'sorry.html');
  const recipe = recipeOf(
    base + 'textarea_chat.html',
    [
      { do: 'type', into: ['auto:input'] },
      { do: 'send', click: ['aria:Send'] },
      { do: 'wait', busy: ['aria:Stop'], stableMs: 500 },
      { do: 'read' },
    ],
    { check: ['url:sorry', 'text:unusual traffic'] },
  );
  let problems = 0;
  const r = await run(page, recipe, {
    prompt: prompt(['01-001']),
    onProblem: async (p) => {
      assert.equal(p.problem.kind, 'check');
      problems++;
      await page.evaluate(() =>
        window.__cts.banner({ title: 'Comic Translate', text: 'Pass the check', continueLabel: 'Continue', cancelLabel: 'Cancel' }),
      );
      // The user passes the check (the page goes to the chat).
      await page.click('#robot');
      await page.waitForURL(/textarea_chat/);
      return true;
    },
  });
  assert.equal(problems, 1);
  assert.equal(r.state, 'done', JSON.stringify(r));
  assert.match(r.text, /Перевод 1/);
});

await check('a field that is not there: the step fails with what it looked for', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  const recipe = recipeOf(base + 'textarea_chat.html', [
    { do: 'type', into: ['css:#nothing-here'], timeoutS: 0.3 },
    { do: 'send', click: ['aria:Send'] },
    { do: 'read' },
  ]);
  const r = await run(page, recipe, { prompt: prompt(['01-001']) });
  assert.equal(r.state, 'fail');
  assert.match(r.error, /step 1 \(type\).*#nothing-here/);
});

await check('the banner works under Trusted Types and the probe lists the field', async (page) => {
  await page.setContent(
    `<meta http-equiv="Content-Security-Policy" content="require-trusted-types-for 'script'"><textarea aria-label="Ask"></textarea><button aria-label="Send">go</button>`,
  );
  await page.evaluate((src) => (0, eval)(src), agent).catch(() => {});
  // Under Trusted Types the program injects as a host script would; here the
  // agent is added as a script element the policy allows.
  if (!(await page.evaluate(() => !!window.__cts))) {
    await page.addScriptTag({ content: agent });
  }
  const b = await page.evaluate(() => window.__cts.banner({ text: 'x', continueLabel: 'OK' }));
  assert.equal(b.shown, true);
  const probe = await page.evaluate(() => window.__cts.probe());
  assert.equal(probe.inputs[0].name, 'Ask');
  assert.ok(probe.buttons.some((x) => x.name === 'Send'));
});

await check('recording: fields and buttons as locators, never the typed text; goes on after a reload', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  await page.evaluate((src) => (0, eval)(src), agent);
  const started = await page.evaluate(() => window.__cts.record({ op: 'start' }));
  assert.equal(started.part, 'setup');
  // A page of the same site loads anew: the agent comes again, the recording goes on.
  await page.reload();
  await page.evaluate((src) => (0, eval)(src), agent);
  await page.evaluate(() => window.__cts.record({ op: 'mark' }));
  await page.fill('textarea', 'секретный вопрос пользователя');
  await page.click('[aria-label="Send"]');
  const r = await page.evaluate(() => window.__cts.record({ op: 'stop' }));
  const kinds = r.actions.map((a) => a.do);
  assert.deepEqual(kinds, ['type', 'send'], JSON.stringify(r));
  assert.ok(r.actions.every((a) => a.part === 'steps'));
  assert.ok(r.actions[1].click.includes('aria:Send'), JSON.stringify(r.actions[1]));
  assert.ok(r.actions[0].into.includes('auto:input'));
  assert.doesNotMatch(JSON.stringify(r), /секретный/);
  assert.equal(await page.evaluate(() => window.__cts.record({ op: 'read' })), null);
});

await check('recording: a click on the question or the answer, or a link in it, is not recorded', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  await page.evaluate((src) => (0, eval)(src), agent);
  await page.evaluate(() => window.__cts.record({ op: 'start' }));
  await page.evaluate(() => window.__cts.record({ op: 'mark' }));
  await page.fill('textarea', 'вопрос пользователя [01-001]');
  await page.click('[aria-label="Send"]');
  await page.waitForSelector('.answer p');
  // A link in the answer (a site's citation), the answer and the question.
  await page.evaluate(() => {
    const a = document.createElement('a');
    a.href = '#cite';
    a.textContent = 'личная ссылка ответа';
    document.querySelector('.answer').append(a);
  });
  await page.click('.answer p');
  await page.click('.user p');
  await page.click('.answer a');
  const r = await page.evaluate(() => window.__cts.record({ op: 'stop' }));
  assert.deepEqual(
    r.actions.map((a) => a.do),
    ['type', 'send'],
    JSON.stringify(r),
  );
  const all = JSON.stringify(r);
  assert.doesNotMatch(all, /Перевод|вопрос пользователя|личная ссылка/);
});

await check('recording: a link or a list item named by the user (aria-label, title, aria-labelledby) gives no name', async (page) => {
  await page.setContent(`
    <nav>
      <a href="#c1" aria-label="Test-only conversation title">x</a>
      <a href="#c2" title="Another test-only title">y</a>
      <span id="t3">Third test-only title</span><a href="#c3" aria-labelledby="t3">z</a>
      <a href="#c4" data-testid="history-item" aria-label="Fourth test-only title">w</a>
    </nav>
    <ul><li><div role="button" aria-label="Listed test-only title">v</div></li></ul>
    <button aria-label="New chat">+</button>`);
  await page.evaluate((src) => (0, eval)(src), agent);
  await page.evaluate(() => window.__cts.record({ op: 'start' }));
  for (const sel of ['[href="#c1"]', '[href="#c2"]', '[href="#c3"]', '[href="#c4"]', '[role=button]', 'button']) {
    await page.click(sel);
  }
  const r = await page.evaluate(() => window.__cts.record({ op: 'stop' }));
  const all = JSON.stringify(r);
  assert.doesNotMatch(all, /test-only/i);
  // Structural ones and the program's own button stay.
  assert.deepEqual(
    r.actions.map((a) => a.click[0]),
    ['css:[data-testid="history-item"]', 'aria:New chat'],
    all,
  );
});

await check('send: "aria:Send" takes the send button, not a "Send feedback" link; auto:send keeps to the field', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  await page.evaluate(() => {
    document.body.innerHTML = `
    <header><button aria-label="Google products">go</button><a href="#fb" aria-label="Send feedback">!</a></header>
    <main><div class="box"><textarea aria-label="Ask"></textarea><div><button aria-label="Send">&gt;</button></div></div></main>`;
    for (const b of document.querySelectorAll('button')) b.addEventListener('click', () => (window.clicked = b.getAttribute('aria-label')));
  });
  await page.evaluate((src) => (0, eval)(src), agent);
  const found = await page.evaluate(() => {
    const out = {};
    for (const l of ['aria:Send', 'auto:send']) {
      const r = window.__cts.step({
        recipe: {
          id: 't', start: location.href, domains: ['127.0.0.1'],
          steps: [{ do: 'send', click: [l] }],
        },
        domains: ['127.0.0.1'],
        origins: [location.origin],
        index: 0,
        memo: {},
        // Another message each time (the same one is never sent twice).
        marker: { start: l, tail: l },
      });
      out[l] = { ...(r && r.memo && r.memo.sentVia), clicked: window.clicked, state: r && r.state, why: r && (r.why || r.error) };
      window.clicked = null;
    }
    return out;
  });
  assert.equal(found['aria:Send'].clicked, 'Send', JSON.stringify(found));
  assert.equal(found['aria:Send'].tag, 'button', JSON.stringify(found));
  assert.equal(found['auto:send'].clicked, 'Send', JSON.stringify(found));
});

await check('send: no link by role, nothing in the navigation or another part of the page; a div arrow by the field works', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  async function sendWith(html, locator) {
    await page.evaluate((h) => {
      document.body.innerHTML = h;
      window.clicked = null;
      for (const b of document.querySelectorAll('[role], button')) {
        b.addEventListener('click', () => (window.clicked = b.getAttribute('aria-label') || b.className));
      }
    }, html);
    return page.evaluate((l) => {
      const r = window.__cts.step({
        recipe: { id: 't', start: location.href, domains: ['127.0.0.1'], steps: [{ do: 'send', click: [l] }] },
        domains: ['127.0.0.1'],
        origins: [location.origin],
        index: 0,
        memo: {},
        marker: { start: l + Math.random(), tail: l + Math.random() },
      });
      return { state: r && r.state, clicked: window.clicked };
    }, locator);
  }
  await page.evaluate((src) => (0, eval)(src), agent);
  // An explicit aria:Send that is a link by role, in the navigation.
  let r = await sendWith(
    '<nav><div role="link" aria-label="Send">s</div></nav><main><textarea aria-label="Ask"></textarea></main>',
    'aria:Send',
  );
  assert.equal(r.clicked, null, JSON.stringify(r));
  assert.equal(r.state, 'wait', JSON.stringify(r));
  // auto:send with the field shallow in main and a "Send" button in the navigation.
  r = await sendWith(
    '<nav><button aria-label="Send">s</button></nav><main><textarea aria-label="Ask"></textarea></main>',
    'auto:send',
  );
  assert.equal(r.clicked, null, JSON.stringify(r));
  // A button "Send" of another part of the page (no navigation around it): not with the field.
  r = await sendWith(
    '<section><button aria-label="Send">s</button></section><main><textarea aria-label="Ask"></textarea></main>',
    'aria:Send',
  );
  assert.equal(r.clicked, null, JSON.stringify(r));
  // DeepSeek's arrow: a div with the role of a button next to the field.
  r = await sendWith(
    '<main><div class="box"><textarea name="search"></textarea><div><div role="button" class="arrow ds-button--primary" style="width:32px;height:32px"></div></div></div></main>',
    'css:[role=button].ds-button--primary',
  );
  assert.equal(r.clicked, 'arrow ds-button--primary', JSON.stringify(r));
});

await check('send: sibling parts inside one main stay apart; a plain pair in body works; Google falls back to Enter', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  await page.evaluate((src) => (0, eval)(src), agent);
  async function sendWith(html, step) {
    await page.evaluate((h) => {
      document.body.innerHTML = h;
      window.clicked = null;
      window.pressed = null;
      for (const b of document.querySelectorAll('[role], button')) {
        // The element clicked, not a block around it the click bubbles to.
        b.addEventListener('click', (e) => e.target === b && (window.clicked = b.getAttribute('aria-label') || b.className));
      }
      for (const t of document.querySelectorAll('textarea')) {
        t.addEventListener('keydown', (e) => (window.pressed = e.key));
      }
    }, html);
    return page.evaluate((s) => {
      const r = window.__cts.step({
        recipe: { id: 't', start: location.href, domains: ['127.0.0.1'], steps: [Object.assign({ do: 'send' }, s)] },
        domains: ['127.0.0.1'],
        origins: [location.origin],
        index: 0,
        memo: {},
        marker: { start: 'm' + Math.random(), tail: 't' + Math.random() },
      });
      return { state: r && r.state, clicked: window.clicked, pressed: window.pressed, via: r && r.memo && r.memo.sentVia };
    }, step);
  }
  const sections =
    '<main><section><textarea aria-label="Ask anything">Test question</textarea></section>' +
    '<section><button aria-label="Send">Send</button></section></main>';
  // Codex: a "Send" of the neighbouring section inside a common main.
  let r = await sendWith(sections, { click: ['aria:Send'] });
  assert.equal(r.clicked, null, JSON.stringify(r));
  assert.equal(r.state, 'wait', JSON.stringify(r));
  r = await sendWith(sections, { click: ['auto:send'] });
  assert.equal(r.clicked, null, JSON.stringify(r));
  // The built-in Google recipe's send step: no button of its own, so Enter in the field.
  const google = JSON.parse(readFileSync(new URL('../../apps/comic_translate/assets/web_chat/recipes/google_ai_mode.ctsrecipe.json', import.meta.url)));
  const googleSend = google.steps.find((s) => s.do === 'send');
  r = await sendWith(sections, googleSend);
  assert.equal(r.clicked, null, JSON.stringify(r));
  assert.equal(r.pressed, 'Enter', JSON.stringify(r));
  assert.equal(r.via && r.via.press, 'Enter', JSON.stringify(r));
  // Codex: the field and the button side by side right in body, no form.
  const pair = '<textarea aria-label="Ask anything">Test question</textarea><button aria-label="Send">Send</button>';
  r = await sendWith(pair, { click: ['auto:send'] });
  assert.equal(r.clicked, 'Send', JSON.stringify(r));
  assert.equal(r.state, 'next', JSON.stringify(r));
  // The same pair in one section of main: still the field's own button.
  r = await sendWith('<main><section>' + pair + '</section><section><button aria-label="Send">x</button></section></main>', {
    click: ['aria:Send'],
  });
  assert.equal(r.clicked, 'Send', JSON.stringify(r));
  // A toolbar (role) around the button next to the field is no part of a page of its own.
  r = await sendWith(
    '<main><div><textarea aria-label="Ask anything"></textarea><div role="toolbar"><button aria-label="Send">Send</button></div></div></main>',
    { click: ['auto:send'] },
  );
  assert.equal(r.clicked, 'Send', JSON.stringify(r));
});

await check('Google: its cookie dialog over the page on the same site is a consent, not an open page', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  await page.evaluate((src) => (0, eval)(src), agent);
  const google = JSON.parse(readFileSync(new URL('../../apps/comic_translate/assets/web_chat/recipes/google_ai_mode.ctsrecipe.json', import.meta.url)));
  const recipe = Object.assign({}, google, { domains: ['127.0.0.1'] });
  const ask = () => page.evaluate((r) => window.__cts.problem({ recipe: r, domains: ['127.0.0.1'] }), recipe);
  // The page as it is: no dialog, nothing wanted.
  assert.equal(await ask(), null);
  // The dialog Google shows (Polish here), the address the same.
  await page.evaluate(() => {
    const d = document.createElement('div');
    d.setAttribute('role', 'dialog');
    d.setAttribute('aria-modal', 'true');
    d.innerHTML = '<button id="W0wltc">Odrzuć wszystko</button><button id="L2AGLb">Zaakceptuj wszystko</button>';
    document.body.appendChild(d);
  });
  const p = await ask();
  assert.equal(p && p.kind, 'consent', JSON.stringify(p));
  // Accepted: the dialog goes, nothing wanted any more.
  await page.evaluate(() => document.querySelector('[role=dialog]').remove());
  assert.equal(await ask(), null);
});

await check('a sign-in read and written only where the page is still of the origin the program checked', async (page) => {
  await page.goto(base + 'textarea_chat.html');
  await page.evaluate((src) => (0, eval)(src), agent);
  const here = new URL(base).origin;
  const r = await page.evaluate(([origin]) => {
    localStorage.setItem('userToken', 't1');
    const call = (name, extra) => window.__cts[name](Object.assign({ domains: ['127.0.0.1'] }, extra));
    return {
      readHere: call('signInStorage', { origin }),
      // The document moved to another origin between the check and the call.
      readThere: call('signInStorage', { origin: 'http://127.0.0.1:1' }),
      writeThere: call('session', { origin: 'http://127.0.0.1:1', cookies: [], storage: { userToken: 'evil' } }),
      after: localStorage.getItem('userToken'),
      presentThere: call('present', { origin: 'http://127.0.0.1:1', locators: ['css:textarea'] }),
      presentHere: call('present', { origin, locators: ['css:textarea'] }),
    };
  }, [here]);
  assert.equal(r.readHere.ok, true, JSON.stringify(r));
  assert.equal(r.readHere.storage.userToken, 't1');
  assert.equal(r.readThere.ok, false);
  assert.equal(r.writeThere.ok, false);
  assert.equal(r.after, 't1', 'nothing written on another origin');
  assert.equal(r.presentThere.present, false);
  assert.equal(r.presentHere.present, true);
});

await browser.close();
server.close();
for (const [status, name, ms, error] of results) {
  console.log(`${status.padEnd(4)} ${name} (${ms} ms)${error ? '\n' + error : ''}`);
}
const failed = results.filter((r) => r[0] !== 'ok').length;
console.log(failed ? `${failed} of ${results.length} failed` : `all ${results.length} passed`);
process.exit(failed ? 1 : 0);
