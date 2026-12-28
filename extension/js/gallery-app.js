import { setSpriteManifest, renderAdvancementIcon, renderItemIcon, renderCriterionIcon } from './icons.js';
import { formatItemName } from './state-manager.js';

const gridEl = document.getElementById('gal-grid');
const searchEl = document.getElementById('gal-search');
const groupEl = document.getElementById('gal-group');
const countEl = document.getElementById('gal-count');
const copyBtn = document.getElementById('btn-copy-flagged');
const clearBtn = document.getElementById('btn-clear-flagged');
const toastEl = document.getElementById('gal-toast');

let entries = [];
const flagged = new Set();

function showToast(msg) {
  toastEl.textContent = msg;
  toastEl.classList.add('show');
  setTimeout(() => toastEl.classList.remove('show'), 2200);
}

function classifyItem(id) {
  const n = id.replace(/^minecraft:/, '');
  if (/(sword|pickaxe|axe|shovel|hoe|helmet|chestplate|leggings|boots|bow|crossbow|trident|shield|elytra|horse_armor)$/.test(n)) return 'tools_armor';
  if (/(trapdoor|slab|carpet|pressure_plate|button|stairs|fence|wall)$/.test(n)) return 'trapdoors_slabs';
  if (/(shulker_box|chest|barrel)$/.test(n)) return 'shulkers';
  if (/(block|ore|planks|log|wood|stem|hyphae|leaves|stone|brick|obsidian|debris|tnt|cactus|nest|beehive|table|furnace|smoker|anvil|beacon|anchor|lodestone|pumpkin|melon|hay|sand|dirt|grass|gravel|clay|ice|snow|wool|concrete|terracotta|glass|prismarine|purpur|netherrack|basalt|soul_|glowstone|shroomlight|magma|sponge|bookshelf|target|lectern|stonecutter|skull|head|conduit)/.test(n)) return 'blocks_3d';
  return 'items';
}

function render() {
  const q = searchEl.value.trim().toLowerCase();
  const grp = groupEl.value;
  const filtered = entries.filter((e) => {
    if (grp === 'flagged' && !flagged.has(e.key)) return false;
    else if (grp !== 'all' && grp !== 'flagged' && e.group !== grp) return false;
    if (q && !e.name.toLowerCase().includes(q) && !e.id.toLowerCase().includes(q)) return false;
    return true;
  });

  countEl.textContent = `Showing ${filtered.length} / ${entries.length} · Click any card to flag for fix`;
  copyBtn.textContent = `Copy Flagged (${flagged.size})`;

  gridEl.innerHTML = filtered.map((e) => {
    const isFlag = flagged.has(e.key);
    return `
      <div class="gal-card ${isFlag ? 'flagged' : ''}" data-key="${e.key.replace(/"/g, '&quot;')}">
        <div class="gal-slot">${e.iconHtml}</div>
        <div class="gal-name">${e.name}</div>
        <div class="gal-id">${e.id}</div>
        <span class="gal-tag">${isFlag ? 'FLAGGED' : e.group}</span>
      </div>`;
  }).join('');
}

gridEl.addEventListener('click', (ev) => {
  const card = ev.target.closest('.gal-card');
  if (!card) return;
  const key = card.dataset.key;
  if (flagged.has(key)) flagged.delete(key);
  else flagged.add(key);
  render();
});

searchEl.addEventListener('input', render);
groupEl.addEventListener('change', render);

copyBtn.addEventListener('click', async () => {
  if (flagged.size === 0) {
    showToast('Click items first to flag them!');
    return;
  }
  const text = Array.from(flagged).join('\n');
  try {
    await navigator.clipboard.writeText(text);
    showToast(`Copied ${flagged.size} flagged item(s) to clipboard!`);
  } catch {
    prompt('Copy flagged items:', text);
  }
});

clearBtn.addEventListener('click', () => {
  flagged.clear();
  render();
});

async function init() {
  const [catResp, manResp] = await Promise.all([
    fetch('./js/data/aa-1.16.1-data.json'),
    fetch('./js/data/sprite-manifest.json')
  ]);
  const catalog = await catResp.json();
  const manifest = await manResp.json();
  setSpriteManifest(manifest);

  // 1. All 80 Advancements
  for (const adv of catalog.advancements) {
    entries.push({
      key: `adv:${adv.name} (${adv.icon})`,
      id: `${adv.id} [${adv.icon}]`,
      name: adv.name,
      group: 'advancements',
      iconHtml: renderAdvancementIcon(adv.id, adv.icon, '')
    });
  }

  // 1b. All 47 Biomes (42 Overworld + 5 Nether)
  for (const bAdvId of ['minecraft:adventure/adventuring_time', 'minecraft:nether/explore_nether']) {
    const bAdv = catalog.advancements.find((a) => a.id === bAdvId);
    for (const b of (bAdv?.criteria || [])) {
      entries.push({
        key: `biome:${b.name}`,
        id: b.id,
        name: b.name,
        group: 'biomes',
        iconHtml: renderCriterionIcon(bAdvId, b.id, '')
      });
    }
  }

  // 2. All 33 Hostile Mobs
  const mobs = catalog.advancements.find((a) => a.id === 'minecraft:adventure/kill_all_mobs');
  for (const m of (mobs?.criteria || [])) {
    entries.push({
      key: `mob:${m.name}`,
      id: m.id,
      name: m.name,
      group: 'mobs',
      iconHtml: renderCriterionIcon('minecraft:adventure/kill_all_mobs', m.id, '')
    });
  }

  // 3. All 19 Breedable Animals
  const animals = catalog.advancements.find((a) => a.id === 'minecraft:husbandry/bred_all_animals');
  for (const a of (animals?.criteria || [])) {
    entries.push({
      key: `animal:${a.name}`,
      id: a.id,
      name: a.name,
      group: 'animals',
      iconHtml: renderCriterionIcon('minecraft:husbandry/bred_all_animals', a.id, '')
    });
  }

  // 4. All 39 Foods
  const abd = catalog.advancements.find((a) => a.id === 'minecraft:husbandry/balanced_diet');
  const foodSet = new Set();
  for (const f of (abd?.criteria || [])) {
    foodSet.add(`minecraft:${f.id}`);
    entries.push({
      key: `food:${f.id}`,
      id: `minecraft:${f.id}`,
      name: f.name,
      group: 'foods',
      iconHtml: renderCriterionIcon('minecraft:husbandry/balanced_diet', f.id, '')
    });
  }

  // 3. All 11 Cats
  const cats = catalog.advancements.find((a) => a.id === 'minecraft:husbandry/complete_catalogue');
  for (const c of (cats?.criteria || [])) {
    entries.push({
      key: `cat:${c.name}`,
      id: c.id,
      name: `${c.name} Cat`,
      group: 'cats',
      iconHtml: renderCriterionIcon('minecraft:husbandry/complete_catalogue', c.id, '')
    });
  }

  // 4. Every item & 3D block in sprite-manifest.json (excluding duplicates of food)
  const itemIds = Object.keys(manifest.items || {}).sort();
  for (const id of itemIds) {
    if (foodSet.has(id) || id.endsWith('_stats')) continue;
    entries.push({
      key: `item:${id}`,
      id,
      name: formatItemName(id),
      group: classifyItem(id),
      iconHtml: renderItemIcon(id, '')
    });
  }

  render();
}

init();
