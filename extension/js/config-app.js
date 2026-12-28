// ============================================================================
// Broadcaster Configuration Page Script (config.html)
// Manages EBS connection, Companion App pairing token, category, PB & delay
// ============================================================================

import { DEFAULT_PRODUCTION_EBS_URL } from './config-defaults.js';

const params = new URLSearchParams(window.location.search);
let channelId = params.get('channel') || 'demo-channel';
const isTwitchCdn = /ext-twitch\.tv$/i.test(window.location.hostname);
let ebsBaseUrl = (params.get('ebs') || (isTwitchCdn && DEFAULT_PRODUCTION_EBS_URL ? DEFAULT_PRODUCTION_EBS_URL : window.location.origin)).replace(/\/$/, '');
let jwtToken = null;
let currentPairingToken = '';

const el = (id) => document.getElementById(id);

function parsePbToMs(str) {
  const clean = (str || '').trim();
  if (!clean) return 0;
  const parts = clean.split(':').map(Number);
  if (parts.some((n) => Number.isNaN(n) || n < 0)) return 0;
  if (parts.length === 3) return (parts[0] * 3600 + parts[1] * 60 + parts[2]) * 1000;
  if (parts.length === 2) return (parts[0] * 60 + parts[1]) * 1000;
  return 0;
}

function encodeBase64Url(str) {
  const bytes = new TextEncoder().encode(str);
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function updateCompanionCommand() {
  if (!currentPairingToken) {
    el('companion-cmd').textContent = 'Save Broadcaster Settings above to generate your 1-Click Setup Code.';
    return;
  }
  const wsUrl = ebsBaseUrl.replace(/^http:/i, 'ws:').replace(/^https:/i, 'wss:') + '/ws/companion';
  const payload = {
    ebs: wsUrl,
    channel: channelId,
    token: currentPairingToken,
    player: (el('cfg-name').value || '').trim() || 'Runner',
    category: el('cfg-category').value || 'rsg'
  };
  el('companion-cmd').textContent = `AA116-${encodeBase64Url(JSON.stringify(payload))}`;
}

function setStatus(msg, isError = false) {
  const s = el('cfg-status');
  s.textContent = msg;
  s.style.color = isError ? '#f87171' : '#4ade80';
}

async function loadConfig() {
  el('cfg-channel').textContent = channelId;
  el('cfg-ebs-url').value = ebsBaseUrl;

  const headers = {};
  if (jwtToken) headers.Authorization = `Bearer ${jwtToken}`;

  try {
    const resp = await fetch(`${ebsBaseUrl}/api/config/${encodeURIComponent(channelId)}`, { headers });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const data = await resp.json();

    if (data.config) {
      el('cfg-name').value = data.config.broadcasterName || '';
      el('cfg-category').value = data.config.category || 'rsg';
      el('cfg-pb').value = data.config.personalBestFormatted || '';
      el('cfg-delay-enabled').checked = Boolean(data.config.spoilerDelayEnabled);
      el('cfg-extra-delay').value = String(data.config.extraDelaySeconds || 0);
    }
    currentPairingToken = data.pairingToken || '';
    el('cfg-token').value = currentPairingToken || '(Broadcaster auth required)';
    el('cfg-conn-status').textContent = data.companionConnected ? 'Connected (Live)' : 'Not connected yet';
    updateCompanionCommand();
  } catch (err) {
    setStatus(`Could not load config from EBS: ${err.message}`, true);
  }
}

async function saveConfig(ev) {
  ev.preventDefault();
  ebsBaseUrl = (el('cfg-ebs-url').value || window.location.origin).trim().replace(/\/$/, '');

  const payload = {
    channelId,
    broadcasterName: el('cfg-name').value.trim(),
    category: el('cfg-category').value,
    personalBestMs: parsePbToMs(el('cfg-pb').value),
    spoilerDelayEnabled: el('cfg-delay-enabled').checked,
    extraDelaySeconds: Number(el('cfg-extra-delay').value || 0),
    defaultTab: 'overview'
  };

  const headers = { 'Content-Type': 'application/json' };
  if (jwtToken) headers.Authorization = `Bearer ${jwtToken}`;

  try {
    const resp = await fetch(`${ebsBaseUrl}/api/config/${encodeURIComponent(channelId)}`, {
      method: 'POST',
      headers,
      body: JSON.stringify(payload)
    });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);

    // Persist EBS URL in Twitch Broadcaster Configuration Service when running inside Twitch
    if (window.Twitch?.ext?.configuration?.set) {
      window.Twitch.ext.configuration.set('broadcaster', '1', JSON.stringify({ ebsUrl: ebsBaseUrl }));
    }

    updateCompanionCommand();
    setStatus('Settings saved successfully!');
  } catch (err) {
    setStatus(`Save failed: ${err.message}`, true);
  }
}

async function rotateToken() {
  const headers = {};
  if (jwtToken) headers.Authorization = `Bearer ${jwtToken}`;
  try {
    const resp = await fetch(`${ebsBaseUrl}/api/pairing/${encodeURIComponent(channelId)}/rotate`, {
      method: 'POST',
      headers
    });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const data = await resp.json();
    currentPairingToken = data.pairingToken || '';
    el('cfg-token').value = currentPairingToken;
    updateCompanionCommand();
    setStatus('Generated a fresh pairing token. Update your companion launch command!');
  } catch (err) {
    setStatus(`Token rotation failed: ${err.message}`, true);
  }
}

function copyCommand() {
  const txt = el('companion-cmd').textContent || '';
  if (!txt.startsWith('AA116-')) {
    setStatus('Save settings first to generate a Setup Code.', true);
    return;
  }
  navigator.clipboard?.writeText(txt).then(
    () => setStatus('Copied 1-Click Setup Code! Paste it into McAaCompanion.exe.'),
    () => setStatus('Select and copy the Setup Code manually.', true)
  );
}

function init() {
  el('cfg-form').addEventListener('submit', saveConfig);
  el('btn-rotate-token').addEventListener('click', rotateToken);
  el('btn-copy-cmd').addEventListener('click', copyCommand);
  el('cfg-category').addEventListener('change', updateCompanionCommand);
  el('cfg-name').addEventListener('input', updateCompanionCommand);
  el('cfg-ebs-url').addEventListener('input', () => {
    ebsBaseUrl = (el('cfg-ebs-url').value || window.location.origin).trim().replace(/\/$/, '');
    updateCompanionCommand();
  });

  const isLocalHost =
    window.location.hostname === 'localhost' ||
    window.location.hostname === '127.0.0.1';
  const forceLocal = params.get('local') === '1';
  let refHost = '';
  try { refHost = document.referrer ? new URL(document.referrer).hostname : ''; } catch { /* ignore */ }
  const isEmbeddedOnTwitch = /twitch\.tv$/i.test(refHost) || /ext-twitch\.tv$/i.test(window.location.hostname);

  if (window.Twitch && window.Twitch.ext && !forceLocal && (!isLocalHost || isEmbeddedOnTwitch)) {
    let authed = false;
    window.Twitch.ext.onAuthorized((auth) => {
      authed = true;
      channelId = auth.channelId || channelId;
      jwtToken = auth.token || null;
      try {
        const saved = window.Twitch.ext.configuration?.broadcaster?.content;
        if (saved) {
          const parsed = JSON.parse(saved);
          if (parsed.ebsUrl) ebsBaseUrl = parsed.ebsUrl.replace(/\/$/, '');
        }
      } catch {
        // ignore
      }
      loadConfig();
    });
    if (isLocalHost) {
      setTimeout(() => { if (!authed) loadConfig(); }, 1500);
    }
  } else {
    loadConfig();
  }
}

init();
