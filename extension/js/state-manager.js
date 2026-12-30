// ============================================================================
// Client State Manager for Minecraft 1.16.1 All Advancements Twitch Extension
// Manages live timer ticking, AATool pickup counters, category filtering & search
// ============================================================================

export const LATEGAME_ADVANCEMENT_IDS = [
  'minecraft:nether/all_effects',
  'minecraft:nether/all_potions',
  'minecraft:nether/netherite_armor',
  'minecraft:nether/explore_nether',
  'minecraft:nether/obtain_ancient_debris',
  'minecraft:nether/create_full_beacon',
  'minecraft:nether/create_beacon',
  'minecraft:nether/summon_wither',
  'minecraft:nether/get_wither_skull',
  'minecraft:nether/uneasy_alliance',
  'minecraft:nether/fast_travel',
  'minecraft:nether/use_lodestone',
  'minecraft:nether/return_to_sender',
  'minecraft:nether/charge_respawn_anchor',
  'minecraft:nether/ride_strider',
  'minecraft:end/elytra',
  'minecraft:end/levitate',
  'minecraft:end/respawn_dragon',
  'minecraft:end/dragon_egg',
  'minecraft:story/cure_zombie_villager',
  'minecraft:adventure/adventuring_time',
  'minecraft:adventure/kill_all_mobs',
  'minecraft:adventure/hero_of_the_village',
  'minecraft:adventure/totem_of_undying',
  'minecraft:adventure/two_birds_one_arrow',
  'minecraft:adventure/arbalistic',
  'minecraft:adventure/very_very_frightening',
  'minecraft:adventure/sniper_duel',
  'minecraft:adventure/bullseye',
  'minecraft:adventure/summon_iron_golem',
  'minecraft:adventure/honey_block_slide',
  'minecraft:husbandry/balanced_diet',
  'minecraft:husbandry/bred_all_animals',
  'minecraft:husbandry/complete_catalogue',
  'minecraft:husbandry/obtain_netherite_hoe',
  'minecraft:husbandry/silk_touch_nest',
  'minecraft:husbandry/safely_harvest_honey'
];

export class TrackerStateManager {
  constructor(catalog) {
    this.catalog = catalog;
    this.advById = new Map(catalog.advancements.map((a) => [a.id, a]));
    this.snapshot = null;
    this.worldRecords = catalog.worldRecordsFallback || null;
    this.config = {
      category: 'rsg',
      personalBestMs: 0,
      personalBestFormatted: '',
      spoilerDelayEnabled: true,
      obsOverlayActive: false,
      hudPosition: 'top-left'
    };
    this.connected = false;
    this.effectiveDelaySec = 0;
    this.lastUpdatedLocalMs = Date.now();

    // UI State
    this.isExpanded = true;
    this.activeMainTab = 'overview';       // overview | categories | inventory | records
    this.activeCategory = 'all';           // all | story | nether | end | adventure | husbandry | adventuring_time | kill_all_mobs | balanced_diet | bred_all_animals | complete_catalogue | explore_nether | hdwgh
    this.statusFilter = 'all';             // all | remaining | done (show all by default, confirm/dim done ones!)
    this.searchQuery = '';
    this.inventorySearch = '';
    this.expandedShulkers = new Set([0]);  // expand first shulker by default
    this.inspectedItem = null;
    this.openGuideAdvId = null;

    // On-Screen Pinned Mini-HUD (visible even when the main window is closed!)
    const savedHud = this._loadHudPrefs();
    this.hasExplicitHudPref = savedHud.hasExplicitHudPref;
    this.showPinnedHud = savedHud.showPinnedHud;
    this.pinnedHudLayout = savedHud.pinnedHudLayout; // 'vertical' | 'horizontal'
    this.pinnedIds = new Set(savedHud.pinnedIds);
    this.dockPos = savedHud.dockPos; // null (use broadcaster preset) | { xPct, yPct }
  }

  _loadHudPrefs() {
    const defaults = {
      hasExplicitHudPref: false,
      showPinnedHud: true,
      pinnedHudLayout: 'horizontal',
      dockPos: null,
      pinnedIds: [
        'pickup:beacon_blocks',
        'pickup:debris_tnt',
        'pickup:skulls',
        'pickup:shells',
        'pickup:trident',
        'pickup:god_apple',
        'pickup:hives'
      ]
    };
    try {
      const raw = window.localStorage?.getItem('mc_aa_1161_pinned_hud');
      if (!raw) return defaults;
      const parsed = JSON.parse(raw);
      let dockPos = null;
      if (parsed.dockPos && typeof parsed.dockPos.xPct === 'number' && typeof parsed.dockPos.yPct === 'number') {
        dockPos = {
          xPct: Math.max(0, Math.min(100, parsed.dockPos.xPct)),
          yPct: Math.max(0, Math.min(100, parsed.dockPos.yPct))
        };
      }
      return {
        hasExplicitHudPref: typeof parsed.hasExplicitHudPref === 'boolean' ? parsed.hasExplicitHudPref : false,
        showPinnedHud: typeof parsed.showPinnedHud === 'boolean' ? parsed.showPinnedHud : defaults.showPinnedHud,
        pinnedHudLayout: parsed.pinnedHudLayout === 'horizontal' ? 'horizontal' : 'vertical',
        dockPos,
        pinnedIds: Array.isArray(parsed.pinnedIds) ? parsed.pinnedIds : defaults.pinnedIds
      };
    } catch {
      return defaults;
    }
  }

  saveHudPrefs(markExplicit = false) {
    if (markExplicit) this.hasExplicitHudPref = true;
    try {
      window.localStorage?.setItem('mc_aa_1161_pinned_hud', JSON.stringify({
        hasExplicitHudPref: this.hasExplicitHudPref,
        showPinnedHud: this.showPinnedHud,
        pinnedHudLayout: this.pinnedHudLayout,
        dockPos: this.dockPos,
        pinnedIds: Array.from(this.pinnedIds)
      }));
    } catch {
      // Ignore restricted iframe storage
    }
  }

  setDockPos(xPct, yPct) {
    this.dockPos = {
      xPct: Math.max(0, Math.min(100, xPct)),
      yPct: Math.max(0, Math.min(100, yPct))
    };
    this.saveHudPrefs(false);
  }

  resetDockPos() {
    this.dockPos = null;
    this.saveHudPrefs(false);
  }

  getEffectiveDockAnchor() {
    if (this.dockPos) {
      return {
        mode: 'custom',
        xPct: this.dockPos.xPct,
        yPct: this.dockPos.yPct,
        alignRight: this.dockPos.xPct > 55,
        alignBottom: this.dockPos.yPct > 65,
        alignCenterY: false
      };
    }
    const preset = this.config?.hudPosition || 'top-left';
    return {
      mode: 'preset',
      preset,
      alignRight: preset.endsWith('-right'),
      alignBottom: preset.startsWith('bottom-'),
      alignCenterY: preset.startsWith('center-')
    };
  }

  togglePin(pinKey) {
    if (this.pinnedIds.has(pinKey)) this.pinnedIds.delete(pinKey);
    else this.pinnedIds.add(pinKey);
    this.saveHudPrefs();
  }

  /**
   * Returns all pinned items/advancements to display on-screen when the main tab is collapsed.
   */
  getPinnedHudEntries() {
    const entries = [];
    const pickupsByKey = new Map(this.getSignaturePickups().map((p) => [`pickup:${p.id}`, p]));

    for (const key of this.pinnedIds) {
      if (key.startsWith('pickup:')) {
        const p = pickupsByKey.get(key);
        if (p) {
          entries.push({
            pinKey: key,
            kind: 'pickup',
            iconType: 'item',
            icon: p.icon,
            label: p.label,
            sublabel: p.sublabel,
            done: p.done,
            frame: 'stat',
            guideAdvId: p.guideAdvId
          });
        }
      } else if (key.startsWith('adv:')) {
        const advId = key.slice(4);
        const adv = this.advById.get(advId);
        if (adv) {
          const done = this.isAdvCompleted(advId);
          const critTotal = adv.criteria?.length || 0;
          const critDone = critTotal > 0 ? (done ? critTotal : this.getCompletedCriteriaSet(advId).size) : 0;
          entries.push({
            pinKey: key,
            kind: 'adv',
            iconType: 'adv',
            advId,
            icon: adv.icon,
            label: adv.shortName || adv.name,
            sublabel: critTotal > 0 ? `${critDone}/${critTotal}` : (done ? 'Done ✓' : 'Left'),
            done,
            frame: adv.frame || 'task',
            guideAdvId: advId
          });
        }
      }
    }
    return entries;
  }

  applySnapshot(snapshot) {
    this.snapshot = snapshot;
    this.lastUpdatedLocalMs = Date.now();
  }

  applyDelta(delta) {
    if (!this.snapshot) return;
    this.lastUpdatedLocalMs = Date.now();
    if (delta.timer) {
      this.snapshot.timer = { ...this.snapshot.timer, ...delta.timer, syncedAtUnixMs: Date.now() };
    }
    if (delta.newCompleted) {
      for (const [id, igt] of Object.entries(delta.newCompleted)) {
        this.snapshot.advancements.completed[id] = igt;
      }
      this.snapshot.advancements.completedCount = Object.keys(this.snapshot.advancements.completed).length;
    }
    if (delta.newCriteria) {
      for (const [advId, list] of Object.entries(delta.newCriteria)) {
        const current = new Set(this.snapshot.advancements.criteria[advId] || []);
        for (const c of list) current.add(c);
        this.snapshot.advancements.criteria[advId] = Array.from(current).sort();
      }
    }
  }

  getLiveIgtMs() {
    const timer = this.snapshot?.timer;
    if (!timer) return 0;
    if (!timer.isRunning || timer.isPaused || timer.isCompleted) return timer.igtMs || 0;
    const elapsed = Math.max(0, Date.now() - this.lastUpdatedLocalMs);
    return (timer.igtMs || 0) + elapsed;
  }

  getLiveRtaMs() {
    const timer = this.snapshot?.timer;
    if (!timer) return 0;
    if (!timer.isRunning || timer.isPaused || timer.isCompleted) return timer.rtaMs || 0;
    const elapsed = Math.max(0, Date.now() - this.lastUpdatedLocalMs);
    return (timer.rtaMs || 0) + elapsed;
  }

  getSecondsSinceRefresh() {
    if (!this.snapshot) return null;
    return Math.max(0, Math.floor((Date.now() - this.lastUpdatedLocalMs) / 1000));
  }

  isAdvCompleted(advId) {
    return Boolean(this.snapshot?.advancements?.completed && Object.prototype.hasOwnProperty.call(this.snapshot.advancements.completed, advId));
  }

  getAdvCompletedIgt(advId) {
    return this.snapshot?.advancements?.completed?.[advId] ?? 0;
  }

  getCompletedCriteriaSet(advId) {
    const arr = this.snapshot?.advancements?.criteria?.[advId] || [];
    return new Set(arr.map((x) => x.toLowerCase()));
  }

  getItemCount(itemId) {
    return this.snapshot?.inventory?.aggregatedCounts?.[itemId] || 0;
  }

  /**
   * Computes the 7 iconic AATool resource/pickup milestone tiles shown in the reference screenshot:
   * Beacon Blocks (x/164), Debris & TNT, Wither Skulls (x/3), Nautilus Shells (x/8),
   * Trident, God Apple, and Bee Hives / Nests!
   */
  getSignaturePickups() {
    const c = (id) => this.getItemCount(id);

    const beaconBlocks =
      c('minecraft:gold_block') +
      c('minecraft:iron_block') +
      c('minecraft:emerald_block') +
      c('minecraft:diamond_block') +
      c('minecraft:netherite_block') +
      Math.floor(c('minecraft:gold_ingot') / 9) +
      Math.floor(c('minecraft:iron_ingot') / 9) +
      Math.floor(c('minecraft:emerald') / 9);

    const debrisEquivalent =
      c('minecraft:ancient_debris') +
      c('minecraft:netherite_scrap') +
      c('minecraft:netherite_ingot') * 4;
    const tnt = c('minecraft:tnt');
    const skulls = c('minecraft:wither_skeleton_skull');
    const shells = c('minecraft:nautilus_shell');
    const hasConduit = c('minecraft:conduit') > 0;
    const hasTrident = c('minecraft:trident') > 0 || this.isAdvCompleted('minecraft:adventure/throw_trident');
    const eatenGodApple = this.getCompletedCriteriaSet('minecraft:husbandry/balanced_diet').has('enchanted_golden_apple');
    const hasGodApple = c('minecraft:enchanted_golden_apple') > 0 || eatenGodApple;
    const hives = c('minecraft:bee_nest') + c('minecraft:beehive');

    return [
      {
        id: 'beacon_blocks',
        icon: 'gold_block',
        label: 'Beacon Blocks',
        sublabel: `${beaconBlocks} / 164`,
        done: beaconBlocks >= 164 || this.isAdvCompleted('minecraft:nether/create_full_beacon'),
        guideAdvId: 'minecraft:nether/create_full_beacon'
      },
      {
        id: 'debris_tnt',
        icon: 'ancient_debris',
        label: `Debris: ${debrisEquivalent}`,
        sublabel: `TNT: ${tnt}`,
        done: debrisEquivalent >= 20 || (this.isAdvCompleted('minecraft:nether/netherite_armor') && this.isAdvCompleted('minecraft:husbandry/obtain_netherite_hoe')),
        guideAdvId: 'minecraft:nether/netherite_armor'
      },
      {
        id: 'skulls',
        icon: 'wither_skeleton_skull',
        label: 'Skulls',
        sublabel: `${skulls} / 3`,
        done: skulls >= 3 || this.isAdvCompleted('minecraft:nether/summon_wither'),
        guideAdvId: 'minecraft:nether/summon_wither'
      },
      {
        id: 'shells',
        icon: 'nautilus_shell',
        label: 'Shells',
        sublabel: hasConduit ? 'Conduit' : `${shells} / 8`,
        done: shells >= 8 || hasConduit || this.isAdvCompleted('minecraft:nether/all_effects'),
        guideAdvId: 'minecraft:nether/all_effects'
      },
      {
        id: 'trident',
        icon: 'trident',
        label: hasTrident ? 'Obtained' : 'Obtain',
        sublabel: 'Trident',
        done: hasTrident,
        guideAdvId: 'minecraft:adventure/very_very_frightening'
      },
      {
        id: 'god_apple',
        icon: 'enchanted_golden_apple',
        label: eatenGodApple ? 'Eaten' : (hasGodApple ? 'Obtained' : 'Obtain'),
        sublabel: 'God Apple',
        done: hasGodApple,
        guideAdvId: 'minecraft:husbandry/balanced_diet'
      },
      {
        id: 'hives',
        icon: 'bee_nest',
        label: this.isAdvCompleted('minecraft:husbandry/silk_touch_nest') ? 'Beelocation' : `${hives} Hives`,
        sublabel: this.isAdvCompleted('minecraft:husbandry/silk_touch_nest') ? 'Done ✓' : 'Collected',
        done: hives > 0 || this.isAdvCompleted('minecraft:husbandry/silk_touch_nest'),
        guideAdvId: 'minecraft:husbandry/silk_touch_nest'
      }
    ];
  }

  getCategoryCounts() {
    const critCount = (advId) => {
      const adv = this.advById.get(advId);
      const total = adv?.criteria?.length || 0;
      const done = this.isAdvCompleted(advId) ? total : this.getCompletedCriteriaSet(advId).size;
      return { done, total };
    };

    const tabCount = (tabId) => {
      const list = this.catalog.advancements.filter((a) => a.tab === tabId);
      return {
        done: list.filter((a) => this.isAdvCompleted(a.id)).length,
        total: list.length
      };
    };

    const totalDone = this.snapshot?.advancements?.completedCount || 0;

    return {
      all: { done: totalDone, total: this.catalog.totalAdvancements || 80 },
      story: tabCount('story'),
      nether: tabCount('nether'),
      end: tabCount('end'),
      adventure: tabCount('adventure'),
      husbandry: tabCount('husbandry'),
      adventuring_time: critCount('minecraft:adventure/adventuring_time'),
      kill_all_mobs: critCount('minecraft:adventure/kill_all_mobs'),
      balanced_diet: critCount('minecraft:husbandry/balanced_diet'),
      bred_all_animals: critCount('minecraft:husbandry/bred_all_animals'),
      complete_catalogue: critCount('minecraft:husbandry/complete_catalogue'),
      explore_nether: critCount('minecraft:nether/explore_nether'),
      hdwgh: {
        done: this.isAdvCompleted('minecraft:nether/all_effects') ? 26 : 0,
        total: 26,
        cocktailDone: this.isAdvCompleted('minecraft:nether/all_potions')
      }
    };
  }

  getActiveWr() {
    const cat = (this.config?.category || this.snapshot?.category || 'rsg').toLowerCase();
    return cat === 'ssg' ? this.worldRecords?.ssg : this.worldRecords?.rsg;
  }
}

export function formatTimeMs(ms) {
  if (!ms || ms < 0) return '0:00:00';
  const totalSec = Math.floor(ms / 1000);
  const h = Math.floor(totalSec / 3600);
  const m = Math.floor((totalSec % 3600) / 60);
  const s = totalSec % 60;
  return `${h}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
}

export function formatItemName(itemId) {
  return (itemId || '')
    .replace(/^minecraft:/i, '')
    .split('_')
    .map((w) => w ? w[0].toUpperCase() + w.slice(1) : '')
    .join(' ');
}

export function formatRoman(lvl) {
  const map = { 1: 'I', 2: 'II', 3: 'III', 4: 'IV', 5: 'V' };
  return map[lvl] || String(lvl);
}
