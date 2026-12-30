// ============================================================================
// Standalone Transparent OBS Browser Source Overlay (obs_overlay.html)
// Read-only compact HUD for Twitch VODs, Clips, YouTube Live/Uploads & Kick.
// 100% CSP-compliant, zero inline scripts/handlers.
// ============================================================================

import { TrackerStateManager, formatTimeMs } from './state-manager.js';
import { setSpriteManifest, renderAdvancementIcon, renderItemIcon } from './icons.js';
import { DEFAULT_PRODUCTION_EBS_URL } from './config-defaults.js';

function esc(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

const ITEM_ALIASES = {
  beacon: 'pickup:beacon_blocks',
  beacon_blocks: 'pickup:beacon_blocks',
  gold: 'pickup:beacon_blocks',
  debris: 'pickup:debris_tnt',
  debris_tnt: 'pickup:debris_tnt',
  tnt: 'pickup:debris_tnt',
  skulls: 'pickup:skulls',
  wither_skulls: 'pickup:skulls',
  shells: 'pickup:shells',
  nautilus: 'pickup:shells',
  trident: 'pickup:trident',
  god_apple: 'pickup:god_apple',
  egap: 'pickup:god_apple',
  hives: 'pickup:hives',
  beehives: 'pickup:hives',
  biomes: 'adv:minecraft:adventure/adventuring_time',
  nether_biomes: 'adv:minecraft:nether/explore_nether',
  mobs: 'adv:minecraft:adventure/kill_all_mobs',
  monsters: 'adv:minecraft:adventure/kill_all_mobs',
  foods: 'adv:minecraft:husbandry/balanced_diet',
  food: 'adv:minecraft:husbandry/balanced_diet',
  animals: 'adv:minecraft:husbandry/bred_all_animals',
  cats: 'adv:minecraft:husbandry/complete_catalogue',
  hdwgh: 'adv:minecraft:nether/all_effects',
  potions: 'adv:minecraft:nether/all_potions'
};

const DEFAULT_ITEMS = [
  'pickup:beacon_blocks',
  'pickup:debris_tnt',
  'pickup:skulls',
  'pickup:shells',
  'pickup:trident',
  'pickup:god_apple',
  'pickup:hives'
];

function parseBool(val, fallback) {
  if (val === null || val === undefined || val === '') return fallback;
  const v = String(val).toLowerCase();
  if (v === '0' || v === 'false' || v === 'off' || v === 'no') return false;
  if (v === '1' || v === 'true' || v === 'on' || v === 'yes') return true;
  return fallback;
}

function resolveSelectedKeys(rawParam) {
  if (rawParam === null) return DEFAULT_ITEMS;
  const clean = rawParam.trim();
  if (!clean || clean === 'none' || clean === '0') return [];
  if (clean === 'all') {
    return [
      ...DEFAULT_ITEMS,
      'adv:minecraft:adventure/adventuring_time',
      'adv:minecraft:adventure/kill_all_mobs',
      'adv:minecraft:husbandry/balanced_diet',
      'adv:minecraft:husbandry/bred_all_animals',
      'adv:minecraft:husbandry/complete_catalogue',
      'adv:minecraft:nether/explore_nether'
    ];
  }

  const out = [];
  const seen = new Set();
  for (const part of clean.split(',')) {
    const token = part.trim().toLowerCase();
    if (!token) continue;
    let key = ITEM_ALIASES[token] || null;
    if (!key) {
      if (token.startsWith('pickup:') || token.startsWith('adv:')) key = token;
      else if (token.includes(':')) key = `adv:${token}`;
      else key = `pickup:${token}`;
    }
    if (!seen.has(key)) {
      seen.add(key);
      out.push(key);
    }
  }
  return out;
}

async function boot() {
  const root = document.getElementById('obs-root');
  if (!root) return;

  const params = new URLSearchParams(window.location.search);
  const channelId = (params.get('channel') || 'demo-channel').trim() || 'demo-channel';
  const isTwitchCdn = /ext-twitch\.tv$/i.test(window.location.hostname);
  const ebsBaseUrl = (
    params.get('ebs') ||
    (isTwitchCdn && DEFAULT_PRODUCTION_EBS_URL ? DEFAULT_PRODUCTION_EBS_URL : window.location.origin)
  ).replace(/\/$/, '');

  const layout = params.get('layout') === 'col' || params.get('layout') === 'vertical' ? 'col' : 'row';
  const showBadge = parseBool(params.get('badge'), true);
  const showTimer = parseBool(params.get('timer'), true);
  const showLabels = parseBool(params.get('label'), true);
  const bgStyle = params.get('bg') === 'pill' ? 'pill' : 'none';
  const align = ['left', 'center', 'right'].includes(params.get('align')) ? params.get('align') : 'left';
  const scaleRaw = Number(params.get('scale') || 1);
  const scale = Number.isFinite(scaleRaw) ? Math.max(0.5, Math.min(3, scaleRaw)) : 1;
  const selectedKeys = resolveSelectedKeys(params.get('items'));

  const [catalogResp, manifestResp] = await Promise.all([
    fetch('./js/data/aa-1.16.1-data.json'),
    fetch('./js/data/sprite-manifest.json').catch(() => null)
  ]);
  const catalog = await catalogResp.json();
  if (manifestResp && manifestResp.ok) {
    setSpriteManifest(await manifestResp.json());
  }

  const state = new TrackerStateManager(catalog);
  state.pinnedIds = new Set(selectedKeys);

  let lastHtml = '';
  let ws = null;
  let reconnectTimer = null;

  root.classList.add(`obs-layout-${layout}`, `obs-bg-${bgStyle}`, `obs-align-${align}`);
  if (scale !== 1) {
    root.style.transform = `scale(${scale})`;
    root.style.transformOrigin = align === 'right' ? 'top right' : (align === 'center' ? 'top center' : 'top left');
  }

  function updateClockOnly() {
    const igtEl = root.querySelector('[data-obs="igt"]');
    if (igtEl) igtEl.textContent = formatTimeMs(state.getLiveIgtMs());
  }

  function render() {
    const snap = state.snapshot;
    const doneCount = snap?.advancements?.completedCount || 0;
    const totalCount = catalog.totalAdvancements || 80;
    const entries = state.getPinnedHudEntries();
    const isPaused = Boolean(snap?.timer?.isPaused);
    const dotClass = !state.connected ? 'offline' : (isPaused ? 'paused' : '');

    const badgeHtml = showBadge ? `
      <div class="obs-badge">
        ${renderAdvancementIcon('minecraft:story/root', 'grass_block', 'obs-badge-icon')}
        <div class="obs-badge-text">
          <div class="obs-badge-top">
            <span class="live-dot ${dotClass}"></span>
            <span>AA 1.16.1</span>
          </div>
          <div class="obs-badge-bottom">
            <span class="obs-count">${doneCount}/${totalCount}</span>
            ${showTimer ? `<span class="obs-igt" data-obs="igt">${esc(formatTimeMs(state.getLiveIgtMs()))}</span>` : ''}
          </div>
        </div>
      </div>` : '';

    const tilesHtml = entries.length > 0 ? `
      <div class="obs-items-strip">
        ${entries.map((item) => `
          <div class="obs-tile frame-${esc(item.frame)} ${item.done ? 'done' : ''}">
            <div class="pinned-mini-frame obs-tile-frame">
              ${item.iconType === 'adv'
                ? renderAdvancementIcon(item.advId, item.icon, 'pinned-mini-icon obs-tile-icon')
                : renderItemIcon(item.icon, 'pinned-mini-icon obs-tile-icon')}
            </div>
            <div class="obs-tile-text">
              ${showLabels ? `<span class="obs-tile-label">${esc(item.label)}</span>` : ''}
              <span class="obs-tile-sub">${esc(showLabels ? item.sublabel : ((item.pinKey === 'pickup:trident' || item.pinKey === 'pickup:god_apple') ? (item.done ? '✓' : '0/1') : item.sublabel))}</span>
            </div>
          </div>`).join('')}
      </div>` : '';

    const nextHtml = `${badgeHtml}${tilesHtml}`;
    if (nextHtml !== lastHtml) {
      lastHtml = nextHtml;
      root.innerHTML = nextHtml;
    } else {
      updateClockOnly();
    }
  }

  async function fetchInitial() {
    try {
      const resp = await fetch(`${ebsBaseUrl}/api/state/${encodeURIComponent(channelId)}`);
      if (!resp.ok) return;
      const data = await resp.json();
      if (data.config) state.config = { ...state.config, ...data.config };
      state.connected = Boolean(data.companionConnected);
      if (data.snapshot) state.applySnapshot(data.snapshot);
      render();
    } catch {
      state.connected = false;
      render();
    }
  }

  function connectWs() {
    if (ws) {
      try { ws.close(); } catch { /* ignore */ }
    }
    const wsBase = ebsBaseUrl.replace(/^http:/i, 'ws:').replace(/^https:/i, 'wss:');
    const wsUrl = `${wsBase}/ws/viewer?channel=${encodeURIComponent(channelId)}`;
    try {
      ws = new WebSocket(wsUrl);
      ws.addEventListener('open', () => {
        state.connected = true;
        render();
      });
      ws.addEventListener('message', (ev) => {
        try {
          const msg = JSON.parse(ev.data);
          if (msg.type === 'snapshot_update' && msg.snapshot) {
            state.connected = true;
            state.applySnapshot(msg.snapshot);
            render();
          }
        } catch {
          // Ignore malformed frame
        }
      });
      ws.addEventListener('close', () => {
        state.connected = false;
        render();
        clearTimeout(reconnectTimer);
        reconnectTimer = setTimeout(connectWs, 3000);
      });
      ws.addEventListener('error', () => {
        try { ws.close(); } catch { /* ignore */ }
      });
    } catch {
      clearTimeout(reconnectTimer);
      reconnectTimer = setTimeout(connectWs, 4000);
    }
  }

  render();
  await fetchInitial();
  connectWs();
  setInterval(updateClockOnly, 500);
}

boot().catch((err) => {
  const root = document.getElementById('obs-root');
  if (root) {
    root.textContent = `OBS Overlay error: ${err.message}`;
  }
});
