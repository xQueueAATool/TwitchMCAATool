// ============================================================================
// Main Entrypoint for Twitch Video Component & Twitch Mobile/Below-Stream Panel
// ============================================================================

import { TwitchBridge } from './twitch-bridge.js';
import { TrackerStateManager } from './state-manager.js';
import { UiRenderer } from './ui-renderer.js';
import { setSpriteManifest } from './icons.js';

async function boot() {
  const root = document.getElementById('app-root');
  const mode = document.body.dataset.mode === 'panel' ? 'panel' : 'component';

  const [catalogResp, manifestResp] = await Promise.all([
    fetch('./js/data/aa-1.16.1-data.json'),
    fetch('./js/data/sprite-manifest.json').catch(() => null)
  ]);
  const catalog = await catalogResp.json();
  if (manifestResp && manifestResp.ok) {
    setSpriteManifest(await manifestResp.json());
  }

  const state = new TrackerStateManager(catalog);
  const params = new URLSearchParams(window.location.search);
  if (mode === 'component') {
    state.isExpanded = params.get('expanded') === '1';
  }

  const ui = new UiRenderer(root, state, mode);
  ui.render();

  const bridge = new TwitchBridge({
    onAuth: () => {},
    onWorldRecords: (wr) => {
      state.worldRecords = wr;
      ui.render();
    },
    onConfig: (cfg) => {
      state.config = { ...state.config, ...cfg };
      if (!state.hasExplicitHudPref && typeof cfg.obsOverlayActive === 'boolean') {
        state.showPinnedHud = !cfg.obsOverlayActive;
      }
      ui.render();
    },
    onConnectionChange: (connected) => {
      state.connected = connected;
      ui.render();
    },
    onLatencyChange: (delaySec) => {
      state.effectiveDelaySec = delaySec;
      ui.render();
    },
    onState: (snapshot) => {
      state.applySnapshot(snapshot);
      ui.render();
    },
    onDelta: (delta) => {
      state.applyDelta(delta);
      ui.render();
    }
  });

  bridge.start();

  // Smooth live IGT/RTA + "Refreshed X seconds ago" tick every 500ms
  setInterval(() => ui.updateLiveCounters(), 500);
}

boot().catch((err) => {
  const root = document.getElementById('app-root');
  if (root) {
    root.textContent = `Failed to initialize 1.16.1 AA Tracker: ${err.message}`;
  }
});
