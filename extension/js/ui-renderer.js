// ============================================================================
// AATool-Styled End-Sky UI Renderer (100% CSP-compliant, zero inline handlers)
// ============================================================================

import {
  renderAdvancementIcon,
  renderItemIcon,
  renderCriterionIcon,
  renderEmptySlotOutline,
  renderRecipeBookIcon,
  renderPlayerDollSvg
} from './icons.js';
import { formatTimeMs, formatItemName, formatRoman } from './state-manager.js';

function esc(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export class UiRenderer {
  constructor(rootEl, state, mode) {
    this.root = rootEl;
    this.state = state;
    this.mode = mode; // 'component' | 'panel'
    this._shellMounted = false;
    this._lastDockHtml = null;
    this._lastTabsHtml = null;
    this._lastHeaderHtml = null;
    this._lastBodyHtml = null;
    this._lastModalHtml = null;
    this._lastMainTab = null;
    this._suppressScrollReset = false;
    this._suppressNextToggleClick = false;
    this._dragState = null;
    this._bindDelegatedEvents();
  }

  _bindDelegatedEvents() {
    this.root.addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-action]');
      if (!btn) return;
      const action = btn.dataset.action;

      if (action === 'toggle-dock') {
        if (this._suppressNextToggleClick) {
          this._suppressNextToggleClick = false;
          return;
        }
        this.state.isExpanded = !this.state.isExpanded;
        this.render();
      } else if (action === 'toggle-pinned-hud') {
        this.state.showPinnedHud = !this.state.showPinnedHud;
        this.state.saveHudPrefs(true);
        this.render();
      } else if (action === 'toggle-pinned-layout') {
        this.state.pinnedHudLayout = this.state.pinnedHudLayout === 'vertical' ? 'horizontal' : 'vertical';
        this.state.saveHudPrefs();
        this.render();
      } else if (action === 'toggle-pin-item') {
        ev.stopPropagation();
        this.state.togglePin(btn.dataset.pinKey);
        this.render();
      } else if (action === 'open-pinned-guide') {
        this.state.isExpanded = true;
        this.state.openGuideAdvId = btn.dataset.advId;
        this.render();
      } else if (action === 'set-main-tab') {
        this.state.activeMainTab = btn.dataset.tab;
        this.render();
      } else if (action === 'jump-category') {
        this.state.activeMainTab = 'categories';
        this.state.activeCategory = btn.dataset.cat;
        this.render();
      } else if (action === 'set-category') {
        this.state.activeCategory = btn.dataset.cat;
        this.render();
      } else if (action === 'set-vanilla-tab') {
        this.state.activeVanillaTab = btn.dataset.vtab;
        this.render();
      } else if (action === 'set-filter') {
        this.state.statusFilter = btn.dataset.filter;
        this.render();
      } else if (action === 'open-guide') {
        this.state.openGuideAdvId = btn.dataset.advId;
        this.render();
      } else if (action === 'close-guide') {
        this.state.openGuideAdvId = null;
        this.render();
      } else if (action === 'close-guide-backdrop') {
        if (ev.target === btn) {
          this.state.openGuideAdvId = null;
          this.render();
        }
      } else if (action === 'toggle-shulker') {
        const idx = Number(btn.dataset.shulkerIdx);
        if (this.state.expandedShulkers.has(idx)) this.state.expandedShulkers.delete(idx);
        else this.state.expandedShulkers.add(idx);
        this.renderBodyOnly();
      } else if (action === 'inspect-item') {
        if (btn.dataset.shulkerIdx !== undefined) {
          const idx = Number(btn.dataset.shulkerIdx);
          this.state.expandedShulkers.add(idx);
          this.renderBodyOnly();
          const card = this.root.querySelector(`[data-shulker-card="${idx}"]`);
          card?.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
        }
      }
    });

    this.root.addEventListener('input', (ev) => {
      const el = ev.target;
      if (el.matches('[data-input="cat-search"]')) {
        this.state.searchQuery = el.value;
        this.renderBodyOnly();
      } else if (el.matches('[data-input="inv-search"]')) {
        this.state.inventorySearch = el.value;
        this.renderBodyOnly();
      }
    });

    // Authentic Minecraft floating hover tooltip on any inventory / armor / shulker item slot
    this.root.addEventListener('mouseover', (ev) => {
      const slot = ev.target.closest('[data-item-json]');
      const tip = this.root.querySelector('#mc-hover-tooltip');
      if (!tip) return;
      if (!slot) {
        tip.classList.add('hidden');
        return;
      }
      try {
        const it = JSON.parse(slot.dataset.itemJson);
        const title = it.customName ? `${it.customName}` : formatItemName(it.id);
        const subType = it.customName ? `<div class="mc-tip-sub">${esc(formatItemName(it.id))}</div>` : '';
        const enchHtml = (it.enchantments || [])
          .map((e) => `<div class="mc-tip-ench">${esc(formatItemName(e.id))} ${esc(formatRoman(e.level))}</div>`)
          .join('');
        const potHtml = it.potion ? `<div class="mc-tip-pot">${esc(formatItemName(it.potion))}</div>` : '';
        const shulkerHint = it.isShulker ? `<div class="mc-tip-hint">Click to open Shulker Box</div>` : '';
        const titleClass = (it.enchantments?.length || it.id === 'minecraft:enchanted_golden_apple') ? 'mc-tip-title enchanted' : 'mc-tip-title';
        tip.innerHTML = `<div class="${titleClass}">${esc(title)}${it.count > 1 ? ` ×${it.count}` : ''}</div>${subType}${enchHtml}${potHtml}${shulkerHint}`;
        tip.classList.remove('hidden');
        this._positionHoverTooltip(tip, ev);
      } catch {
        tip.classList.add('hidden');
      }
    });

    this.root.addEventListener('mousemove', (ev) => {
      const tip = this.root.querySelector('#mc-hover-tooltip');
      if (!tip || tip.classList.contains('hidden')) return;
      if (!ev.target.closest('[data-item-json]')) {
        tip.classList.add('hidden');
        return;
      }
      this._positionHoverTooltip(tip, ev);
    });

    this.root.addEventListener('mouseleave', () => {
      const tip = this.root.querySelector('#mc-hover-tooltip');
      if (tip) tip.classList.add('hidden');
    });

    // Double-click drag grip to reset back to broadcaster's default button position
    this.root.addEventListener('dblclick', (ev) => {
      if (!ev.target.closest('[data-action="drag-dock"]')) return;
      this.state.resetDockPos();
      this._applyDockPosition();
    });

    // Smooth drag-and-drop repositioning of the collapsed AA 1.16.1 button (via grip or >6px drag on toggle button)
    this.root.addEventListener('pointerdown', (ev) => {
      if (this.mode !== 'component' || this.state.isExpanded || ev.button !== 0) return;
      const grip = ev.target.closest('[data-action="drag-dock"]');
      const toggleBtn = ev.target.closest('[data-action="toggle-dock"]');
      if (!grip && !toggleBtn) return;

      const dockEl = this.root.querySelector('[data-slot="dock"]');
      if (!dockEl) return;

      const rect = dockEl.getBoundingClientRect();
      this._dragState = {
        pointerId: ev.pointerId,
        isGrip: Boolean(grip),
        startX: ev.clientX,
        startY: ev.clientY,
        offsetX: ev.clientX - rect.left,
        offsetY: ev.clientY - rect.top,
        moved: false
      };
      if (grip) {
        ev.preventDefault();
        dockEl.classList.add('is-dragging');
      }
    });

    window.addEventListener('pointermove', (ev) => {
      const d = this._dragState;
      if (!d || ev.pointerId !== d.pointerId) return;

      const dx = ev.clientX - d.startX;
      const dy = ev.clientY - d.startY;
      if (!d.moved && Math.hypot(dx, dy) < 6 && !d.isGrip) return;

      const dockEl = this.root.querySelector('[data-slot="dock"]');
      if (!dockEl) return;

      d.moved = true;
      dockEl.classList.add('is-dragging');
      const pad = 6;
      const vw = Math.max(100, window.innerWidth);
      const vh = Math.max(100, window.innerHeight);
      const maxX = Math.max(pad, vw - dockEl.offsetWidth - pad);
      const maxY = Math.max(pad, vh - dockEl.offsetHeight - pad);
      const clampedX = Math.max(pad, Math.min(maxX, ev.clientX - d.offsetX));
      const clampedY = Math.max(pad, Math.min(maxY, ev.clientY - d.offsetY));

      dockEl.style.left = `${clampedX}px`;
      dockEl.style.top = `${clampedY}px`;
      dockEl.style.right = 'auto';
      dockEl.style.bottom = 'auto';
      dockEl.style.transform = 'none';

      const xPct = (clampedX / Math.max(1, maxX)) * 100;
      const yPct = (clampedY / Math.max(1, maxY)) * 100;
      this.state.dockPos = { xPct, yPct };
      dockEl.classList.toggle('dock-flip-right', xPct > 55);
      dockEl.classList.toggle('dock-flip-bottom', yPct > 65);
    });

    const endDrag = (ev) => {
      const d = this._dragState;
      if (!d || ev.pointerId !== d.pointerId) return;
      const dockEl = this.root.querySelector('[data-slot="dock"]');
      dockEl?.classList.remove('is-dragging');
      if (d.moved) {
        if (!d.isGrip) this._suppressNextToggleClick = true;
        this.state.saveHudPrefs(false);
        this._applyDockPosition();
      }
      this._dragState = null;
    };
    window.addEventListener('pointerup', endDrag);
    window.addEventListener('pointercancel', endDrag);
    window.addEventListener('resize', () => this._applyDockPosition());
  }

  _applyDockPosition() {
    if (this.mode !== 'component') return;
    const compRoot = this.root.querySelector('.component-root');
    const dockEl = this.root.querySelector('[data-slot="dock"]');
    if (!compRoot || !dockEl) return;

    const anchor = this.state.getEffectiveDockAnchor();
    compRoot.classList.toggle('anchor-right', anchor.alignRight);
    compRoot.classList.toggle('anchor-bottom', anchor.alignBottom);
    compRoot.classList.toggle('anchor-center-y', anchor.alignCenterY);

    if (this.state.isExpanded) return;

    dockEl.classList.toggle('dock-flip-right', anchor.alignRight);
    dockEl.classList.toggle('dock-flip-bottom', anchor.alignBottom);

    if (anchor.mode === 'custom') {
      const pad = 6;
      const maxX = Math.max(pad, window.innerWidth - dockEl.offsetWidth - pad);
      const maxY = Math.max(pad, window.innerHeight - dockEl.offsetHeight - pad);
      const px = Math.max(pad, Math.min(maxX, (anchor.xPct / 100) * maxX));
      const py = Math.max(pad, Math.min(maxY, (anchor.yPct / 100) * maxY));
      dockEl.style.left = `${px}px`;
      dockEl.style.top = `${py}px`;
      dockEl.style.right = 'auto';
      dockEl.style.bottom = 'auto';
      dockEl.style.transform = 'none';
    } else {
      dockEl.style.left = anchor.alignRight ? 'auto' : '12px';
      dockEl.style.right = anchor.alignRight ? '12px' : 'auto';
      if (anchor.alignCenterY) {
        dockEl.style.top = '50%';
        dockEl.style.bottom = 'auto';
        dockEl.style.transform = 'translateY(-50%)';
      } else {
        dockEl.style.top = anchor.alignBottom ? 'auto' : '12px';
        dockEl.style.bottom = anchor.alignBottom ? '12px' : 'auto';
        dockEl.style.transform = 'none';
      }
    }
  }

  _positionHoverTooltip(tip, ev) {
    const pad = 14;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const rect = tip.getBoundingClientRect();
    let left = ev.clientX + pad;
    let top = ev.clientY - 12;
    if (left + rect.width > vw - 8) left = Math.max(8, ev.clientX - rect.width - pad);
    if (top + rect.height > vh - 8) top = Math.max(8, vh - rect.height - 8);
    if (top < 8) top = 8;
    tip.style.left = `${left}px`;
    tip.style.top = `${top}px`;
  }

  /**
   * Fast live clock + "Refreshed X seconds ago" update (runs every 500ms without re-rendering DOM lists)
   */
  updateLiveCounters() {
    const liveIgt = this.state.getLiveIgtMs();
    const igtStr = formatTimeMs(liveIgt);
    const rtaStr = formatTimeMs(this.state.getLiveRtaMs());
    const secAgo = this.state.getSecondsSinceRefresh();
    const refreshStr = secAgo === null
      ? 'Waiting for Companion App...'
      : (secAgo < 2 ? 'Refreshed just now' : `Refreshed ${secAgo} seconds ago`);

    const igtEl = this.root.querySelector('[data-live="igt"]');
    if (igtEl) igtEl.textContent = igtStr;
    const dockIgtEl = this.root.querySelector('[data-live="dock-igt"]');
    if (dockIgtEl) dockIgtEl.textContent = igtStr;
    const rtaEl = this.root.querySelector('[data-live="rta"]');
    if (rtaEl) rtaEl.textContent = `RTA ${rtaStr}`;
    const refEl = this.root.querySelector('[data-live="refreshed"]');
    if (refEl) refEl.textContent = refreshStr;

    const recIgtEl = this.root.querySelector('[data-live="records-igt"]');
    const recProjEl = this.root.querySelector('[data-live="records-proj"]');
    if (recIgtEl || recProjEl) {
      const done = this.state.snapshot?.advancements?.completedCount || 0;
      const projectedMs = done >= 8 && liveIgt > 0 ? Math.round((liveIgt / done) * 80) : 0;
      if (recIgtEl) recIgtEl.textContent = igtStr;
      if (recProjEl) recProjEl.textContent = formatTimeMs(projectedMs);
    }
  }

  _ensureShell() {
    if (this._shellMounted) return;
    this._shellMounted = true;

    if (this.mode === 'component') {
      this.root.innerHTML = `
        <div class="component-root">
          <div class="dock-collapsed-stack" data-slot="dock"></div>
          <div class="mc-window-wrap" data-slot="window-wrap">
            <nav class="mc-folder-tabs" data-slot="tabs"></nav>
            <div class="mc-window-frame">
              <header class="mc-window-header" data-slot="header"></header>
              <div class="mc-viewport-inset mc-canvas-bg">
                <div class="tracker-body" data-slot="body"></div>
              </div>
              <footer class="mc-disclaimer-footer">Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.</footer>
            </div>
          </div>
          <div data-slot="modal"></div>
          <div id="mc-hover-tooltip" class="mc-hover-tooltip hidden"></div>
        </div>`;
    } else {
      this.root.innerHTML = `
        <div class="panel-wrap">
          <nav class="mc-folder-tabs" data-slot="tabs"></nav>
          <div class="mc-window-frame">
            <header class="mc-window-header" data-slot="header"></header>
            <div class="mc-viewport-inset mc-canvas-bg">
              <div class="tracker-body" data-slot="body"></div>
            </div>
            <footer class="mc-disclaimer-footer">Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.</footer>
          </div>
          <div data-slot="modal"></div>
          <div id="mc-hover-tooltip" class="mc-hover-tooltip hidden"></div>
        </div>`;
    }

    const bodyEl = this.root.querySelector('[data-slot="body"]');
    if (bodyEl) {
      const cancelRestore = () => { this._suppressScrollReset = false; };
      bodyEl.addEventListener('wheel', cancelRestore, { passive: true });
      bodyEl.addEventListener('touchstart', cancelRestore, { passive: true });
      bodyEl.addEventListener('pointerdown', cancelRestore, { passive: true });
    }
  }

  _patchBody(nextBodyHtml, resetScroll = false) {
    const bodyEl = this.root.querySelector('[data-slot="body"]');
    if (!bodyEl) return;
    if (nextBodyHtml === this._lastBodyHtml && !resetScroll) return;

    const prevScroll = resetScroll ? 0 : bodyEl.scrollTop;
    const activeEl = document.activeElement;
    const activeInputTag = activeEl && bodyEl.contains(activeEl) ? (activeEl.dataset?.input ?? null) : null;
    const selStart = activeInputTag ? (activeEl.selectionStart ?? null) : null;

    this._lastBodyHtml = nextBodyHtml;
    bodyEl.innerHTML = nextBodyHtml;
    bodyEl.scrollTop = prevScroll;

    if (prevScroll > 0) {
      this._suppressScrollReset = true;
      requestAnimationFrame(() => {
        if (this._suppressScrollReset && Math.abs(bodyEl.scrollTop - prevScroll) > 2) {
          bodyEl.scrollTop = prevScroll;
        }
        this._suppressScrollReset = false;
      });
    }

    if (activeInputTag) {
      const restored = bodyEl.querySelector(`[data-input="${activeInputTag}"]`);
      if (restored) {
        restored.focus({ preventScroll: true });
        if (selStart !== null) restored.setSelectionRange(selStart, selStart);
      }
    }
  }

  render() {
    this._ensureShell();

    const snap = this.state.snapshot;
    const doneCount = snap?.advancements?.completedCount || 0;
    const totalCount = this.state.catalog.totalAdvancements || 80;

    if (this.mode === 'component') {
      const dockEl = this.root.querySelector('[data-slot="dock"]');
      const winEl = this.root.querySelector('[data-slot="window-wrap"]');
      if (winEl) winEl.classList.toggle('hidden', !this.state.isExpanded);

      if (dockEl) {
        dockEl.classList.toggle('hidden', this.state.isExpanded);
        if (this.state.isExpanded) {
          if (this._lastDockHtml !== '') {
            this._lastDockHtml = '';
            dockEl.innerHTML = '';
          }
          this._applyDockPosition();
        } else {
          const pinnedEntries = this.state.showPinnedHud ? this.state.getPinnedHudEntries() : [];
          const nextDockHtml = `
            <div class="dock-toast-row">
              <button class="mc-btn mini-hud-ctrl dock-drag-handle"
                      data-action="drag-dock"
                      title="Drag to move button anywhere (double-click to reset)">⋮⋮</button>
              <button class="dock-toggle-tab" data-action="toggle-dock" title="Open tracker (drag to move anywhere)">
                ${renderAdvancementIcon('minecraft:story/root', 'grass_block', '')}
                <div class="toast-text-col">
                  <div class="toast-top-line">
                    <span class="live-dot ${this.state.connected ? '' : 'offline'}"></span>
                    <span>AA 1.16.1</span>
                  </div>
                  <div class="toast-bottom-line">
                    <span>${doneCount}/${totalCount}</span>
                    <span class="tab-badge-timer" data-live="dock-igt"></span>
                  </div>
                </div>
              </button>
              <button class="mc-btn mini-hud-ctrl ${this.state.showPinnedHud ? 'active-pin' : ''}"
                      data-action="toggle-pinned-hud"
                      title="Toggle on-screen goals while closed">
                ${this.state.showPinnedHud ? 'HUD ON' : 'HUD OFF'}
              </button>
              ${this.state.showPinnedHud ? `
                <button class="mc-btn mini-hud-ctrl mini-hud-dir"
                        data-action="toggle-pinned-layout"
                        title="Switch between Horizontal Row and Vertical Column">
                  ${this.state.pinnedHudLayout === 'vertical' ? '↔' : '↕'}
                </button>` : ''}
            </div>
            ${this.state.showPinnedHud && pinnedEntries.length > 0 ? `
              <div class="pinned-hud-strip layout-${this.state.pinnedHudLayout}">
                ${pinnedEntries.map((item) => `
                  <button class="pinned-mini-tile frame-${esc(item.frame)} ${item.done ? 'done' : ''}"
                          data-action="open-pinned-guide"
                          data-adv-id="${esc(item.guideAdvId)}"
                          title="${esc(item.label)}: ${esc(item.sublabel)} (Click for guide)">
                    <div class="pinned-mini-frame">
                      ${item.iconType === 'adv'
                        ? renderAdvancementIcon(item.advId, item.icon, 'pinned-mini-icon')
                        : renderItemIcon(item.icon, 'pinned-mini-icon')}
                    </div>
                    <div class="pinned-mini-text">
                      <span class="pinned-mini-label">${esc(item.label)}</span>
                      <span class="pinned-mini-sub">${esc(item.sublabel)}</span>
                    </div>
                  </button>`).join('')}
              </div>` : ''}`;
          if (nextDockHtml !== this._lastDockHtml) {
            this._lastDockHtml = nextDockHtml;
            dockEl.innerHTML = nextDockHtml;
          }
          this._applyDockPosition();
        }
      }
    }

    const tabsEl = this.root.querySelector('[data-slot="tabs"]');
    const nextTabsHtml = this._renderMainTabsInner();
    if (tabsEl && nextTabsHtml !== this._lastTabsHtml) {
      this._lastTabsHtml = nextTabsHtml;
      tabsEl.innerHTML = nextTabsHtml;
    }

    const headerEl = this.root.querySelector('[data-slot="header"]');
    const nextHeaderHtml = this._renderHeaderInner(doneCount, totalCount);
    if (headerEl && nextHeaderHtml !== this._lastHeaderHtml) {
      this._lastHeaderHtml = nextHeaderHtml;
      headerEl.innerHTML = nextHeaderHtml;
    }

    const tabChanged = this._lastMainTab !== null && this._lastMainTab !== this.state.activeMainTab;
    this._lastMainTab = this.state.activeMainTab;
    this._patchBody(this._renderActiveTabBody(), tabChanged);

    const modalEl = this.root.querySelector('[data-slot="modal"]');
    const nextModalHtml = this._renderGuideModal();
    if (modalEl && nextModalHtml !== this._lastModalHtml) {
      const prevGuideScroll = modalEl.querySelector('.guide-body')?.scrollTop ?? 0;
      this._lastModalHtml = nextModalHtml;
      modalEl.innerHTML = nextModalHtml;
      const newGuide = modalEl.querySelector('.guide-body');
      if (newGuide && prevGuideScroll > 0) newGuide.scrollTop = prevGuideScroll;
    }

    this.updateLiveCounters();
  }

  renderBodyOnly() {
    this._ensureShell();
    this._patchBody(this._renderActiveTabBody(), false);
    this.updateLiveCounters();
  }

  _renderHeaderInner(doneCount, totalCount) {
    const snap = this.state.snapshot;
    const timer = snap?.timer;
    const pct = Math.min(100, Math.round((doneCount / totalCount) * 100));

    const dotClass = !this.state.connected
      ? 'offline'
      : (timer?.isPaused ? 'paused' : '');

    const wr = this.state.getActiveWr();
    const wrMs = wr?.igtMs || 0;
    const liveIgt = this.state.getLiveIgtMs();
    const paceClass = wrMs > 0 && liveIgt > 0 ? (liveIgt <= wrMs ? 'ahead' : 'behind') : '';
    const delayBadge = this.state.effectiveDelaySec > 0
      ? `<span class="pace-pill" title="Synced to Twitch stream latency">Delay <strong>${this.state.effectiveDelaySec}s</strong></span>`
      : '';

    const collapseBtn = this.mode === 'component'
      ? `<button class="icon-btn ${this.state.showPinnedHud ? 'active-pin' : ''}" data-action="toggle-pinned-hud" title="Show pinned long-grind goals on screen when tab is hidden">HUD: ${this.state.showPinnedHud ? 'ON' : 'OFF'}</button>
         <button class="icon-btn" data-action="toggle-dock" title="Minimize to left tab">Hide ✕</button>`
      : '';

    return `
      <div class="header-top-row">
        <div class="mc-title-left">
          <span class="mc-window-title">Advancements 1.16.1</span>
          <span class="refresh-status">
            <span class="live-dot ${dotClass}"></span>
            <span data-live="refreshed"></span>
          </span>
        </div>
        <div class="header-actions">${collapseBtn}</div>
      </div>
      <div class="mc-hud-strip">
        <div class="header-metrics-row">
          <div class="timer-block">
            <span class="timer-igt ${timer?.isCompleted ? 'completed' : ''}" data-live="igt"></span>
            <span class="timer-sub" data-live="rta"></span>
          </div>
          <div class="pace-pills">
            ${wr ? `<span class="pace-pill ${paceClass}">WR <strong>${esc(wr.igtFormatted)}</strong> (${esc(wr.holder)})</span>` : ''}
            ${this.state.config?.personalBestFormatted ? `<span class="pace-pill">PB <strong>${esc(this.state.config.personalBestFormatted)}</strong></span>` : ''}
            ${delayBadge}
          </div>
        </div>
        <div class="xp-bar-row">
          <div class="xp-bar-track">
            <div class="xp-bar-fill" style="width:${pct}%"></div>
          </div>
          <span class="xp-level-label">${doneCount} / ${totalCount}</span>
        </div>
      </div>`;
  }

  _renderMainTabsInner() {
    const tabs = [
      { id: 'overview', label: 'Overview', icon: renderAdvancementIcon('minecraft:story/root', 'grass_block', '') },
      { id: 'categories', label: 'Advancements', icon: renderAdvancementIcon('minecraft:story/enchant_item', 'enchanting_table', '') },
      { id: 'inventory', label: 'Inventory', icon: renderItemIcon('minecraft:chest', '') },
      { id: 'records', label: 'WR & Splits', icon: renderAdvancementIcon('minecraft:end/elytra', 'elytra', '') }
    ];
    return tabs.map((t) => `
      <button class="mc-folder-tab ${this.state.activeMainTab === t.id ? 'active' : ''}"
              data-action="set-main-tab" data-tab="${t.id}">
        ${t.icon}
        <span>${esc(t.label)}</span>
      </button>`).join('');
  }

  _renderActiveTabBody() {
    switch (this.state.activeMainTab) {
      case 'categories': return this._renderCategoriesTab();
      case 'inventory': return this._renderInventoryTab();
      case 'records': return this._renderRecordsTab();
      case 'overview':
      default:
        return this._renderOverviewTab();
    }
  }

  // ==========================================================================
  // TAB 1: OVERVIEW (Key Splits + AATool Pickups + Category Jump Cards)
  // ==========================================================================
  _renderOverviewTab() {
    const counts = this.state.getCategoryCounts();
    const pickups = this.state.getSignaturePickups();
    const recent = this.state.snapshot?.advancements?.recent || [];

    const groupCards = [
      { id: 'story', name: 'Minecraft', done: counts.story.done, total: counts.story.total },
      { id: 'nether', name: 'Nether', done: counts.nether.done, total: counts.nether.total },
      { id: 'end', name: 'The End', done: counts.end.done, total: counts.end.total },
      { id: 'adventure', name: 'Adventure', done: counts.adventure.done, total: counts.adventure.total },
      { id: 'husbandry', name: 'Husbandry', done: counts.husbandry.done, total: counts.husbandry.total }
    ];

    const checklistCards = [
      { id: 'adventuring_time', name: 'Adventuring Time', done: counts.adventuring_time.done, total: counts.adventuring_time.total },
      { id: 'kill_all_mobs', name: 'Monsters Hunted', done: counts.kill_all_mobs.done, total: counts.kill_all_mobs.total },
      { id: 'balanced_diet', name: 'A Balanced Diet', done: counts.balanced_diet.done, total: counts.balanced_diet.total },
      { id: 'bred_all_animals', name: 'Two by Two', done: counts.bred_all_animals.done, total: counts.bred_all_animals.total },
      { id: 'complete_catalogue', name: 'A Complete Catalogue', done: counts.complete_catalogue.done, total: counts.complete_catalogue.total },
      { id: 'explore_nether', name: 'Hot Tourist Destinations', done: counts.explore_nether.done, total: counts.explore_nether.total },
      { id: 'hdwgh', name: 'How Did We Get Here?', done: counts.hdwgh.done, total: counts.hdwgh.total }
    ];

    const milestones = this.state.snapshot?.milestones;
    const elytraMs = milestones?.firstElytraIgtMs ?? (this.state.isAdvCompleted('minecraft:end/elytra') ? this.state.getAdvCompletedIgt('minecraft:end/elytra') : null);
    const fishkillMs = milestones?.fishkillIgtMs ?? null;
    const fishCount = milestones?.fishKilledCount ?? this.state.snapshot?.stats?.fishKills ?? 0;

    return `
      <section>
        <div class="section-header">
          <span class="section-title">Key AA Splits (First Elytra &amp; Fishkill)</span>
          <span class="section-counter">1.16.1 End Exit Milestones</span>
        </div>
        <div class="milestone-pair">
          <div class="milestone-card ${elytraMs ? 'achieved' : ''}" title="IGT when obtaining the first Elytra (Sky's the Limit)">
            ${renderAdvancementIcon('minecraft:end/elytra', 'elytra', '')}
            <div>
              <div class="milestone-title">First Elytra</div>
              <div class="milestone-time">${elytraMs ? formatTimeMs(elytraMs) : '--:--:--'}</div>
              <div class="milestone-sub">${elytraMs ? 'Sky\'s the Limit achieved' : 'Waiting for End Ship'}</div>
            </div>
          </div>
          <div class="milestone-card ${fishkillMs ? 'achieved' : ''}" title="Fishkill: Exiting The End back to the Overworld and killing the first fish to farm fish for taming all 11 cats">
            ${renderItemIcon('minecraft:salmon_stats', '')}
            <div>
              <div class="milestone-title">Fishkill</div>
              <div class="milestone-time">${fishkillMs ? `${milestones?.fishkillPrecision === 'at-save' ? '~' : ''}${formatTimeMs(fishkillMs)}` : '--:--:--'}</div>
              <div class="milestone-sub">${fishkillMs ? `${fishCount} fish killed${milestones?.fishkillPrecision === 'at-save' ? ' (~at save)' : ' (exact)'}` : (milestones?.exitedEndToOverworld ? 'In Overworld — awaiting 1st fish' : 'Exit End → 1st Overworld fish')}</div>
            </div>
          </div>
        </div>
      </section>

      <section class="mc-subpanel">
        <div class="section-header">
          <span class="section-title">AA Key Pickups &amp; Resources</span>
          <span class="section-counter">Pin to keep on screen when closed</span>
        </div>
        <div class="aa-tile-grid compact">
          ${pickups.map((p) => {
            const pinKey = `pickup:${p.id}`;
            const isPinned = this.state.pinnedIds.has(pinKey);
            return `
              <div class="tile-pin-wrap">
                <button class="aa-tile small frame-stat ${p.done ? 'done' : ''}" data-action="open-guide" data-adv-id="${esc(p.guideAdvId)}" title="Click for guide">
                  <div class="aa-frame">
                    ${renderItemIcon(p.icon)}
                  </div>
                  <div class="aa-label">${esc(p.label)}</div>
                  <div class="aa-sublabel">${esc(p.sublabel)}</div>
                </button>
                ${this.mode === 'component' ? `
                  <button class="pin-toggle-pill ${isPinned ? 'pinned' : ''}"
                          data-action="toggle-pin-item" data-pin-key="${esc(pinKey)}"
                          title="${isPinned ? 'Unpin from collapsed screen HUD' : 'Pin to collapsed screen HUD'}">
                    ${isPinned ? 'Pinned' : '+ Pin'}
                  </button>` : ''}
              </div>`;
          }).join('')}
        </div>
      </section>

      <section>
        <div class="section-header">
          <span class="section-title">Advancement Groups (80 Total)</span>
          <span class="section-counter">Click to view all &amp; remaining</span>
        </div>
        <div class="cat-summary-grid">
          ${groupCards.map((c) => `
            <button class="cat-summary-card ${c.done >= c.total && c.total > 0 ? 'done' : ''}" data-action="jump-category" data-cat="${c.id}">
              <span class="cat-summary-name">${esc(c.name)}</span>
              <span class="cat-summary-count">${c.done}/${c.total}</span>
            </button>`).join('')}
        </div>
      </section>

      <section>
        <div class="section-header">
          <span class="section-title">Multi-Criteria Advancements</span>
          <span class="section-counter">Biomes · Mobs · Food · Animals · Cats · HDWGH</span>
        </div>
        <div class="cat-summary-grid">
          ${checklistCards.map((c) => `
            <button class="cat-summary-card ${c.done >= c.total && c.total > 0 ? 'done' : ''}" data-action="jump-category" data-cat="${c.id}">
              <span class="cat-summary-name">${esc(c.name)}</span>
              <span class="cat-summary-count">${c.done}/${c.total}</span>
            </button>`).join('')}
        </div>
      </section>

      <section>
        <div class="section-header">
          <span class="section-title">Recent Advancements</span>
          <span class="section-counter">${esc(this.state.snapshot?.worldName || 'No active world')}</span>
        </div>
        ${recent.length === 0
          ? `<div class="guide-block">Waiting for run updates from the 1.16.1 Companion App...</div>`
          : `<div class="recent-list">
              ${recent.slice(0, 6).map((r) => {
                const meta = this.state.advById.get(r.id);
                return `
                  <button class="recent-row" data-action="open-guide" data-adv-id="${esc(r.id)}">
                    <div class="recent-left">
                      ${renderAdvancementIcon(r.id, meta?.icon || 'grass_block', '')}
                      <span class="recent-name">${esc(r.name)}</span>
                    </div>
                    <span class="recent-igt">${r.igtMs > 0 ? formatTimeMs(r.igtMs) : 'Done'}</span>
                  </button>`;
              }).join('')}
            </div>`}
      </section>`;
  }

  // ==========================================================================
  // TAB 2: ADVANCEMENTS (Exact AATool 1.16 Groups + Multi-Criteria Subdivisions)
  // ==========================================================================
  _renderCategoriesTab() {
    const counts = this.state.getCategoryCounts();
    const groupPills = [
      { id: 'all', label: 'All 80', c: counts.all },
      { id: 'story', label: 'Minecraft', c: counts.story },
      { id: 'nether', label: 'Nether', c: counts.nether },
      { id: 'end', label: 'The End', c: counts.end },
      { id: 'adventure', label: 'Adventure', c: counts.adventure },
      { id: 'husbandry', label: 'Husbandry', c: counts.husbandry }
    ];
    const criteriaPills = [
      { id: 'adventuring_time', label: 'Adventuring Time', c: counts.adventuring_time },
      { id: 'kill_all_mobs', label: 'Monsters Hunted', c: counts.kill_all_mobs },
      { id: 'balanced_diet', label: 'A Balanced Diet', c: counts.balanced_diet },
      { id: 'bred_all_animals', label: 'Two by Two', c: counts.bred_all_animals },
      { id: 'complete_catalogue', label: 'A Complete Catalogue', c: counts.complete_catalogue },
      { id: 'explore_nether', label: 'Hot Tourist Destinations', c: counts.explore_nether },
      { id: 'hdwgh', label: 'How Did We Get Here?', c: counts.hdwgh }
    ];

    const showFilterBar = this.state.activeCategory !== 'hdwgh';

    const renderPills = (list) => list.map((p) => `
      <button class="cat-pill ${this.state.activeCategory === p.id ? 'active' : ''} ${p.c.done >= p.c.total && p.c.total > 0 ? 'complete' : ''}"
              data-action="set-category" data-cat="${p.id}">
        <span>${esc(p.label)}</span>
        <span class="pill-num">${p.c.done}/${p.c.total}</span>
      </button>`).join('');

    return `
      <div class="cat-group-block">
        <div class="cat-row-label">Advancement Tabs</div>
        <div class="category-pills">${renderPills(groupPills)}</div>
      </div>
      <div class="cat-group-block">
        <div class="cat-row-label">Sub-Criteria &amp; Challenge Checklists</div>
        <div class="category-pills">${renderPills(criteriaPills)}</div>
      </div>

      ${showFilterBar ? `
        <div class="toolbar-row">
          <input class="search-input" type="search" placeholder="Search advancements, biomes, mobs, foods, cats..."
                 value="${esc(this.state.searchQuery)}" data-input="cat-search" />
          <div class="filter-group">
            ${['all', 'remaining', 'done'].map((f) => `
              <button class="filter-btn ${this.state.statusFilter === f ? 'active' : ''}"
                      data-action="set-filter" data-filter="${f}">
                ${f === 'remaining' ? 'Left' : (f === 'done' ? 'Done' : 'All')}
              </button>`).join('')}
          </div>
        </div>` : ''}

      ${this._renderSelectedCategoryContent()}`;
  }

  _renderSelectedCategoryContent() {
    const q = this.state.searchQuery.trim().toLowerCase();
    const filter = this.state.statusFilter;

    switch (this.state.activeCategory) {
      case 'story':
      case 'nether':
      case 'end':
      case 'adventure':
      case 'husbandry': {
        const tabMeta = this.state.catalog.tabs.find((t) => t.id === this.state.activeCategory);
        const list = this.state.catalog.advancements.filter((a) => a.tab === this.state.activeCategory);
        return this._renderAdvancementGrid(list, `${tabMeta?.name || this.state.activeCategory} Advancements`, q, filter);
      }

      case 'adventuring_time':
        return this._renderCriteriaSection('minecraft:adventure/adventuring_time', 'Adventuring Time — Biomes Visited (42)', q, filter);

      case 'explore_nether':
        return this._renderCriteriaSection('minecraft:nether/explore_nether', 'Hot Tourist Destinations — Nether Biomes (5)', q, filter);

      case 'complete_catalogue':
        return this._renderCriteriaSection('minecraft:husbandry/complete_catalogue', 'A Complete Catalogue — Cats (11)', q, filter);

      case 'bred_all_animals':
        return this._renderCriteriaSection('minecraft:husbandry/bred_all_animals', 'Two by Two — Animals Bred (19)', q, filter);

      case 'balanced_diet':
        return this._renderCriteriaSection('minecraft:husbandry/balanced_diet', 'A Balanced Diet — Foods Eaten (39)', q, filter);

      case 'kill_all_mobs':
        return this._renderCriteriaSection('minecraft:adventure/kill_all_mobs', 'Monsters Hunted — Monsters Killed (33)', q, filter);

      case 'hdwgh':
        return this._renderHdwghSection();

      case 'all':
      default:
        // Subdivide All 80 cleanly into AATool's 5 canonical Minecraft 1.16.1 Advancement Groups!
        return this.state.catalog.tabs.map((t) => {
          const list = this.state.catalog.advancements.filter((a) => a.tab === t.id);
          return this._renderAdvancementGrid(list, `${t.name} (${t.count})`, q, filter);
        }).join('');
    }
  }

  _renderAdvancementGrid(advList, title, query, filter) {
    const filtered = advList.filter((adv) => {
      const done = this.state.isAdvCompleted(adv.id);
      if (filter === 'remaining' && done) return false;
      if (filter === 'done' && !done) return false;
      if (query) {
        const hay = `${adv.name} ${adv.shortName} ${adv.description} ${adv.id}`.toLowerCase();
        if (!hay.includes(query)) return false;
      }
      return true;
    });

    // Show remaining (still needed) first, then confirmed/done greyed-out ones so viewers immediately see what's left!
    const sorted = [...filtered].sort((a, b) => Number(this.state.isAdvCompleted(a.id)) - Number(this.state.isAdvCompleted(b.id)));
    const doneInList = advList.filter((a) => this.state.isAdvCompleted(a.id)).length;

    return `
      <section>
        <div class="section-header">
          <span class="section-title">${esc(title)}</span>
          <span class="section-counter"><strong>${doneInList}</strong> / ${advList.length} done · ${advList.length - doneInList} left</span>
        </div>
        ${sorted.length === 0
          ? `<div class="guide-block">No matching advancements in this filter.</div>`
          : `<div class="aa-tile-grid">
              ${sorted.map((adv) => {
                const done = this.state.isAdvCompleted(adv.id);
                const critTotal = adv.criteria?.length || 0;
                const critDone = critTotal > 0
                  ? (done ? critTotal : this.state.getCompletedCriteriaSet(adv.id).size)
                  : 0;
                return `
                  <button class="aa-tile frame-${esc(adv.frame || 'task')} ${done ? 'confirmed' : ''}" data-action="open-guide" data-adv-id="${esc(adv.id)}"
                          title="${esc(adv.name)} (${done ? 'Completed' : 'Still Needed'}) — Click for how-to & 1.16.1 speedrun guide">
                    <div class="aa-frame">
                      ${renderAdvancementIcon(adv.id, adv.icon)}
                      ${done ? '<span class="done-check" title="Completed">✓</span>' : ''}
                      ${critTotal > 0 ? `<span class="crit-badge">${critDone}/${critTotal}</span>` : ''}
                    </div>
                    <div class="aa-label">${esc(adv.name)}</div>
                  </button>`;
              }).join('')}
            </div>`}
      </section>`;
  }

  _renderCriteriaSection(advId, heading, query, filter) {
    const adv = this.state.advById.get(advId);
    if (!adv?.criteria) return '';
    const advDone = this.state.isAdvCompleted(advId);
    const doneSet = this.state.getCompletedCriteriaSet(advId);
    const doneCount = advDone ? adv.criteria.length : doneSet.size;

    const visible = adv.criteria.filter((c) => {
      const isDone = advDone || doneSet.has(c.id.toLowerCase());
      if (filter === 'remaining' && isDone) return false;
      if (filter === 'done' && !isDone) return false;
      if (query) {
        const hay = `${c.name} ${c.shortName || ''} ${c.id}`.toLowerCase();
        if (!hay.includes(query)) return false;
      }
      return true;
    });

    const sortedVisible = [...visible].sort((a, b) => {
      const aDone = advDone || doneSet.has(a.id.toLowerCase());
      const bDone = advDone || doneSet.has(b.id.toLowerCase());
      return Number(aDone) - Number(bDone);
    });

    return `
      <section>
        <div class="section-header">
          <span class="section-title">${esc(heading)}</span>
          <div class="header-actions">
            <span class="section-counter"><strong>${doneCount}</strong> / ${adv.criteria.length} · ${adv.criteria.length - doneCount} left</span>
            <button class="icon-btn" data-action="open-guide" data-adv-id="${esc(advId)}">Guide ?</button>
          </div>
        </div>
        ${sortedVisible.length === 0
          ? `<div class="guide-block">${filter === 'remaining' && doneCount === adv.criteria.length ? 'All complete!' : 'No matching items.'}</div>`
          : `<div class="aa-tile-grid compact">
              ${sortedVisible.map((c) => {
                const isDone = advDone || doneSet.has(c.id.toLowerCase());
                return `
                  <button class="aa-tile small frame-task ${isDone ? 'confirmed' : ''}" data-action="open-guide" data-adv-id="${esc(advId)}"
                          title="${esc(c.name)} (${isDone ? 'Completed' : 'Still Needed'})">
                    <div class="aa-frame">
                      ${renderCriterionIcon(advId, c.id)}
                      ${isDone ? '<span class="done-check" title="Completed">✓</span>' : ''}
                    </div>
                    <div class="aa-label">${esc(c.shortName || c.name)}</div>
                  </button>`;
              }).join('')}
            </div>`}
      </section>`;
  }

  _renderHdwghSection() {
    const hdwgh = this.state.advById.get('minecraft:nether/all_effects');
    const cocktail = this.state.advById.get('minecraft:nether/all_potions');
    const hdwghDone = this.state.isAdvCompleted('minecraft:nether/all_effects');
    const cocktailDone = this.state.isAdvCompleted('minecraft:nether/all_potions');

    const reqItems = [
      'minecraft:beacon', 'minecraft:conduit', 'minecraft:heart_of_the_sea', 'minecraft:nautilus_shell',
      'minecraft:golden_apple', 'minecraft:pufferfish', 'minecraft:wither_rose', 'minecraft:spectral_arrow',
      'minecraft:suspicious_stew', 'minecraft:phantom_membrane', 'minecraft:rabbit_foot', 'minecraft:turtle_helmet',
      'minecraft:scute', 'minecraft:rotten_flesh'
    ];

    return `
      <section class="guide-block strat">
        <div class="section-header">
          <span class="guide-block-title">HDWGH & Furious Cocktail Readiness</span>
          <span class="section-counter">
            Cocktail: <strong>${cocktailDone ? 'DONE' : 'Left'}</strong> · HDWGH: <strong>${hdwghDone ? 'DONE' : 'Left'}</strong>
          </span>
        </div>
        <div class="req-items-row">
          ${reqItems.map((itemId) => {
            const qty = this.state.getItemCount(itemId);
            return `
              <span class="req-item-chip ${qty > 0 ? 'owned' : ''}">
                ${renderItemIcon(itemId, '')}
                <span>${esc(formatItemName(itemId))} (${qty})</span>
              </span>`;
          }).join('')}
        </div>
      </section>

      <section class="guide-block">
        <div class="section-header">
          <span class="guide-block-title">${esc(hdwgh.guideChecklistTitle)}</span>
          <button class="icon-btn" data-action="open-guide" data-adv-id="${esc(hdwgh.id)}">Details</button>
        </div>
        <div class="effect-checklist">
          ${hdwgh.guideChecklist.map((e) => `
            <div class="effect-row">
              <div class="effect-name">${esc(e.name)}</div>
              <div class="effect-src">${esc(e.source)}</div>
            </div>`).join('')}
        </div>
      </section>

      <section class="guide-block">
        <div class="section-header">
          <span class="guide-block-title">${esc(cocktail.guideChecklistTitle)}</span>
          <button class="icon-btn" data-action="open-guide" data-adv-id="${esc(cocktail.id)}">Details</button>
        </div>
        <div class="effect-checklist">
          ${cocktail.guideChecklist.map((e) => `
            <div class="effect-row">
              <div class="effect-name">${esc(e.name)}</div>
              <div class="effect-src">${esc(e.source)}</div>
            </div>`).join('')}
        </div>
      </section>`;
  }

  // ==========================================================================
  // TAB 3: INVENTORY, ENDER CHEST & SHULKER BOXES
  // ==========================================================================
  _renderInventoryTab() {
    const inv = this.state.snapshot?.inventory;
    const q = this.state.inventorySearch.trim().toLowerCase();

    if (!inv) {
      return `<div class="guide-block">No inventory snapshot received yet. Inventory updates automatically whenever Minecraft saves (auto-save or pause).</div>`;
    }

    const mainMap = new Map((inv.main || []).map((i) => [i.slot, i]));
    const shulkers = inv.shulkerBoxes || [];

    // Find shulker index lookup by location + slot
    const shulkerIdxMap = new Map(shulkers.map((s, idx) => [`${s.location}:${s.slot}`, idx]));

    const renderSlot = (item, location, slotNum, emptyOutlineKind = null) => {
      if (!item) {
        return `<div class="mc-slot" title="Empty slot">${emptyOutlineKind ? renderEmptySlotOutline(emptyOutlineKind) : ''}</div>`;
      }
      const displayName = item.customName || formatItemName(item.id);
      const isMatch = q && (
        displayName.toLowerCase().includes(q) ||
        item.id.toLowerCase().includes(q) ||
        (item.potion || '').toLowerCase().includes(q) ||
        (item.shulkerItems || []).some((sub) =>
          (sub.customName || formatItemName(sub.id)).toLowerCase().includes(q) ||
          sub.id.toLowerCase().includes(q) ||
          (sub.potion || '').toLowerCase().includes(q))
      );
      const sIdx = shulkerIdxMap.get(`${location}:${slotNum}`);
      const itemJson = esc(JSON.stringify({
        id: item.id,
        count: item.count,
        customName: item.customName,
        enchantments: item.enchantments,
        potion: item.potion,
        damage: item.damage,
        isShulker: item.isShulker
      }));

      const isEnchantedSlot = Boolean(item.enchantments?.length || item.id === 'minecraft:enchanted_golden_apple' || item.id === 'minecraft:enchanted_book');
      return `
        <button class="mc-slot has-item ${item.isShulker ? 'is-shulker' : ''} ${isEnchantedSlot ? 'is-enchanted' : ''} ${isMatch ? 'match-highlight' : ''}"
                data-action="inspect-item"
                data-item-json="${itemJson}"
                ${sIdx !== undefined ? `data-shulker-idx="${sIdx}"` : ''}
                aria-label="${esc(displayName)}${item.count > 1 ? ` ×${item.count}` : ''}">
          ${renderItemIcon(item.id, '', item.potion)}
          ${item.count > 1 ? `<span class="mc-slot-count">${item.count}</span>` : ''}
        </button>`;
    };

    // Slots 9..35 (main 3 rows), then 0..8 (hotbar)
    const mainRows = [];
    for (let s = 9; s <= 35; s++) mainRows.push(renderSlot(mainMap.get(s), 'inventory', s));
    const hotbarRow = [];
    for (let s = 0; s <= 8; s++) hotbarRow.push(renderSlot(mainMap.get(s), 'inventory', s));

    const armorDefs = [
      { slot: 103, outline: 'helmet' },
      { slot: 102, outline: 'chestplate' },
      { slot: 101, outline: 'leggings' },
      { slot: 100, outline: 'boots' }
    ];
    const armorSlotsHtml = armorDefs.map((def) => {
      const equipped = (inv.armor || []).find((a) => a.slot === def.slot);
      return renderSlot(equipped, 'armor', def.slot, def.outline);
    }).join('');
    const mainHandItem = mainMap.get(0);

    return `
      <div class="toolbar-row">
        <input class="search-input" type="search" placeholder="Search items in inventory & shulkers..."
               value="${esc(this.state.inventorySearch)}" data-input="inv-search" />
      </div>

      <!-- Authentic Vanilla Minecraft Survival Inventory Screen (E) -->
      <section class="mc-vanilla-inv">
        <div class="mc-inv-top">
          <div class="mc-inv-armor-col">
            ${armorSlotsHtml}
          </div>

          <div class="mc-inv-player-box" title="${esc(this.state.snapshot.playerName || 'Runner')} · HP ${Math.round(this.state.snapshot.player?.health || 20)}/20 · XP Lv ${this.state.snapshot.player?.xpLevel || 0}">
            ${renderPlayerDollSvg(inv.armor || [], mainHandItem, inv.offhand)}
            <div class="mc-player-stats-badge">
              <span class="stat-hp">♥${Math.round(this.state.snapshot.player?.health || 20)}</span>
              <span class="stat-xp">Lv${this.state.snapshot.player?.xpLevel || 0}</span>
            </div>
          </div>

          <div class="mc-inv-offhand-col">
            ${renderSlot(inv.offhand, 'offhand', -106, 'shield')}
          </div>

          <div class="mc-inv-crafting-area">
            <div class="mc-crafting-label">Crafting</div>
            <div class="mc-crafting-row">
              <div class="mc-crafting-2x2">
                <div class="mc-slot"></div>
                <div class="mc-slot"></div>
                <div class="mc-slot"></div>
                <div class="mc-slot"></div>
              </div>
              <div class="mc-craft-arrow" aria-hidden="true">➔</div>
              <div class="mc-crafting-out">
                <div class="mc-slot"></div>
              </div>
            </div>
            <div class="mc-recipe-book-row">
              <div class="mc-recipe-book-btn" title="Vanilla Minecraft 1.16.1 Inventory (updates on autosave or Esc)"></div>
            </div>
          </div>
        </div>

        <div class="mc-inv-grid-flush">${mainRows.join('')}</div>
        <div class="mc-inv-hotbar-gap"></div>
        <div class="mc-inv-grid-flush">${hotbarRow.join('')}</div>
      </section>

      <section class="inv-section-card">
        <div class="section-header">
          <span class="section-title">Shulker Boxes (${shulkers.length})</span>
          <span class="section-counter">Hover any item for enchantments · click shulker to open</span>
        </div>
        ${shulkers.length === 0
          ? `<div class="timer-sub">No shulker boxes currently in inventory.</div>`
          : `<div class="shulker-list">
              ${shulkers.map((shulker, idx) => {
                const isOpen = this.state.expandedShulkers.has(idx) || Boolean(q && shulker.items.some((sub) =>
                  (sub.customName || formatItemName(sub.id)).toLowerCase().includes(q) ||
                  sub.id.toLowerCase().includes(q) ||
                  (sub.potion || '').toLowerCase().includes(q)));
                const itemBySlot = new Map((shulker.items || []).map((i) => [i.slot, i]));
                const gridSlots = [];
                for (let s = 0; s <= 26; s++) gridSlots.push(renderSlot(itemBySlot.get(s), `shulker-${idx}`, s));

                return `
                  <div class="shulker-card" data-shulker-card="${idx}">
                    <button class="shulker-header" data-action="toggle-shulker" data-shulker-idx="${idx}">
                      <div class="shulker-title-wrap">
                        ${renderItemIcon(shulker.id, '')}
                        <div>
                          <div class="shulker-name">${esc(shulker.customName || formatItemName(shulker.id))}</div>
                          <div class="shulker-meta">${shulker.filledSlots}/27 slots (${shulker.totalItems} items)</div>
                        </div>
                      </div>
                      <span class="shulker-meta">${isOpen ? '▲ Hide' : '▼ Open'}</span>
                    </button>
                    ${isOpen ? `<div class="shulker-contents"><div class="mc-inv-grid-flush">${gridSlots.join('')}</div></div>` : ''}
                  </div>`;
              }).join('')}
            </div>`}
      </section>`;
  }

  // ==========================================================================
  // TAB 4: WORLD RECORDS & RUN SPLITS
  // ==========================================================================
  _renderRecordsTab() {
    const wr = this.state.worldRecords;
    const rsg = wr?.rsg;
    const ssg = wr?.ssg;
    const timelines = this.state.snapshot?.timelines || [];
    const liveIgt = this.state.getLiveIgtMs();
    const done = this.state.snapshot?.advancements?.completedCount || 0;
    const projectedMs = done >= 8 && liveIgt > 0 ? Math.round((liveIgt / done) * 80) : 0;

    const milestones = this.state.snapshot?.milestones;
    const elytraMs = milestones?.firstElytraIgtMs ?? (this.state.isAdvCompleted('minecraft:end/elytra') ? this.state.getAdvCompletedIgt('minecraft:end/elytra') : null);
    const fishkillMs = milestones?.fishkillIgtMs ?? null;
    const fishCount = milestones?.fishKilledCount ?? this.state.snapshot?.stats?.fishKills ?? 0;

    return `
      <div class="milestone-pair">
        <div class="milestone-card ${elytraMs ? 'achieved' : ''}">
          ${renderAdvancementIcon('minecraft:end/elytra', 'elytra', '')}
          <div>
            <div class="milestone-title">First Elytra Split</div>
            <div class="milestone-time">${elytraMs ? formatTimeMs(elytraMs) : '--:--:--'}</div>
            <div class="milestone-sub">${milestones?.firstElytraRtaMs ? `RTA ${formatTimeMs(milestones.firstElytraRtaMs)}` : 'Sky\'s the Limit'}</div>
          </div>
        </div>
        <div class="milestone-card ${fishkillMs ? 'achieved' : ''}">
          ${renderItemIcon('minecraft:salmon_stats', '')}
          <div>
            <div class="milestone-title">Fishkill Split</div>
            <div class="milestone-time">${fishkillMs ? `${milestones?.fishkillPrecision === 'at-save' ? '~' : ''}${formatTimeMs(fishkillMs)}` : '--:--:--'}</div>
            <div class="milestone-sub">${fishkillMs ? `RTA ${formatTimeMs(milestones?.fishkillRtaMs || fishkillMs)} · ${fishCount} fish${milestones?.fishkillPrecision === 'at-save' ? ' (~at save)' : ' (exact)'}` : 'Exit End → 1st Overworld fish kill'}</div>
          </div>
        </div>
      </div>

      <div class="wr-cards">
        ${rsg ? `
          <div class="wr-card">
            <div class="wr-label">1.16.1 AA RSG World Record</div>
            <div class="wr-time">${esc(rsg.igtFormatted)}</div>
            <div class="wr-holder">${esc(rsg.holder)} · ${esc(rsg.date)}</div>
          </div>` : ''}
        ${ssg ? `
          <div class="wr-card secondary">
            <div class="wr-label">1.16.1 AA SSG World Record</div>
            <div class="wr-time">${esc(ssg.igtFormatted)}</div>
            <div class="wr-holder">${esc(ssg.holder)} · ${esc(ssg.date)}</div>
          </div>` : ''}
      </div>

      ${projectedMs > 0 ? `
        <div class="guide-block strat">
          <div class="guide-block-title">Linear Pace Estimate (${done}/80)</div>
          <div>Current IGT: <strong data-live="records-igt"></strong> · Simple linear projection: <strong data-live="records-proj"></strong>
          ${rsg ? ` (${projectedMs <= rsg.igtMs ? 'Ahead of' : 'Behind'} 1.16.1 RSG WR ${esc(rsg.igtFormatted)})` : ''}</div>
        </div>` : ''}

      <section class="mc-table-card">
        <div class="section-header">
          <span class="section-title">Current Run Splits</span>
          <span class="section-counter">${timelines.length} milestones</span>
        </div>
        ${timelines.length === 0
          ? `<div class="timer-sub">Splits appear automatically when SpeedRunIGT records milestones (Enter Nether, Bastion, Fortress, End, First Elytra, Fishkill...).</div>`
          : `<table class="lb-table">
              <thead><tr><th>Split</th><th>IGT</th><th>RTA</th></tr></thead>
              <tbody>
                ${timelines.map((t) => `
                  <tr>
                    <td>${esc(t.label || t.name)}</td>
                    <td>${formatTimeMs(t.igtMs)}</td>
                    <td>${formatTimeMs(t.rtaMs)}</td>
                  </tr>`).join('')}
              </tbody>
            </table>`}
      </section>

      ${rsg?.topRuns?.length ? `
        <section class="mc-table-card">
          <div class="section-header">
            <span class="section-title">1.16.1 AA RSG Top 10 Leaderboard</span>
            <span class="section-counter">${esc(wr.source || 'speedrun.com')}</span>
          </div>
          <table class="lb-table">
            <thead><tr><th>#</th><th>Runner</th><th>IGT</th><th>Date</th></tr></thead>
            <tbody>
              ${rsg.topRuns.map((r) => `
                <tr>
                  <td>#${r.rank}</td>
                  <td>${esc(r.runner)}</td>
                  <td>${esc(r.igtFormatted)}</td>
                  <td>${esc(r.date)}</td>
                </tr>`).join('')}
            </tbody>
          </table>
        </section>` : ''}`;
  }

  // ==========================================================================
  // ADVANCEMENT EXPLANATION & SPEEDRUN GUIDE MODAL
  // ==========================================================================
  _renderGuideModal() {
    if (!this.state.openGuideAdvId) return `<div class="modal-backdrop hidden"></div>`;
    const adv = this.state.advById.get(this.state.openGuideAdvId);
    if (!adv) return `<div class="modal-backdrop hidden"></div>`;

    const done = this.state.isAdvCompleted(adv.id);
    const doneIgt = this.state.getAdvCompletedIgt(adv.id);
    const doneCritSet = this.state.getCompletedCriteriaSet(adv.id);

    return `
      <div class="modal-backdrop" data-action="close-guide-backdrop">
        <div class="guide-modal ${done ? 'done' : ''}" role="dialog" aria-modal="true">
          <div class="guide-header">
            <div class="guide-title-wrap">
              <div class="aa-tile small frame-${esc(adv.frame || 'task')} ${done ? 'done' : ''}">
                <div class="aa-frame">
                  ${renderAdvancementIcon(adv.id, adv.icon)}
                </div>
              </div>
              <div>
                <div class="guide-title">${esc(adv.name)}</div>
                <div class="guide-subtitle">
                  ${esc(adv.tab.toUpperCase())} · ${esc(adv.frame.toUpperCase())} ·
                  ${done ? `COMPLETED${doneIgt > 0 ? ` at ${formatTimeMs(doneIgt)}` : ''}` : 'REMAINING'}
                </div>
              </div>
            </div>
            <div class="header-actions">
              ${this.mode === 'component' ? `
                <button class="icon-btn ${this.state.pinnedIds.has(`adv:${adv.id}`) ? 'active-pin' : ''}"
                        data-action="toggle-pin-item"
                        data-pin-key="adv:${esc(adv.id)}"
                        title="Keep this advancement pinned on screen even when the tab is hidden">
                  ${this.state.pinnedIds.has(`adv:${adv.id}`) ? 'Pinned ✓' : '+ Pin to Screen'}
                </button>` : ''}
              <button class="icon-btn" data-action="close-guide">Close ✕</button>
            </div>
          </div>

          <div class="guide-body">
            <div class="guide-block">
              <div class="guide-block-title">In-Game Requirement</div>
              <div><em>"${esc(adv.description)}"</em></div>
              <div style="margin-top:5px">${esc(adv.howTo)}</div>
            </div>
          </div>
        </div>
      </div>`;
  }
}
