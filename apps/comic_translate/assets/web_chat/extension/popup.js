// The code the program shows (Settings, the chat site) and the connection state.
const t = (k) => chrome.i18n.getMessage(k);
const code = document.getElementById('code');
const status = document.getElementById('status');
document.getElementById('codeLabel').textContent = t('code');
document.getElementById('connect').textContent = t('connect');
document.getElementById('about').textContent = t('about');

const pendingBox = document.getElementById('pending');

async function show() {
  const { code: saved, state, pending = [] } = await chrome.storage.local.get(['code', 'state', 'pending']);
  if (saved && !code.value) code.value = saved;
  status.textContent = t(!saved ? 'none' : state === 'connected' ? 'connected' : state === 'wrong' ? 'wrong' : 'waiting');
  // Sites the program asked for: allowed only by this click of the user.
  pendingBox.replaceChildren();
  for (const origin of pending) {
    const row = document.createElement('p');
    row.textContent = t('allowAsk') + ' ' + origin.replace('/*', '') + ' ';
    const allow = document.createElement('button');
    allow.textContent = t('allow');
    allow.addEventListener('click', async () => {
      const granted = await chrome.permissions.request({ origins: [origin] });
      const { pending: now = [] } = await chrome.storage.local.get('pending');
      if (granted) await chrome.storage.local.set({ pending: now.filter((o) => o !== origin) });
      show();
    });
    row.append(allow);
    pendingBox.append(row);
  }
}

document.getElementById('connect').addEventListener('click', async () => {
  const value = code.value.trim();
  await chrome.storage.local.set({ code: value, state: 'waiting' });
  chrome.runtime.sendMessage({ type: 'reconnect' });
  setTimeout(show, 800);
});
chrome.storage.onChanged.addListener(show);
show();
