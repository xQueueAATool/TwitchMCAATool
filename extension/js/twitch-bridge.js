// ============================================================================
// Twitch Extension Helper SDK Bridge + Spoiler-Free Latency Delay Buffer
// Falls back cleanly to local WebSocket (/ws/viewer) outside Twitch!
// ============================================================================

import { DEFAULT_PRODUCTION_EBS_URL } from './config-defaults.js';

export class TwitchBridge {
  constructor(handlers) {
    this.handlers = handlers; // { onAuth, onState, onWorldRecords, onConfig, onConnectionChange, onLatencyChange }
    this.params = new URLSearchParams(window.location.search);
    this.channelId = this.params.get('channel') || 'demo-channel';
    const isTwitchCdn = /ext-twitch\.tv$/i.test(window.location.hostname);
    this.ebsBaseUrl = (this.params.get('ebs') || (isTwitchCdn && DEFAULT_PRODUCTION_EBS_URL ? DEFAULT_PRODUCTION_EBS_URL : window.location.origin)).replace(/\/$/, '');
    this.jwtToken = null;
    this.role = 'viewer';
    this.isTwitchEnv = Boolean(window.Twitch && window.Twitch.ext);
    this.hlsLatencySeconds = Number(this.params.get('delay') || 0);
    this.spoilerDelayEnabled = true;
    this.extraDelaySeconds = 0;
    this.hasReceivedInitialState = false;
    this.delayTimers = [];
    this.localWs = null;
    this.reconnectTimer = null;
  }

  start() {
    const isLocalHost =
      window.location.hostname === 'localhost' ||
      window.location.hostname === '127.0.0.1';
    const forceLocal = this.params.get('local') === '1';
    const isEmbeddedOnTwitch =
      /twitch\.tv$/i.test(this._referrerHost()) ||
      /ext-twitch\.tv$/i.test(window.location.hostname);

    if (this.isTwitchEnv && !forceLocal && (!isLocalHost || isEmbeddedOnTwitch)) {
      this._initTwitchSdk();
      // Safety fallback on localhost if Twitch host doesn't fire onAuthorized within 1.5s
      if (isLocalHost) {
        setTimeout(() => {
          if (!this.jwtToken && !this.hasReceivedInitialState) {
            this._initLocalMode();
          }
        }, 1500);
      }
    } else {
      this._initLocalMode();
    }

    // Listen for delay updates from local_preview.html simulator
    window.addEventListener('message', (ev) => {
      if (!ev.data || typeof ev.data !== 'object') return;
      if (ev.data.type === 'SET_SIMULATED_DELAY') {
        this.hlsLatencySeconds = Math.max(0, Number(ev.data.seconds) || 0);
        this.handlers.onLatencyChange?.(this.getEffectiveDelaySeconds());
      }
    });
  }

  getEffectiveDelaySeconds() {
    if (!this.spoilerDelayEnabled) return 0;
    return Math.max(0, Math.round(this.hlsLatencySeconds + this.extraDelaySeconds));
  }

  setDelayConfig(enabled, extraSeconds = 0) {
    this.spoilerDelayEnabled = Boolean(enabled);
    this.extraDelaySeconds = Math.max(0, Number(extraSeconds) || 0);
    this.handlers.onLatencyChange?.(this.getEffectiveDelaySeconds());
  }

  async _initTwitchSdk() {
    const ext = window.Twitch.ext;
    ext.onContext((context) => {
      if (typeof context.hlsLatencyBroadcaster === 'number' && !Number.isNaN(context.hlsLatencyBroadcaster)) {
        this.hlsLatencySeconds = Math.max(0, context.hlsLatencyBroadcaster);
        this.handlers.onLatencyChange?.(this.getEffectiveDelaySeconds());
      }
    });

    ext.onAuthorized(async (auth) => {
      this.channelId = auth.channelId || this.channelId;
      this.jwtToken = auth.token || null;
      this.handlers.onAuth?.({ channelId: this.channelId, isTwitch: true });

      // Load broadcaster settings from Twitch Configuration Service if configured
      try {
        const cfgContent = ext.configuration?.broadcaster?.content;
        if (cfgContent) {
          const parsed = JSON.parse(cfgContent);
          if (parsed.ebsUrl) this.ebsBaseUrl = parsed.ebsUrl.replace(/\/$/, '');
          const cfgUpdate = {};
          if (typeof parsed.obsOverlayActive === 'boolean') cfgUpdate.obsOverlayActive = parsed.obsOverlayActive;
          if (parsed.hudPosition) cfgUpdate.hudPosition = parsed.hudPosition;
          if (Object.keys(cfgUpdate).length > 0) {
            this.handlers.onConfig?.(cfgUpdate);
          }
        }
      } catch {
        // Use default ebsBaseUrl
      }

      await this.fetchInitialData();
      if (/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(this.ebsBaseUrl)) {
        this._connectLocalWebSocket();
      }
    });

    ext.listen('broadcast', (_target, _contentType, message) => {
      try {
        const delta = JSON.parse(message);
        this._scheduleWithDelay(() => this._handlePubSubDelta(delta));
      } catch {
        // Ignore malformed PubSub payloads
      }
    });
  }

  async _initLocalMode() {
    this.handlers.onAuth?.({ channelId: this.channelId, isTwitch: false });
    this.handlers.onLatencyChange?.(this.getEffectiveDelaySeconds());
    await this.fetchInitialData();
    this._connectLocalWebSocket();
  }

  async fetchInitialData() {
    try {
      const [stateResp, wrResp] = await Promise.all([
        this._apiGet(`/api/state/${encodeURIComponent(this.channelId)}`),
        this._apiGet('/api/world-records')
      ]);

      if (wrResp) {
        this.handlers.onWorldRecords?.(wrResp);
      }
      if (stateResp) {
        if (stateResp.config) {
          this.setDelayConfig(stateResp.config.spoilerDelayEnabled, stateResp.config.extraDelaySeconds || 0);
          this.handlers.onConfig?.(stateResp.config);
        }
        this.handlers.onConnectionChange?.(Boolean(stateResp.companionConnected));
        if (stateResp.snapshot) {
          this.hasReceivedInitialState = true;
          this.handlers.onState?.(stateResp.snapshot, { isInitial: true });
        }
      }
    } catch {
      this.handlers.onConnectionChange?.(false);
    }
  }

  async _handlePubSubDelta(delta) {
    this.handlers.onConnectionChange?.(true);
    if (!this.hasReceivedInitialState || delta.refreshRequired || delta.inventoryChanged) {
      const stateResp = await this._apiGet(`/api/state/${encodeURIComponent(this.channelId)}`);
      if (stateResp?.snapshot) {
        this.hasReceivedInitialState = true;
        this.handlers.onState?.(stateResp.snapshot, { isInitial: false });
      }
      return;
    }
    this.handlers.onDelta?.(delta);
  }

  _connectLocalWebSocket() {
    if (this.localWs) {
      try { this.localWs.close(); } catch { /* ignore */ }
    }

    const wsBase = this.ebsBaseUrl.replace(/^http:/i, 'ws:').replace(/^https:/i, 'wss:');
    const wsUrl = `${wsBase}/ws/viewer?channel=${encodeURIComponent(this.channelId)}`;

    try {
      const ws = new WebSocket(wsUrl);
      this.localWs = ws;

      ws.addEventListener('open', () => {
        this.handlers.onConnectionChange?.(true);
      });

      ws.addEventListener('message', (ev) => {
        try {
          const msg = JSON.parse(ev.data);
          if (msg.type === 'snapshot_update' && msg.snapshot) {
            if (!this.hasReceivedInitialState) {
              this.hasReceivedInitialState = true;
              this.handlers.onState?.(msg.snapshot, { isInitial: true });
            } else {
              this._scheduleWithDelay(() => {
                this.handlers.onState?.(msg.snapshot, { isInitial: false });
              });
            }
          }
        } catch {
          // Ignore malformed frame
        }
      });

      ws.addEventListener('close', () => {
        this.handlers.onConnectionChange?.(false);
        clearTimeout(this.reconnectTimer);
        this.reconnectTimer = setTimeout(() => this._connectLocalWebSocket(), 2500);
      });

      ws.addEventListener('error', () => {
        try { ws.close(); } catch { /* ignore */ }
      });
    } catch {
      clearTimeout(this.reconnectTimer);
      this.reconnectTimer = setTimeout(() => this._connectLocalWebSocket(), 3000);
    }
  }

  _scheduleWithDelay(fn) {
    const delayMs = this.getEffectiveDelaySeconds() * 1000;
    if (delayMs <= 0) {
      fn();
      return;
    }
    const timer = setTimeout(() => {
      this.delayTimers = this.delayTimers.filter((t) => t !== timer);
      fn();
    }, delayMs);
    this.delayTimers.push(timer);
  }

  _referrerHost() {
    try {
      return document.referrer ? new URL(document.referrer).hostname : '';
    } catch {
      return '';
    }
  }

  async _apiGet(path) {
    const headers = {};
    if (this.jwtToken) {
      headers.Authorization = `Bearer ${this.jwtToken}`;
    }
    const resp = await fetch(`${this.ebsBaseUrl}${path}`, { headers });
    if (!resp.ok) return null;
    return resp.json();
  }
}
