// ============================================================================
// 100% Original Pixel-Art SVG Icon Engine + Original Player Avatar Layers
// Copyright-clean for public Twitch Extension Review (zero Mojang/AATool files)
// Covers all 80 advancements, 47 biomes, 33 mobs, 19 animals, 11 cats,
// 39 foods, and all 1,090+ Minecraft 1.16.1 items & 3D isometric blocks!
// ============================================================================

let SPRITE_MANIFEST = {
  advancements: {},
  biomes: {},
  mobs: {},
  animals: {},
  food: {},
  cats: {},
  items: {},
  player: {}
};

export function setSpriteManifest(manifest) {
  if (manifest && typeof manifest === 'object') {
    SPRITE_MANIFEST = {
      advancements: manifest.advancements || {},
      biomes: manifest.biomes || {},
      mobs: manifest.mobs || {},
      animals: manifest.animals || {},
      food: manifest.food || {},
      cats: manifest.cats || {},
      items: manifest.items || {},
      player: manifest.player || {}
    };
  }
}

function imgTag(src, extraClass = 'aa-icon-svg') {
  const isGlint = /enchanted_golden_apple\.png/i.test(src || '');
  const cls = [ 'aa-icon-img', extraClass, isGlint ? 'enchanted-glint-icon' : '' ].filter(Boolean).join(' ');
  return `<img class="${cls}" src="${src}" alt="" decoding="async" draggable="false" />`;
}

function stripNs(id) {
  return (id || '').replace(/^minecraft:/i, '').toLowerCase();
}

function px(x, y, w, h, fill) {
  return `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${fill}"/>`;
}

function svgWrap(inner, extraClass = 'aa-icon-svg') {
  return `<svg class="${extraClass}" viewBox="0 0 16 16" shape-rendering="crispEdges" aria-hidden="true">${inner}</svg>`;
}

// Crisp 16x16 3D Isometric Voxel Cube helper (top highlight, left mid, right shade, optional detail)
function renderIsoCube(top, left, right, detail = '', extraClass = 'aa-icon-svg') {
  const base =
    // Top diamond
    px(6, 1, 4, 1, top) +
    px(4, 2, 8, 1, top) +
    px(2, 3, 12, 1, top) +
    px(2, 4, 12, 1, top) +
    px(4, 5, 8, 1, top) +
    px(6, 6, 4, 1, top) +
    // Left face
    px(2, 5, 2, 7, left) +
    px(4, 6, 2, 7, left) +
    px(6, 7, 2, 7, left) +
    // Right face
    px(8, 7, 2, 7, right) +
    px(10, 6, 2, 7, right) +
    px(12, 5, 2, 7, right) +
    // Bottom point
    px(7, 14, 2, 1, right);
  return svgWrap(base + detail, extraClass);
}

// ============================================================================
// COLOR & MATERIAL PALETTES (100% Original)
// ============================================================================
const DYE_COLORS = {
  white:      ['#f2f5f7', '#d2d7de', '#9fa7b2'],
  orange:     ['#f58a27', '#d96914', '#9e470a'],
  magenta:    ['#d95cc6', '#b83ea6', '#802472'],
  light_blue: ['#63bceb', '#3d99cc', '#256c96'],
  yellow:     ['#f7db3b', '#dbb81a', '#a1820c'],
  lime:       ['#85db39', '#61b51f', '#3f7d12'],
  pink:       ['#f29bb8', '#d46c92', '#9e4365'],
  gray:       ['#626970', '#484e54', '#2e3338'],
  light_gray: ['#b5babf', '#90969c', '#686e75'],
  cyan:       ['#28a1ad', '#197b87', '#0f535c'],
  purple:     ['#9842c7', '#75299e', '#4f186e'],
  blue:       ['#435cd4', '#2e41a8', '#1d2b75'],
  brown:      ['#8f5d38', '#6e4323', '#4a2b14'],
  green:      ['#5c872c', '#45691e', '#2c4711'],
  red:        ['#c93832', '#9e231e', '#6e1411'],
  black:      ['#363842', '#22242b', '#121318']
};

const WOOD_COLORS = {
  oak:      ['#c9a263', '#a88146', '#7a5a2d'],
  spruce:   ['#85603c', '#69482a', '#4a311a'],
  birch:    ['#e0d2a2', '#c4b482', '#99895a'],
  jungle:   ['#ba845d', '#996643', '#70472c'],
  acacia:   ['#c76c3a', '#a35124', '#753716'],
  dark_oak: ['#5c3d22', '#452b16', '#2e1b0d'],
  crimson:  ['#873752', '#69253d', '#471527'],
  warped:   ['#2f8a82', '#206b65', '#134a45']
};

const TOOL_MATS = {
  wooden:    ['#b88c52', '#d4aa6e', '#7d5b2f'],
  stone:     ['#949aa1', '#b5bbc2', '#61666e'],
  iron:      ['#dbe1e6', '#ffffff', '#949da6'],
  golden:    ['#f7cf36', '#fff294', '#b88b12'],
  diamond:   ['#3ee3d8', '#9cfcf5', '#1b9e98'],
  netherite: ['#5c535e', '#7d7280', '#352f38'],
  leather:   ['#9e633b', '#bd7e51', '#6b3e20'],
  chainmail: ['#9ea5ad', '#cfd6de', '#646a73']
};

const CAT_PALETTES = {
  tabby:            ['#b8804a', '#7a4d22', '#e8cda8', '#52c44d'],
  black:            ['#262830', '#f0f3f7', '#383b47', '#52c44d'],
  red:              ['#e88b35', '#f5c07d', '#c46319', '#52c44d'],
  siamese:          ['#e6dbc8', '#59473a', '#423429', '#5cc4ff'],
  british_shorthair:['#8e949c', '#adb3ba', '#6e737a', '#f2cf44'],
  calico:           ['#f2ede4', '#e07a2b', '#2b2826', '#52c44d'],
  persian:          ['#f0d8a8', '#d9b578', '#e6c891', '#5cc4ff'],
  ragdoll:          ['#f5f2eb', '#9c8672', '#705e4d', '#5cc4ff'],
  white:            ['#f5f7fa', '#dfe4eb', '#f0c4cc', '#5cc4ff'],
  jellie:           ['#7a7e85', '#f2f4f7', '#54585e', '#82c48c'],
  all_black:        ['#1c1d24', '#121318', '#2a2c36', '#f29c24']
};

const BIOME_PALETTES = {
  // [sky, top/foliage, ground/accent, feature]
  badlands:                 ['#7eb8d9', '#d46b34', '#9e3e1e', '#e3b052'],
  badlands_plateau:         ['#7eb8d9', '#c95e28', '#8c3518', '#e3c068'],
  bamboo_jungle:            ['#6ebde6', '#5eb82e', '#32781d', '#82db42'],
  bamboo_jungle_hills:      ['#6ebde6', '#4da324', '#2a6617', '#82db42'],
  beach:                    ['#75c2f0', '#ebd999', '#3085d9', '#d6c178'],
  birch_forest:             ['#7cc4f0', '#70b34d', '#e6e4dc', '#4b8230'],
  birch_forest_hills:       ['#7cc4f0', '#5f9e3e', '#d9d7ce', '#3e6e26'],
  cold_ocean:               ['#5c8ab5', '#2a568f', '#1c3b66', '#9bb8d4'],
  dark_forest:              ['#527a99', '#2b4d1d', '#47301b', '#a82522'],
  deep_cold_ocean:          ['#486e94', '#1e4273', '#132b4f', '#6b8eb3'],
  deep_frozen_ocean:        ['#8cb3cf', '#396294', '#c9e8fa', '#7fb9e0'],
  deep_lukewarm_ocean:      ['#6cb5d9', '#1e7da6', '#145878', '#d9c88c'],
  deep_ocean:               ['#5282b8', '#1b4182', '#102957', '#3560ab'],
  desert:                   ['#8ad0f5', '#ebdb9b', '#ccb872', '#4c8f2b'],
  desert_hills:             ['#8ad0f5', '#dfd08e', '#bfa963', '#4c8f2b'],
  forest:                   ['#75c0f0', '#4f9c32', '#6b4d32', '#35731f'],
  frozen_river:             ['#a3c9e0', '#b5def5', '#6aa3d4', '#eef7fc'],
  giant_tree_taiga:         ['#698ea8', '#3c633b', '#754e2c', '#573a21'],
  giant_tree_taiga_hills:   ['#5e829c', '#325431', '#664324', '#4d331c'],
  jungle:                   ['#68bae8', '#3eb524', '#267814', '#593d23'],
  jungle_edge:              ['#70c0eb', '#52bd33', '#36871f', '#6b4a2b'],
  jungle_hills:             ['#60b0de', '#339e1c', '#1e630f', '#593d23'],
  lukewarm_ocean:           ['#75c4eb', '#2a9bc4', '#1c7296', '#ebdb9b'],
  mountains:                ['#7ea6c4', '#7e8691', '#5a616b', '#eef5fa'],
  mushroom_field_shore:     ['#768ca8', '#7d6b7d', '#b82925', '#e6dfd5'],
  mushroom_fields:          ['#72859e', '#6f5f70', '#b82925', '#967b63'],
  plains:                   ['#7ec8f5', '#6bbf41', '#4f942c', '#f2cf38'],
  river:                    ['#75c2f0', '#388ae0', '#5ca638', '#276bb5'],
  savanna:                  ['#8ac7e8', '#b5ab4a', '#8c8332', '#9e532a'],
  savanna_plateau:          ['#8ac7e8', '#a69c3e', '#7d7529', '#8c4722'],
  snowy_beach:              ['#a8cde0', '#f0f7fc', '#dfd59e', '#7ca9d6'],
  snowy_mountains:          ['#9ec2d9', '#f2f8fc', '#828b96', '#d6e8f5'],
  snowy_taiga:              ['#8cb3cc', '#e8f4fa', '#355c47', '#b8d7eb'],
  snowy_taiga_hills:        ['#82a8c2', '#e0eff7', '#2b4d3b', '#a8cae0'],
  snowy_tundra:             ['#a6cde3', '#f2f9fc', '#cde2f0', '#b3d4e8'],
  stone_shore:              ['#7da6c2', '#8a9096', '#61676e', '#326bb5'],
  swamp:                    ['#6e8578', '#526b3b', '#3a4f2b', '#44634f'],
  taiga:                    ['#6a93ad', '#3c6e4b', '#274d33', '#614229'],
  taiga_hills:              ['#6087a1', '#325e40', '#20402a', '#573922'],
  warm_ocean:               ['#7ad6f5', '#2cc4c9', '#eb4b88', '#f2d94e'],
  wooded_badlands_plateau:  ['#7eb8d9', '#c9612c', '#638a33', '#8c3518'],
  wooded_hills:             ['#72bce8', '#448c29', '#61452b', '#2e661a'],
  wooded_mountains:         ['#759eb8', '#6e7680', '#407530', '#dbe7f0'],
  // 5 Nether Biomes
  nether_wastes:            ['#3b0d0d', '#7a2222', '#521414', '#f26d1d'],
  crimson_forest:           ['#420b15', '#a61c34', '#6b1223', '#f5b836'],
  warped_forest:            ['#0e3038', '#1f998a', '#13615b', '#4ce0c9'],
  soul_sand_valley:         ['#1b3440', '#544136', '#382a22', '#47d9ff'],
  basalt_deltas:            ['#383842', '#4a4a54', '#2b2b33', '#f26d1d']
};

// ============================================================================
// ORIGINAL PIXEL-ART TEMPLATES (Tools, Armor, Shulkers, Potions, Foods, Mobs)
// ============================================================================
function renderShulkerSvg(colorKey, extraClass) {
  const [light, mid, dark] = DYE_COLORS[colorKey] || ['#a877ab', '#8b5e8f', '#5c365e'];
  return svgWrap(
    px(2, 2, 12, 12, dark) +
    px(3, 3, 10, 4, light) +
    px(3, 7, 10, 2, dark) +
    px(3, 9, 10, 4, mid) +
    px(4, 4, 8, 2, mid) +
    px(6, 7, 4, 2, light),
    extraClass
  );
}

function renderCatFaceSvg(catKey, extraClass) {
  const [main, secondary, ear, eyes] = CAT_PALETTES[catKey] || CAT_PALETTES.tabby;
  return svgWrap(
    px(2, 2, 3, 3, ear) + px(11, 2, 3, 3, ear) +
    px(3, 3, 1, 2, '#f0a3b3') + px(12, 3, 1, 2, '#f0a3b3') +
    px(2, 5, 12, 9, main) +
    px(4, 9, 8, 5, secondary) +
    px(4, 7, 2, 2, eyes) + px(10, 7, 2, 2, eyes) +
    px(5, 7, 1, 2, '#111') + px(10, 7, 1, 2, '#111') +
    px(7, 10, 2, 1, '#e88b98') +
    px(6, 12, 4, 1, ear),
    extraClass
  );
}

function renderBiomeLandscapeSvg(biomeKey, extraClass) {
  const [sky, top, ground, feat] = BIOME_PALETTES[biomeKey] || ['#75c0f0', '#5ca641', '#6e4e32', '#3d7d26'];
  const isNether = biomeKey === 'nether_wastes' || biomeKey === 'crimson_forest' || biomeKey === 'warped_forest' || biomeKey === 'soul_sand_valley' || biomeKey === 'basalt_deltas';
  const isOcean = biomeKey.includes('ocean') || biomeKey.includes('river');
  const isDesert = biomeKey.includes('desert') || biomeKey.includes('badlands');
  return svgWrap(
    // Border
    px(1, 1, 14, 14, '#111318') +
    // Sky
    px(2, 2, 12, 6, sky) +
    (isNether ? px(2, 2, 12, 2, ground) : px(10, 3, 2, 2, '#fff5b8')) +
    // Horizon hill / waves
    px(2, 7, 5, 2, top) + px(7, 6, 7, 3, top) +
    // Foreground ground / ocean
    px(2, 9, 12, 5, ground) +
    px(2, 8, 12, 2, top) +
    // Biome signature feature (tree / cactus / lava / coral / iceberg)
    (isOcean
      ? px(4, 10, 3, 1, feat) + px(9, 11, 3, 1, feat) + px(6, 12, 4, 1, feat)
      : isDesert
        ? px(4, 5, 2, 4, feat) + px(10, 7, 3, 2, feat)
        : px(4, 4, 4, 3, feat) + px(5, 7, 2, 2, '#5c3d22') + px(10, 6, 3, 2, feat)),
    extraClass
  );
}

function renderHostileMobSvg(mobKey, extraClass) {
  switch (mobKey) {
    case 'creeper':
      return svgWrap(px(2, 2, 12, 12, '#4ba83d') + px(3, 3, 4, 3, '#63c452') + px(9, 10, 3, 3, '#38852c') + px(4, 5, 3, 3, '#111') + px(9, 5, 3, 3, '#111') + px(6, 8, 4, 2, '#111') + px(5, 10, 6, 2, '#111') + px(5, 12, 2, 2, '#111') + px(9, 12, 2, 2, '#111'), extraClass);
    case 'enderman':
      return svgWrap(px(2, 2, 12, 12, '#16161c') + px(3, 3, 10, 10, '#1e1e26') + px(3, 7, 3, 2, '#e879f9') + px(10, 7, 3, 2, '#e879f9') + px(4, 7, 1, 2, '#ffffff') + px(11, 7, 1, 2, '#ffffff'), extraClass);
    case 'skeleton':
      return svgWrap(px(2, 2, 12, 12, '#d6dadf') + px(3, 3, 10, 10, '#c4c9cf') + px(4, 6, 3, 2, '#222') + px(9, 6, 3, 2, '#222') + px(7, 8, 2, 2, '#444') + px(4, 11, 8, 2, '#222'), extraClass);
    case 'wither_skeleton':
      return svgWrap(px(2, 2, 12, 12, '#323438') + px(3, 3, 10, 10, '#242629') + px(4, 6, 3, 2, '#737880') + px(9, 6, 3, 2, '#737880') + px(7, 8, 2, 2, '#111') + px(4, 11, 8, 2, '#111'), extraClass);
    case 'stray':
      return svgWrap(px(2, 2, 12, 12, '#9eb5bd') + px(2, 2, 12, 4, '#5a6e75') + px(4, 6, 3, 2, '#d8f6ff') + px(9, 6, 3, 2, '#d8f6ff') + px(4, 11, 8, 2, '#2b3940'), extraClass);
    case 'zombie':
      return svgWrap(px(2, 2, 12, 12, '#4d7d3c') + px(2, 2, 12, 3, '#385c2b') + px(4, 6, 3, 2, '#1a2915') + px(9, 6, 3, 2, '#1a2915') + px(6, 9, 4, 2, '#3a5e2d') + px(5, 11, 6, 2, '#243b1c'), extraClass);
    case 'husk':
      return svgWrap(px(2, 2, 12, 12, '#8a7a5c') + px(2, 2, 12, 3, '#63563e') + px(4, 6, 3, 2, '#292218') + px(9, 6, 3, 2, '#292218') + px(5, 11, 6, 2, '#473c2b'), extraClass);
    case 'drowned':
      return svgWrap(px(2, 2, 12, 12, '#478073') + px(2, 2, 12, 3, '#2d574e') + px(4, 6, 3, 2, '#69ffe5') + px(9, 6, 3, 2, '#69ffe5') + px(5, 11, 6, 2, '#264740'), extraClass);
    case 'blaze':
      return svgWrap(px(3, 2, 10, 10, '#f2b71d') + px(4, 3, 8, 8, '#ffd942') + px(4, 6, 3, 2, '#261408') + px(9, 6, 3, 2, '#261408') + px(5, 6, 1, 2, '#fff') + px(10, 6, 1, 2, '#fff') + px(2, 11, 2, 4, '#ea580c') + px(12, 11, 2, 4, '#ea580c') + px(7, 12, 2, 3, '#f59e0b'), extraClass);
    case 'ghast':
      return svgWrap(px(2, 2, 12, 11, '#f2f4f7') + px(3, 12, 2, 3, '#d6dce3') + px(7, 12, 2, 3, '#d6dce3') + px(11, 12, 2, 3, '#d6dce3') + px(4, 6, 3, 1, '#5a6069') + px(9, 6, 3, 1, '#5a6069') + px(4, 7, 2, 3, '#a0b8cc') + px(10, 7, 2, 3, '#a0b8cc') + px(6, 9, 4, 2, '#5a6069'), extraClass);
    case 'spider':
    case 'cave_spider': {
      const c = mobKey === 'cave_spider' ? '#1e4247' : '#2e2929';
      return svgWrap(px(2, 3, 12, 10, c) + px(3, 6, 2, 2, '#e62222') + px(6, 7, 1, 1, '#e62222') + px(9, 7, 1, 1, '#e62222') + px(11, 6, 2, 2, '#e62222') + px(4, 10, 2, 2, '#e62222') + px(10, 10, 2, 2, '#e62222'), extraClass);
    }
    case 'slime':
      return svgWrap(px(2, 2, 12, 12, '#73d455') + px(3, 3, 10, 10, '#5bb540') + px(4, 6, 2, 2, '#1f4215') + px(10, 6, 2, 2, '#1f4215') + px(7, 10, 2, 2, '#1f4215'), extraClass);
    case 'magma_cube':
      return svgWrap(px(2, 2, 12, 12, '#2e1612') + px(2, 7, 12, 2, '#f56a14') + px(4, 6, 2, 2, '#ffdd33') + px(10, 6, 2, 2, '#ffdd33') + px(3, 11, 10, 1, '#b82a0e'), extraClass);
    case 'ender_dragon':
      return svgWrap(px(2, 4, 12, 10, '#1d1b24') + px(3, 1, 2, 4, '#595566') + px(11, 1, 2, 4, '#595566') + px(3, 8, 3, 2, '#d946ef') + px(10, 8, 3, 2, '#d946ef') + px(4, 8, 1, 2, '#f5d0fe') + px(11, 8, 1, 2, '#f5d0fe') + px(5, 11, 6, 2, '#343040'), extraClass);
    case 'wither':
      return svgWrap(px(5, 2, 6, 6, '#26262b') + px(1, 5, 4, 5, '#1d1d21') + px(11, 5, 4, 5, '#1d1d21') + px(6, 4, 1, 1, '#e8f5ff') + px(9, 4, 1, 1, '#e8f5ff') + px(2, 7, 1, 1, '#e8f5ff') + px(13, 7, 1, 1, '#e8f5ff') + px(5, 8, 6, 6, '#1a1a1e') + px(6, 10, 4, 1, '#555') + px(6, 12, 4, 1, '#555'), extraClass);
    case 'guardian':
    case 'elder_guardian': {
      const b = mobKey === 'elder_guardian' ? '#c2bfb4' : '#4a8f82';
      const sp = mobKey === 'elder_guardian' ? '#6d6280' : '#d97736';
      return svgWrap(px(3, 3, 10, 10, b) + px(1, 2, 2, 2, sp) + px(13, 2, 2, 2, sp) + px(1, 12, 2, 2, sp) + px(13, 12, 2, 2, sp) + px(5, 6, 6, 4, '#fff') + px(7, 7, 2, 2, '#d92626'), extraClass);
    }
    case 'piglin':
    case 'zombified_piglin': {
      const skin = mobKey === 'zombified_piglin' ? '#5c8c4a' : '#d99e77';
      return svgWrap(px(2, 2, 12, 12, skin) + px(2, 2, 5, 5, '#d99e77') + px(3, 6, 2, 2, '#fff') + px(11, 6, 2, 2, '#fff') + px(5, 8, 6, 4, '#c48364') + px(6, 9, 1, 2, '#3d2419') + px(9, 9, 1, 2, '#3d2419') + px(4, 11, 2, 2, '#f5f5f5') + px(10, 11, 2, 2, '#f5f5f5'), extraClass);
    }
    case 'hoglin':
    case 'zoglin': {
      const base = mobKey === 'zoglin' ? '#6b7d55' : '#b86e54';
      return svgWrap(px(2, 3, 12, 10, base) + px(4, 2, 8, 3, '#e8dcc4') + px(4, 6, 2, 2, '#fff') + px(10, 6, 2, 2, '#fff') + px(2, 8, 2, 5, '#f2e8d5') + px(12, 8, 2, 5, '#f2e8d5') + px(6, 9, 4, 3, '#7d4432'), extraClass);
    }
    case 'shulker':
      return svgWrap(px(2, 2, 12, 4, '#9c66a1') + px(2, 10, 12, 4, '#7d4b82') + px(4, 6, 8, 4, '#e6d8b5') + px(5, 7, 2, 2, '#1f1d24') + px(9, 7, 2, 2, '#1f1d24'), extraClass);
    case 'phantom':
      return svgWrap(px(1, 5, 14, 5, '#475c8c') + px(4, 6, 8, 4, '#36466b') + px(5, 7, 2, 2, '#55ff55') + px(9, 7, 2, 2, '#55ff55'), extraClass);
    case 'witch':
      return svgWrap(px(5, 1, 6, 3, '#2b2038') + px(2, 4, 12, 2, '#3a2b4d') + px(4, 6, 8, 8, '#cfa98c') + px(5, 7, 2, 2, '#55b848') + px(9, 7, 2, 2, '#55b848') + px(7, 9, 2, 3, '#b58d70'), extraClass);
    case 'pillager':
    case 'vindicator':
    case 'evoker': {
      const trim = mobKey === 'evoker' ? '#e6c240' : (mobKey === 'pillager' ? '#7a2c38' : '#355c7d');
      return svgWrap(px(2, 2, 12, 12, '#8b9496') + px(3, 5, 10, 2, '#2e3336') + px(4, 7, 2, 2, '#2d7a47') + px(10, 7, 2, 2, '#2d7a47') + px(7, 8, 2, 4, '#6e7678') + px(2, 12, 12, 2, trim), extraClass);
    }
    case 'vex':
      return svgWrap(px(3, 3, 10, 10, '#8db5c9') + px(1, 5, 2, 5, '#d4eefc') + px(13, 5, 2, 5, '#d4eefc') + px(5, 7, 2, 2, '#e63939') + px(9, 7, 2, 2, '#e63939'), extraClass);
    case 'ravager':
      return svgWrap(px(2, 3, 12, 11, '#5c6169') + px(1, 2, 2, 5, '#d9ceb8') + px(13, 2, 2, 5, '#d9ceb8') + px(4, 6, 2, 2, '#388a55') + px(10, 6, 2, 2, '#388a55') + px(6, 9, 4, 4, '#3e4247'), extraClass);
    case 'silverfish':
      return svgWrap(px(3, 5, 10, 6, '#878e96') + px(5, 4, 6, 2, '#a8b0b8') + px(5, 7, 2, 2, '#1f2329') + px(9, 7, 2, 2, '#1f2329'), extraClass);
    case 'endermite':
      return svgWrap(px(3, 5, 10, 6, '#3b2447') + px(4, 6, 8, 4, '#59346b') + px(6, 7, 4, 2, '#e0243b'), extraClass);
    case 'zombie_villager':
      return svgWrap(px(2, 2, 12, 12, '#4e7d40') + px(4, 6, 2, 2, '#c93232') + px(10, 6, 2, 2, '#c93232') + px(7, 8, 2, 4, '#3c6330'), extraClass);
    default:
      return svgWrap(px(2, 2, 12, 12, '#6c7785') + px(4, 6, 2, 2, '#e63939') + px(10, 6, 2, 2, '#e63939') + px(5, 10, 6, 2, '#222'), extraClass);
  }
}

function renderAnimalSvg(animalKey, extraClass) {
  switch (animalKey) {
    case 'pig':
      return svgWrap(px(2, 2, 12, 12, '#f0a3ab') + px(3, 6, 2, 2, '#fff') + px(3, 6, 1, 2, '#1f191a') + px(11, 6, 2, 2, '#fff') + px(12, 6, 1, 2, '#1f191a') + px(5, 8, 6, 4, '#db828c') + px(6, 9, 1, 2, '#69343b') + px(9, 9, 1, 2, '#69343b'), extraClass);
    case 'cow':
      return svgWrap(px(2, 3, 12, 11, '#5c4232') + px(2, 2, 2, 2, '#b8b0a8') + px(12, 2, 2, 2, '#b8b0a8') + px(3, 4, 4, 3, '#ded9d2') + px(4, 7, 2, 2, '#1f1814') + px(10, 7, 2, 2, '#1f1814') + px(4, 10, 8, 4, '#aba29a') + px(5, 11, 2, 1, '#3b2e26') + px(9, 11, 2, 1, '#3b2e26'), extraClass);
    case 'mooshroom':
      return svgWrap(px(2, 3, 12, 11, '#b52824') + px(2, 2, 2, 2, '#b8b0a8') + px(12, 2, 2, 2, '#b8b0a8') + px(4, 4, 3, 2, '#f2eee8') + px(9, 5, 2, 2, '#f2eee8') + px(4, 7, 2, 2, '#1a1212') + px(10, 7, 2, 2, '#1a1212') + px(4, 10, 8, 4, '#9e3835'), extraClass);
    case 'sheep':
      return svgWrap(px(2, 2, 12, 12, '#f2efe9') + px(4, 5, 8, 8, '#dec2a6') + px(4, 7, 2, 2, '#222') + px(10, 7, 2, 2, '#222') + px(6, 10, 4, 2, '#e89ca5'), extraClass);
    case 'chicken':
      return svgWrap(px(3, 2, 10, 12, '#f7f7f7') + px(4, 6, 2, 2, '#1a1a1a') + px(10, 6, 2, 2, '#1a1a1a') + px(5, 8, 6, 2, '#e6a825') + px(6, 10, 4, 3, '#d62828'), extraClass);
    case 'wolf':
      return svgWrap(px(2, 2, 3, 3, '#b8bec7') + px(11, 2, 3, 3, '#b8bec7') + px(2, 5, 12, 9, '#d8dde3') + px(4, 7, 2, 2, '#1f2329') + px(10, 7, 2, 2, '#1f2329') + px(5, 9, 6, 4, '#eef2f5') + px(7, 9, 2, 2, '#222'), extraClass);
    case 'fox':
      return svgWrap(px(2, 2, 3, 3, '#c75a16') + px(11, 2, 3, 3, '#c75a16') + px(2, 5, 12, 8, '#e87624') + px(2, 10, 12, 3, '#f5f2eb') + px(4, 7, 2, 2, '#1a1a1a') + px(10, 7, 2, 2, '#1a1a1a') + px(7, 10, 2, 2, '#222'), extraClass);
    case 'bee':
      return svgWrap(px(3, 3, 10, 10, '#f5c82e') + px(2, 1, 5, 3, '#cbeeff') + px(9, 1, 5, 3, '#cbeeff') + px(3, 6, 3, 3, '#1f1c18') + px(10, 6, 3, 3, '#1f1c18') + px(3, 10, 10, 2, '#3b2e1a'), extraClass);
    case 'panda':
      return svgWrap(px(2, 2, 3, 3, '#1c1e24') + px(11, 2, 3, 3, '#1c1e24') + px(2, 4, 12, 10, '#f5f7fa') + px(3, 6, 4, 4, '#1c1e24') + px(9, 6, 4, 4, '#1c1e24') + px(5, 7, 1, 1, '#fff') + px(10, 7, 1, 1, '#fff') + px(6, 10, 4, 2, '#262930'), extraClass);
    case 'turtle':
      return svgWrap(px(3, 4, 10, 9, '#489e45') + px(4, 5, 8, 7, '#5cbf58') + px(4, 7, 2, 2, '#1a2e19') + px(10, 7, 2, 2, '#1a2e19') + px(5, 11, 6, 2, '#d4c988'), extraClass);
    case 'strider':
      return svgWrap(px(2, 4, 12, 10, '#b83b45') + px(1, 5, 2, 4, '#e6d8c8') + px(13, 5, 2, 4, '#e6d8c8') + px(4, 7, 2, 2, '#1e1618') + px(10, 7, 2, 2, '#1e1618') + px(4, 11, 8, 2, '#78222a'), extraClass);
    case 'rabbit':
      return svgWrap(px(4, 1, 3, 5, '#b89a78') + px(9, 1, 3, 5, '#b89a78') + px(3, 6, 10, 8, '#c7ab8b') + px(4, 8, 2, 2, '#261e17') + px(10, 8, 2, 2, '#261e17') + px(7, 10, 2, 2, '#e89ca5'), extraClass);
    case 'cat':
      return renderCatFaceSvg('tabby', extraClass);
    case 'ocelot':
      return renderCatFaceSvg('red', extraClass);
    case 'hoglin':
      return renderHostileMobSvg('hoglin', extraClass);
    case 'horse':
    case 'donkey':
    case 'mule':
    case 'llama': {
      const col = animalKey === 'llama' ? '#e3d5ba' : (animalKey === 'donkey' ? '#7d7064' : (animalKey === 'mule' ? '#5e3d28' : '#8f592c'));
      return svgWrap(px(3, 1, 2, 4, col) + px(11, 1, 2, 4, col) + px(3, 4, 10, 10, col) + px(6, 5, 4, 4, '#f2ece4') + px(4, 6, 2, 2, '#1a120d') + px(10, 6, 2, 2, '#1a120d') + px(5, 10, 6, 3, '#4a3322'), extraClass);
    }
    default:
      return svgWrap(px(2, 3, 12, 10, '#c29a6b') + px(4, 6, 2, 2, '#1a1a1a') + px(10, 6, 2, 2, '#1a1a1a'), extraClass);
  }
}

function renderPotionSvg(potionId, extraClass, kind = 'normal') {
  const p = stripNs(potionId || '');
  let liquid = '#3b82f6';
  if (p.includes('strength')) liquid = '#b91c1c';
  else if (p.includes('swift')) liquid = '#38bdf8';
  else if (p.includes('fire')) liquid = '#f97316';
  else if (p.includes('night')) liquid = '#1d4ed8';
  else if (p.includes('invis')) liquid = '#cbd5e1';
  else if (p.includes('leap')) liquid = '#22c55e';
  else if (p.includes('slow_fall')) liquid = '#f8fafc';
  else if (p.includes('water')) liquid = '#0284c7';
  else if (p.includes('weak')) liquid = '#64748b';
  else if (p.includes('poison')) liquid = '#4d7c0f';
  else if (p.includes('regen')) liquid = '#ec4899';
  else if (p.includes('turtle')) liquid = '#9333ea';
  else if (p.includes('slow')) liquid = '#475569';
  else if (p.includes('heal') || p.includes('harm')) liquid = '#e11d48';
  else if (p.includes('honey')) liquid = '#f59e0b';

  const top = kind === 'splash'
    ? px(6, 1, 4, 2, '#cbd5e1') + px(5, 3, 6, 2, '#94a3b8')
    : kind === 'lingering'
      ? px(6, 1, 4, 2, '#cbd5e1') + px(3, 4, 10, 2, '#94a3b8')
      : px(6, 1, 4, 2, '#9c6b3b') + px(5, 3, 6, 2, '#cbd5e1');

  return svgWrap(
    top +
    px(4, 5, 8, 9, '#94a3b8') +
    px(5, 6, 6, 7, liquid) +
    px(6, 7, 2, 2, '#ffffff88'),
    extraClass
  );
}

function renderSwordSvg(blade, hi, extraClass) {
  return svgWrap(
    px(11, 2, 3, 3, blade) + px(9, 4, 3, 3, blade) + px(7, 6, 3, 3, blade) +
    px(11, 2, 2, 2, hi) + px(9, 4, 2, 2, hi) + px(7, 6, 2, 2, hi) +
    px(4, 8, 4, 2, '#5c3d22') + px(6, 10, 2, 2, '#5c3d22') + px(3, 11, 3, 3, '#82542e'),
    extraClass
  );
}

function renderPickaxeSvg(head, hi, extraClass) {
  return svgWrap(
    px(4, 2, 8, 2, head) + px(3, 3, 2, 2, head) + px(11, 3, 2, 2, head) + px(12, 5, 2, 4, head) +
    px(5, 2, 6, 1, hi) +
    px(9, 4, 2, 2, '#82542e') + px(7, 6, 2, 2, '#82542e') + px(5, 8, 2, 2, '#82542e') + px(3, 10, 2, 3, '#694322'),
    extraClass
  );
}

function renderAxeSvg(head, hi, extraClass) {
  return svgWrap(
    px(6, 2, 6, 4, head) + px(9, 5, 4, 4, head) + px(7, 2, 4, 2, hi) +
    px(7, 6, 2, 2, '#82542e') + px(5, 8, 2, 2, '#82542e') + px(3, 10, 2, 3, '#694322'),
    extraClass
  );
}

function renderShovelSvg(head, hi, extraClass) {
  return svgWrap(
    px(9, 2, 4, 4, head) + px(10, 3, 2, 2, hi) +
    px(7, 6, 2, 2, '#82542e') + px(5, 8, 2, 2, '#82542e') + px(3, 10, 2, 3, '#694322'),
    extraClass
  );
}

function renderHoeSvg(head, hi, extraClass) {
  return svgWrap(
    px(4, 2, 8, 2, head) + px(11, 3, 2, 3, head) + px(5, 2, 6, 1, hi) +
    px(9, 4, 2, 2, '#82542e') + px(7, 6, 2, 2, '#82542e') + px(5, 8, 2, 2, '#82542e') + px(3, 10, 2, 3, '#694322'),
    extraClass
  );
}

function renderHelmetSvg(color, hi, dark, extraClass) {
  return svgWrap(
    px(4, 3, 8, 2, hi) + px(3, 4, 10, 4, color) + px(3, 8, 3, 4, color) + px(10, 8, 3, 4, color) +
    px(4, 10, 2, 2, dark) + px(10, 10, 2, 2, dark) + px(5, 5, 6, 2, dark),
    extraClass
  );
}

function renderChestplateSvg(color, hi, dark, extraClass) {
  return svgWrap(
    px(2, 2, 4, 5, color) + px(10, 2, 4, 5, color) + px(3, 2, 2, 2, hi) + px(11, 2, 2, 2, hi) +
    px(4, 4, 8, 10, color) + px(5, 6, 6, 2, hi) + px(5, 10, 6, 3, dark),
    extraClass
  );
}

function renderLeggingsSvg(color, hi, dark, extraClass) {
  return svgWrap(
    px(3, 2, 10, 3, hi) + px(3, 4, 10, 3, color) + px(3, 7, 4, 7, color) + px(9, 7, 4, 7, color) +
    px(4, 11, 3, 3, dark) + px(9, 11, 3, 3, dark),
    extraClass
  );
}

function renderBootsSvg(color, hi, dark, extraClass) {
  return svgWrap(
    px(2, 6, 5, 6, color) + px(9, 6, 5, 6, color) + px(3, 6, 3, 2, hi) + px(10, 6, 3, 2, hi) +
    px(1, 10, 6, 3, dark) + px(9, 10, 6, 3, dark),
    extraClass
  );
}

function renderAppleSvg(main, hi, enchanted, extraClass) {
  const glow = enchanted ? px(2, 2, 12, 12, '#d946ef44') : '';
  return svgWrap(
    glow + px(7, 1, 2, 3, '#6e4726') + px(9, 2, 2, 2, '#4ade80') +
    px(4, 4, 8, 9, main) + px(3, 5, 10, 7, main) + px(5, 5, 2, 3, hi) +
    (enchanted ? px(10, 9, 2, 2, '#f0abfc') : ''),
    extraClass
  );
}

function renderMeatSvg(main, fat, dark, extraClass) {
  return svgWrap(
    px(3, 5, 10, 7, dark) + px(4, 4, 9, 7, main) + px(6, 5, 3, 2, fat) + px(9, 8, 2, 2, fat),
    extraClass
  );
}

function renderFishSvg(body, fin, eye, extraClass) {
  return svgWrap(
    px(2, 6, 3, 4, fin) + px(4, 4, 8, 8, body) + px(11, 5, 3, 6, body) +
    px(6, 3, 4, 2, fin) + px(11, 6, 2, 2, eye) + px(6, 7, 4, 2, fin),
    extraClass
  );
}

function renderBowlFoodSvg(soup, extraClass) {
  return svgWrap(
    px(2, 7, 12, 3, '#9c6b3b') + px(3, 10, 10, 3, '#7d5228') + px(5, 13, 6, 1, '#5e3c1b') +
    px(3, 6, 10, 3, soup) + px(5, 5, 2, 2, '#f5e6cc') + px(9, 6, 2, 1, '#d94e2a'),
    extraClass
  );
}

function renderBucketSvg(fillColor, extraClass) {
  return svgWrap(
    px(5, 2, 6, 2, '#a3adb8') + px(3, 4, 10, 9, '#949fa8') + px(4, 5, 8, 7, '#cfd6de') +
    (fillColor ? px(4, 5, 8, 3, fillColor) : px(4, 5, 8, 2, '#626b73')) +
    px(5, 13, 6, 1, '#6c757d'),
    extraClass
  );
}

function renderIngotSvg(main, hi, dark, extraClass) {
  return svgWrap(
    px(3, 6, 10, 5, dark) + px(4, 5, 9, 5, main) + px(5, 4, 7, 3, hi),
    extraClass
  );
}

// ============================================================================
// EMPTY ARMOR SLOT OUTLINES & ORIGINAL STEVE-INSPIRED PLAYER AVATAR
// ============================================================================
export function renderEmptySlotOutline(kind) {
  const c = '#5a5a5a';
  switch (kind) {
    case 'helmet':
      return svgWrap(px(4, 3, 8, 1, c) + px(3, 4, 1, 8, c) + px(12, 4, 1, 8, c) + px(4, 11, 2, 1, c) + px(10, 11, 2, 1, c) + px(6, 8, 4, 1, c) + px(5, 9, 1, 2, c) + px(10, 9, 1, 2, c), 'empty-slot-outline');
    case 'chestplate':
      return svgWrap(px(2, 3, 4, 1, c) + px(10, 3, 4, 1, c) + px(2, 4, 1, 4, c) + px(13, 4, 1, 4, c) + px(3, 7, 2, 1, c) + px(11, 7, 2, 1, c) + px(4, 8, 1, 5, c) + px(11, 8, 1, 5, c) + px(5, 12, 6, 1, c) + px(6, 4, 4, 1, c), 'empty-slot-outline');
    case 'leggings':
      return svgWrap(px(3, 3, 10, 1, c) + px(3, 4, 1, 9, c) + px(12, 4, 1, 9, c) + px(4, 12, 3, 1, c) + px(9, 12, 3, 1, c) + px(6, 8, 1, 4, c) + px(9, 8, 1, 4, c) + px(7, 7, 2, 1, c), 'empty-slot-outline');
    case 'boots':
      return svgWrap(px(3, 5, 4, 1, c) + px(9, 5, 4, 1, c) + px(3, 6, 1, 4, c) + px(6, 6, 1, 6, c) + px(9, 6, 1, 6, c) + px(12, 6, 1, 4, c) + px(2, 10, 1, 2, c) + px(13, 10, 1, 2, c) + px(2, 12, 5, 1, c) + px(9, 12, 5, 1, c), 'empty-slot-outline');
    case 'shield':
      return svgWrap(px(4, 2, 8, 1, c) + px(3, 3, 1, 7, c) + px(12, 3, 1, 7, c) + px(4, 10, 1, 2, c) + px(11, 10, 1, 2, c) + px(5, 12, 2, 1, c) + px(9, 12, 2, 1, c) + px(7, 13, 2, 1, c), 'empty-slot-outline');
    default:
      return '';
  }
}

export function renderRecipeBookIcon() {
  return svgWrap(
    px(2, 3, 12, 10, '#1f4d1a') +
    px(3, 2, 10, 9, '#49a838') +
    px(4, 3, 8, 7, '#6bd154') +
    px(4, 10, 9, 2, '#e8e2cc') +
    px(5, 4, 2, 2, '#2d7522') +
    px(8, 6, 3, 2, '#2d7522') +
    px(3, 9, 1, 3, '#1a3d16'),
    'recipe-book-icon'
  );
}

export function renderPlayerDollSvg(armorList, mainHandItem, offhandItem = null) {
  const helm = armorList.find((a) => a.slot === 103);
  const chest = armorList.find((a) => a.slot === 102);
  const legs = armorList.find((a) => a.slot === 101);
  const boots = armorList.find((a) => a.slot === 100);

  const armorMatSlug = (id) => {
    const n = stripNs(id || '');
    if (n.startsWith('netherite_')) return 'netherite';
    if (n.startsWith('diamond_')) return 'diamond';
    if (n.startsWith('golden_')) return 'gold';
    if (n.startsWith('iron_')) return 'iron';
    if (n.startsWith('chainmail_')) return 'chainmail';
    if (n.startsWith('leather_')) return 'leather';
    if (n === 'turtle_helmet') return 'turtle';
    return null;
  };

  const pSprites = SPRITE_MANIFEST.player || {};
  if (pSprites.steve) {
    const layers = [];
    const addLayer = (key, enchanted = false) => {
      const src = pSprites[key];
      if (!src) return;
      layers.push(`<img class="mc-player-layer${enchanted ? ' enchanted' : ''}" src="${src}" alt="" decoding="async" draggable="false" />`);
    };

    const isElytra = stripNs(chest?.id || '') === 'elytra';
    if (isElytra) addLayer('elytra', Boolean(chest?.enchantments?.length));

    addLayer('steve', false);

    const legsMat = armorMatSlug(legs?.id);
    if (legsMat) addLayer(`leggings_${legsMat}`, Boolean(legs?.enchantments?.length));

    const bootsMat = armorMatSlug(boots?.id);
    if (bootsMat) addLayer(`boots_${bootsMat}`, Boolean(boots?.enchantments?.length));

    const chestMat = !isElytra ? armorMatSlug(chest?.id) : null;
    if (chestMat) addLayer(`chestplate_${chestMat}`, Boolean(chest?.enchantments?.length));

    const helmMat = armorMatSlug(helm?.id);
    if (helmMat) {
      addLayer(`helmet_${helmMat}`, Boolean(helm?.enchantments?.length));
    } else if (helm?.id) {
      layers.push(`<div class="mc-player-head-item">${renderItemIcon(helm.id, '', helm.potion)}</div>`);
    }

    if (mainHandItem?.id) {
      const mhEnch = mainHandItem.enchantments?.length ? ' enchanted' : '';
      layers.push(`<div class="mc-player-hand-main${mhEnch}">${renderItemIcon(mainHandItem.id, '', mainHandItem.potion)}</div>`);
    }

    if (offhandItem?.id) {
      const ohEnch = offhandItem.enchantments?.length ? ' enchanted' : '';
      layers.push(`<div class="mc-player-hand-off${ohEnch}">${renderItemIcon(offhandItem.id, '', offhandItem.potion)}</div>`);
    }

    return `<div class="mc-player-stage" aria-hidden="true">${layers.join('')}</div>`;
  }

  return svgWrap(px(5, 2, 6, 4, '#c99573') + px(4, 6, 8, 5, '#28909c') + px(5, 11, 6, 4, '#3a3b82'), 'player-doll-svg');
}

// ============================================================================
// MAIN PUBLIC ICON FUNCTIONS
// ============================================================================
export function renderAdvancementIcon(advId, fallbackItemId, extraClass = 'aa-icon-svg') {
  const src = SPRITE_MANIFEST.advancements[advId];
  if (src) return imgTag(src, extraClass);
  return renderItemIcon(fallbackItemId, extraClass);
}

export function renderItemIcon(itemId, extraClass = 'aa-icon-svg', potionId = null) {
  const name = stripNs(itemId);
  const fullId = `minecraft:${name}`;

  const manifestSrc = SPRITE_MANIFEST.items[fullId] || SPRITE_MANIFEST.items[name] || SPRITE_MANIFEST.food[name];
  if (manifestSrc) return imgTag(manifestSrc, extraClass);

  // Shulker boxes (all 17 colors)
  if (name === 'shulker_box' || name.endsWith('_shulker_box')) {
    const color = name === 'shulker_box' ? 'default' : name.replace('_shulker_box', '');
    return renderShulkerSvg(color, extraClass);
  }

  // Potions & Honey Bottle
  if (name === 'honey_bottle') return renderPotionSvg('honey', extraClass, 'normal');
  if (name === 'splash_potion') return renderPotionSvg(potionId || 'swift', extraClass, 'splash');
  if (name === 'lingering_potion') return renderPotionSvg(potionId || 'regen', extraClass, 'lingering');
  if (name === 'potion' || name.startsWith('potion_')) return renderPotionSvg(potionId || name, extraClass, 'normal');

  // Tools & Weapons by material suffix
  for (const [mat, [main, hi, dark]] of Object.entries(TOOL_MATS)) {
    if (name === `${mat}_sword`) return renderSwordSvg(main, hi, extraClass);
    if (name === `${mat}_pickaxe`) return renderPickaxeSvg(main, hi, extraClass);
    if (name === `${mat}_axe`) return renderAxeSvg(main, hi, extraClass);
    if (name === `${mat}_shovel`) return renderShovelSvg(main, hi, extraClass);
    if (name === `${mat}_hoe`) return renderHoeSvg(main, hi, extraClass);
    if (name === `${mat}_helmet`) return renderHelmetSvg(main, hi, dark, extraClass);
    if (name === `${mat}_chestplate`) return renderChestplateSvg(main, hi, dark, extraClass);
    if (name === `${mat}_leggings`) return renderLeggingsSvg(main, hi, dark, extraClass);
    if (name === `${mat}_boots`) return renderBootsSvg(main, hi, dark, extraClass);
    if (name === `${mat}_horse_armor`) return renderChestplateSvg(main, hi, dark, extraClass);
  }

  // Specific iconic 1.16.1 items, foods, tools, and blocks
  switch (name) {
    // Key AA Pickups & Special Gear
    case 'turtle_helmet': return renderHelmetSvg('#48a842', '#7ae072', '#266922', extraClass);
    case 'elytra': return svgWrap(px(2, 3, 5, 10, '#8d94a3') + px(9, 3, 5, 10, '#8d94a3') + px(3, 4, 3, 7, '#b5bcc9') + px(10, 4, 3, 7, '#b5bcc9') + px(6, 3, 4, 3, '#525763'), extraClass);
    case 'trident': return svgWrap(px(11, 1, 2, 5, '#59e0d0') + px(8, 2, 2, 4, '#59e0d0') + px(13, 3, 2, 4, '#59e0d0') + px(9, 5, 4, 2, '#2ea89c') + px(7, 7, 2, 2, '#2ea89c') + px(5, 9, 2, 2, '#2ea89c') + px(3, 11, 2, 3, '#1f7a70'), extraClass);
    case 'shield': return svgWrap(px(4, 2, 8, 12, '#9c6e3b') + px(3, 2, 1, 11, '#a6aeb8') + px(12, 2, 1, 11, '#a6aeb8') + px(4, 2, 8, 1, '#cfd6de') + px(4, 13, 8, 1, '#68707a') + px(7, 6, 2, 4, '#cfd6de'), extraClass);
    case 'nautilus_shell': return svgWrap(px(4, 3, 8, 10, '#e3d5c3') + px(3, 5, 10, 6, '#d4bfaa') + px(5, 5, 6, 5, '#b87e6c') + px(6, 6, 3, 3, '#6e3d32'), extraClass);
    case 'heart_of_the_sea': return svgWrap(px(4, 3, 8, 10, '#2bb8d6') + px(3, 4, 10, 8, '#1e8fb0') + px(5, 5, 6, 6, '#7be8ff') + px(6, 6, 3, 3, '#e0fcff'), extraClass);
    case 'conduit': return svgWrap(px(3, 3, 10, 10, '#c2ad92') + px(4, 4, 8, 8, '#9e8468') + px(6, 6, 4, 4, '#4ce8ff') + px(7, 7, 2, 2, '#e0fcff'), extraClass);
    case 'totem_of_undying': return svgWrap(px(5, 2, 6, 5, '#f5c82e') + px(2, 6, 12, 3, '#eab308') + px(5, 7, 6, 7, '#d99b1a') + px(6, 4, 1, 1, '#22c55e') + px(9, 4, 1, 1, '#22c55e'), extraClass);
    case 'crossbow': return svgWrap(px(3, 4, 10, 2, '#94a3b8') + px(4, 6, 8, 2, '#7d542d') + px(7, 2, 2, 11, '#7d542d') + px(6, 4, 4, 2, '#cbd5e1'), extraClass);
    case 'bow': return svgWrap(px(9, 2, 2, 3, '#8f5f32') + px(11, 5, 2, 6, '#8f5f32') + px(9, 11, 2, 3, '#8f5f32') + px(4, 3, 1, 10, '#e2e8f0') + px(5, 7, 6, 2, '#cbd5e1'), extraClass);
    case 'arrow': case 'spectral_arrow': case 'tipped_arrow': {
      const tip = name === 'spectral_arrow' ? '#fde047' : (name === 'tipped_arrow' ? '#c084fc' : '#cbd5e1');
      return svgWrap(px(10, 2, 4, 4, tip) + px(7, 6, 3, 3, '#9c6b3b') + px(5, 8, 3, 3, '#9c6b3b') + px(2, 11, 4, 3, '#f8fafc'), extraClass);
    }
    case 'firework_rocket': return svgWrap(px(6, 2, 4, 3, '#ef4444') + px(5, 5, 6, 6, '#e2e8f0') + px(5, 7, 6, 2, '#ef4444') + px(7, 11, 2, 3, '#9c6b3b'), extraClass);
    case 'ender_eye': return svgWrap(px(4, 3, 8, 10, '#16a34a') + px(3, 4, 10, 8, '#15803d') + px(5, 5, 6, 6, '#4ade80') + px(7, 5, 2, 6, '#052e16'), extraClass);
    case 'ender_pearl': return svgWrap(px(4, 3, 8, 10, '#0f766e') + px(3, 4, 10, 8, '#115e59') + px(5, 5, 5, 5, '#2dd4bf') + px(6, 5, 2, 2, '#ccfbf1'), extraClass);
    case 'nether_star': return svgWrap(px(7, 2, 2, 12, '#f8fafc') + px(2, 7, 12, 2, '#f8fafc') + px(5, 5, 6, 6, '#fef08a') + px(6, 6, 4, 4, '#ffffff'), extraClass);
    case 'blaze_rod': return svgWrap(px(11, 2, 3, 3, '#fef08a') + px(9, 4, 3, 3, '#facc15') + px(7, 6, 3, 3, '#f59e0b') + px(5, 8, 3, 3, '#ea580c') + px(3, 10, 3, 3, '#c2410c'), extraClass);
    case 'blaze_powder': return svgWrap(px(5, 4, 6, 8, '#f59e0b') + px(4, 6, 8, 5, '#ea580c') + px(6, 5, 3, 3, '#fef08a'), extraClass);
    case 'ghast_tear': return svgWrap(px(7, 2, 2, 3, '#e2e8f0') + px(6, 5, 4, 3, '#cbd5e1') + px(5, 8, 6, 4, '#f8fafc') + px(6, 12, 4, 2, '#94a3b8'), extraClass);
    case 'fire_charge': return svgWrap(px(4, 4, 8, 8, '#3b241d') + px(5, 5, 6, 6, '#ea580c') + px(6, 6, 4, 4, '#facc15'), extraClass);
    case 'dragon_egg': return svgWrap(px(6, 2, 4, 2, '#18141f') + px(4, 4, 8, 4, '#18141f') + px(3, 8, 10, 4, '#120f17') + px(5, 12, 6, 2, '#18141f') + px(5, 5, 2, 2, '#a855f7') + px(9, 9, 2, 2, '#9333ea'), extraClass);
    case 'dragon_breath': return renderPotionSvg('regen', extraClass, 'normal');
    case 'end_crystal': return svgWrap(px(3, 11, 10, 3, '#334155') + px(4, 3, 8, 8, '#e2e8f066') + px(6, 5, 4, 4, '#e879f9'), extraClass);
    case 'shulker_shell': return svgWrap(px(3, 5, 10, 7, '#946694') + px(4, 4, 8, 3, '#b584b5') + px(5, 9, 6, 3, '#5c365c'), extraClass);
    case 'flint_and_steel': return svgWrap(px(4, 3, 6, 3, '#cbd5e1') + px(8, 5, 3, 6, '#94a3b8') + px(4, 8, 4, 5, '#334155') + px(3, 4, 2, 2, '#f97316'), extraClass);
    case 'shears': return svgWrap(px(4, 3, 3, 5, '#cfd6de') + px(9, 3, 3, 5, '#cfd6de') + px(6, 7, 4, 2, '#949ea8') + px(4, 9, 3, 4, '#c94338') + px(9, 9, 3, 4, '#c94338'), extraClass);
    case 'fishing_rod': return svgWrap(px(3, 11, 2, 3, '#7d542d') + px(5, 8, 2, 3, '#7d542d') + px(7, 5, 2, 3, '#7d542d') + px(9, 2, 2, 3, '#7d542d') + px(11, 4, 1, 8, '#e2e8f0') + px(10, 11, 3, 2, '#ef4444'), extraClass);
    case 'warped_fungus_on_a_stick': return svgWrap(px(3, 10, 3, 4, '#7d542d') + px(5, 7, 3, 3, '#7d542d') + px(8, 4, 3, 3, '#7d542d') + px(10, 7, 4, 4, '#14b8a6') + px(11, 11, 2, 2, '#e2e8f0'), extraClass);
    case 'carrot_on_a_stick': return svgWrap(px(3, 10, 3, 4, '#7d542d') + px(5, 7, 3, 3, '#7d542d') + px(8, 4, 3, 3, '#7d542d') + px(10, 7, 4, 4, '#f97316') + px(11, 6, 2, 2, '#4ade80'), extraClass);

    // Foods (all 39 Balanced Diet foods!)
    case 'apple': return renderAppleSvg('#dc2626', '#fca5a5', false, extraClass);
    case 'golden_apple': return renderAppleSvg('#facc15', '#fef9c3', false, extraClass);
    case 'enchanted_golden_apple': return renderAppleSvg('#facc15', '#fef08a', true, extraClass);
    case 'bread': return svgWrap(px(3, 6, 10, 6, '#c78c36') + px(4, 5, 8, 3, '#e3ad54') + px(5, 6, 2, 2, '#99641b') + px(9, 6, 2, 2, '#99641b'), extraClass);
    case 'carrot': return svgWrap(px(10, 2, 4, 3, '#4ade80') + px(8, 5, 4, 3, '#f97316') + px(6, 7, 4, 3, '#ea580c') + px(4, 9, 4, 3, '#f97316') + px(3, 11, 2, 2, '#c2410c'), extraClass);
    case 'golden_carrot': return svgWrap(px(10, 2, 4, 3, '#bef264') + px(8, 5, 4, 3, '#facc15') + px(6, 7, 4, 3, '#eab308') + px(4, 9, 4, 3, '#facc15') + px(3, 11, 2, 2, '#ca8a04'), extraClass);
    case 'potato': return svgWrap(px(4, 5, 8, 7, '#cfa459') + px(5, 4, 6, 8, '#deb871') + px(6, 6, 2, 1, '#9e7535') + px(9, 9, 2, 1, '#9e7535'), extraClass);
    case 'baked_potato': return svgWrap(px(4, 5, 8, 7, '#9e6224') + px(5, 4, 6, 8, '#bd7c35') + px(6, 5, 4, 3, '#fae084'), extraClass);
    case 'poisonous_potato': return svgWrap(px(4, 5, 8, 7, '#879c46') + px(5, 4, 6, 8, '#a6ba59') + px(6, 6, 3, 3, '#4e7828'), extraClass);
    case 'beetroot': return svgWrap(px(7, 2, 3, 3, '#4ade80') + px(5, 5, 6, 7, '#9e1c32') + px(4, 6, 8, 5, '#b8253d') + px(7, 12, 2, 2, '#731122'), extraClass);
    case 'beef': return renderMeatSvg('#d94646', '#f5c2c2', '#8f2222', extraClass);
    case 'cooked_beef': return renderMeatSvg('#7d4124', '#a8603a', '#4a2412', extraClass);
    case 'porkchop': return renderMeatSvg('#f29ca8', '#fce1e6', '#ba6672', extraClass);
    case 'cooked_porkchop': return renderMeatSvg('#c78d4a', '#e8bb82', '#8a5c28', extraClass);
    case 'mutton': return renderMeatSvg('#d44e4e', '#f5dada', '#8a2929', extraClass);
    case 'cooked_mutton': return renderMeatSvg('#87482c', '#b56e4a', '#522917', extraClass);
    case 'chicken': return renderMeatSvg('#f0c2b4', '#fff', '#c78c7d', extraClass);
    case 'cooked_chicken': return renderMeatSvg('#c97a34', '#f2e8d5', '#874b1a', extraClass);
    case 'rabbit': return renderMeatSvg('#e39c8d', '#f5dcd5', '#a66256', extraClass);
    case 'cooked_rabbit': return renderMeatSvg('#b06c35', '#d9995e', '#75431c', extraClass);
    case 'cod': return renderFishSvg('#c4a987', '#8f775c', '#1a1a1a', extraClass);
    case 'cooked_cod': return renderFishSvg('#b8894d', '#875c2b', '#2b1a0c', extraClass);
    case 'salmon': case 'salmon_stats': return renderFishSvg('#c94d4d', '#4d8a6e', '#1a1a1a', extraClass);
    case 'cooked_salmon': return renderFishSvg('#d97d52', '#a6512c', '#2b1a0c', extraClass);
    case 'tropical_fish': return renderFishSvg('#f57e27', '#ffffff', '#1a1a1a', extraClass);
    case 'pufferfish': return svgWrap(px(4, 4, 8, 8, '#f0c44d') + px(5, 8, 6, 4, '#f5edd3') + px(3, 5, 2, 2, '#d49d2a') + px(11, 5, 2, 2, '#d49d2a') + px(5, 6, 2, 2, '#1f6e8c') + px(9, 6, 2, 2, '#1f6e8c'), extraClass);
    case 'cookie': return svgWrap(px(3, 4, 10, 8, '#c78944') + px(4, 3, 8, 10, '#d99e57') + px(5, 5, 2, 2, '#4a2810') + px(9, 6, 2, 2, '#4a2810') + px(6, 9, 2, 2, '#4a2810'), extraClass);
    case 'pumpkin_pie': return svgWrap(px(2, 6, 12, 6, '#c78d44') + px(3, 5, 10, 5, '#e07a24') + px(5, 6, 5, 3, '#f29e44'), extraClass);
    case 'cake': return svgWrap(px(2, 7, 12, 6, '#c78a4a') + px(2, 5, 12, 3, '#f5f5f5') + px(4, 4, 2, 2, '#dc2626') + px(10, 4, 2, 2, '#dc2626'), extraClass);
    case 'melon_slice': return svgWrap(px(3, 9, 10, 3, '#4da62e') + px(4, 6, 8, 4, '#e03e3e') + px(5, 5, 6, 2, '#f25c5c') + px(6, 7, 1, 1, '#1a1a1a') + px(9, 7, 1, 1, '#1a1a1a'), extraClass);
    case 'sweet_berries': return svgWrap(px(6, 2, 4, 3, '#2d7a2d') + px(4, 5, 4, 4, '#b81d2c') + px(8, 6, 4, 4, '#991422') + px(6, 9, 4, 4, '#d92638'), extraClass);
    case 'dried_kelp': return svgWrap(px(3, 4, 10, 8, '#2b3b22') + px(4, 5, 8, 6, '#3e5232') + px(5, 6, 6, 2, '#546e44'), extraClass);
    case 'rotten_flesh': return renderMeatSvg('#7d5c2b', '#6ba339', '#4a3216', extraClass);
    case 'spider_eye': return svgWrap(px(4, 4, 8, 8, '#7a1932') + px(5, 5, 6, 6, '#b82548') + px(6, 6, 3, 3, '#4ade80') + px(7, 7, 1, 1, '#111'), extraClass);
    case 'chorus_fruit': case 'popped_chorus_fruit': return svgWrap(px(4, 4, 8, 8, '#8a5299') + px(5, 5, 6, 6, '#b078bf') + px(6, 6, 2, 2, '#e3c2eb'), extraClass);
    case 'mushroom_stew': return renderBowlFoodSvg('#b87d5e', extraClass);
    case 'beetroot_soup': return renderBowlFoodSvg('#b82538', extraClass);
    case 'rabbit_stew': return renderBowlFoodSvg('#cf8544', extraClass);
    case 'suspicious_stew': return renderBowlFoodSvg('#8fc959', extraClass);

    // Buckets
    case 'bucket': return renderBucketSvg(null, extraClass);
    case 'water_bucket': return renderBucketSvg('#3b82f6', extraClass);
    case 'lava_bucket': return renderBucketSvg('#f97316', extraClass);
    case 'milk_bucket': return renderBucketSvg('#f8fafc', extraClass);
    case 'cod_bucket': case 'salmon_bucket': case 'pufferfish_bucket': case 'tropical_fish_bucket': return renderBucketSvg('#38bdf8', extraClass);

    // Ingots, Gems & Raw Materials
    case 'iron_ingot': return renderIngotSvg('#d9e0e6', '#ffffff', '#8f98a1', extraClass);
    case 'gold_ingot': return renderIngotSvg('#f7cf36', '#fff299', '#b88612', extraClass);
    case 'netherite_ingot': return renderIngotSvg('#524854', '#786b7a', '#2e2830', extraClass);
    case 'brick': return renderIngotSvg('#a85038', '#c96c53', '#733120', extraClass);
    case 'nether_brick': return renderIngotSvg('#47242b', '#693741', '#291217', extraClass);
    case 'netherite_scrap': return svgWrap(px(3, 4, 10, 8, '#5c3c31') + px(4, 5, 8, 6, '#7a5244') + px(6, 6, 4, 3, '#3d251e'), extraClass);
    case 'diamond': return svgWrap(px(5, 2, 6, 12, '#3ee3d8') + px(3, 4, 10, 8, '#28bfb5') + px(5, 4, 4, 4, '#a6fff8'), extraClass);
    case 'emerald': return svgWrap(px(5, 2, 6, 12, '#22c55e') + px(4, 4, 8, 8, '#16a34a') + px(5, 4, 3, 4, '#86efac'), extraClass);
    case 'lapis_lazuli': return svgWrap(px(4, 3, 8, 10, '#2563eb') + px(3, 5, 10, 6, '#1d4ed8') + px(5, 5, 3, 3, '#60a5fa'), extraClass);
    case 'quartz': return svgWrap(px(4, 4, 8, 8, '#ebe6dc') + px(5, 3, 6, 10, '#f7f4ed') + px(6, 5, 3, 3, '#ffffff'), extraClass);
    case 'coal': case 'charcoal': return svgWrap(px(4, 4, 8, 8, '#222429') + px(3, 5, 10, 6, '#17181c') + px(5, 5, 3, 2, '#454954'), extraClass);
    case 'flint': return svgWrap(px(5, 3, 6, 10, '#363940') + px(4, 6, 8, 6, '#24262b') + px(6, 4, 2, 3, '#6b707d'), extraClass);
    case 'redstone': return svgWrap(px(4, 5, 8, 7, '#dc2626') + px(6, 3, 4, 10, '#ef4444') + px(5, 6, 2, 2, '#fca5a5'), extraClass);
    case 'glowstone_dust': return svgWrap(px(4, 5, 8, 7, '#eab308') + px(6, 3, 4, 10, '#facc15') + px(5, 6, 2, 2, '#fef9c3'), extraClass);
    case 'gunpowder': return svgWrap(px(4, 5, 8, 7, '#646b73') + px(6, 3, 4, 10, '#858d96') + px(5, 6, 2, 2, '#b0b8c2'), extraClass);
    case 'sugar': return svgWrap(px(4, 5, 8, 7, '#e2e8f0') + px(6, 4, 4, 8, '#ffffff'), extraClass);
    case 'bone_meal': return svgWrap(px(4, 5, 8, 7, '#e6e2d5') + px(6, 4, 4, 8, '#f7f5ed'), extraClass);
    case 'bone': return svgWrap(px(10, 2, 4, 3, '#f0ece1') + px(8, 5, 3, 3, '#e3decb') + px(5, 8, 3, 3, '#e3decb') + px(2, 10, 4, 4, '#f0ece1'), extraClass);
    case 'stick': return svgWrap(px(11, 2, 2, 3, '#9c6b3b') + px(9, 5, 2, 3, '#82542e') + px(7, 7, 2, 3, '#9c6b3b') + px(5, 9, 2, 3, '#82542e') + px(3, 11, 2, 3, '#694322'), extraClass);
    case 'string': return svgWrap(px(4, 3, 3, 2, '#f1f5f9') + px(6, 5, 4, 2, '#cbd5e1') + px(9, 7, 3, 3, '#f1f5f9') + px(5, 10, 5, 2, '#cbd5e1') + px(3, 11, 3, 2, '#f1f5f9'), extraClass);
    case 'feather': return svgWrap(px(10, 2, 4, 4, '#f8fafc') + px(7, 4, 5, 5, '#e2e8f0') + px(5, 7, 4, 4, '#f8fafc') + px(3, 11, 3, 3, '#cbd5e1'), extraClass);
    case 'leather': case 'rabbit_hide': return svgWrap(px(4, 3, 8, 10, '#9e5d33') + px(3, 5, 10, 6, '#bd7546') + px(5, 5, 5, 4, '#7d4420'), extraClass);
    case 'slime_ball': return svgWrap(px(4, 4, 8, 8, '#63c94b') + px(5, 5, 6, 6, '#84e86b') + px(6, 6, 2, 2, '#d4ffc9'), extraClass);
    case 'magma_cream': return svgWrap(px(4, 4, 8, 8, '#d95314') + px(5, 5, 6, 6, '#f59e0b') + px(6, 6, 2, 2, '#fef08a'), extraClass);
    case 'honeycomb': return svgWrap(px(4, 3, 8, 10, '#f59e0b') + px(3, 5, 10, 6, '#fbbf24') + px(6, 6, 2, 2, '#b45309') + px(9, 8, 2, 2, '#b45309'), extraClass);
    case 'egg': return svgWrap(px(5, 3, 6, 10, '#ebd9b5') + px(4, 5, 8, 7, '#f5e8cc') + px(6, 5, 2, 3, '#ffffff'), extraClass);
    case 'snowball': return svgWrap(px(4, 4, 8, 8, '#dbeafe') + px(5, 5, 6, 6, '#ffffff'), extraClass);
    case 'paper': return svgWrap(px(4, 2, 8, 12, '#f1f5f9') + px(5, 5, 6, 1, '#94a3b8') + px(5, 8, 6, 1, '#94a3b8') + px(5, 11, 4, 1, '#94a3b8'), extraClass);
    case 'book': case 'writable_book': case 'written_book': case 'enchanted_book': {
      const cover = name === 'enchanted_book' ? '#7e22ce' : '#7d4b26';
      return svgWrap(px(3, 3, 10, 10, cover) + px(4, 4, 8, 8, name === 'enchanted_book' ? '#a855f7' : '#9c6238') + px(4, 11, 9, 2, '#f2ede1') + (name === 'enchanted_book' ? px(6, 6, 4, 3, '#fde047') : ''), extraClass);
    }
    case 'map': case 'filled_map': return svgWrap(px(2, 2, 12, 12, '#e3d1a3') + px(4, 4, 4, 4, '#65a30d') + px(8, 7, 4, 4, '#38bdf8') + px(5, 9, 3, 2, '#ca8a04'), extraClass);
    case 'compass': return svgWrap(px(4, 3, 8, 10, '#94a3b8') + px(3, 4, 10, 8, '#cbd5e1') + px(5, 5, 6, 6, '#334155') + px(7, 5, 2, 4, '#ef4444'), extraClass);
    case 'clock': return svgWrap(px(4, 3, 8, 10, '#d9a420') + px(3, 4, 10, 8, '#facc15') + px(5, 5, 6, 6, '#38bdf8') + px(5, 8, 6, 3, '#1e3a8a') + px(7, 5, 2, 2, '#fef08a'), extraClass);
    case 'saddle': return svgWrap(px(3, 5, 10, 6, '#8f4b22') + px(4, 4, 8, 5, '#b56331') + px(5, 9, 2, 3, '#4a2611') + px(9, 9, 2, 3, '#4a2611'), extraClass);
    case 'lead': return svgWrap(px(4, 3, 8, 2, '#a67c46') + px(3, 5, 2, 6, '#a67c46') + px(11, 5, 2, 6, '#a67c46') + px(4, 11, 8, 2, '#855f30'), extraClass);
    case 'name_tag': return svgWrap(px(9, 2, 4, 4, '#94a3b8') + px(3, 6, 8, 7, '#d9c59c') + px(5, 8, 4, 2, '#6b5c42'), extraClass);
    case 'bowl': return svgWrap(px(2, 7, 12, 3, '#9c6b3b') + px(3, 10, 10, 3, '#7d5228') + px(5, 13, 6, 1, '#5e3c1b'), extraClass);
    case 'glass_bottle': return svgWrap(px(6, 2, 4, 2, '#cbd5e1') + px(4, 5, 8, 9, '#94a3b8') + px(5, 6, 6, 7, '#e2e8f055'), extraClass);
    case 'scute': return svgWrap(px(4, 4, 8, 8, '#46a340') + px(5, 5, 6, 6, '#65cf5d') + px(6, 6, 3, 3, '#a6f59f'), extraClass);
    case 'phantom_membrane': return svgWrap(px(3, 4, 10, 8, '#d4dbe6') + px(5, 5, 6, 6, '#eef2f7'), extraClass);
    case 'prismarine_shard': return svgWrap(px(5, 3, 6, 10, '#4d9e8e') + px(4, 5, 8, 6, '#75cbb9'), extraClass);
    case 'prismarine_crystals': return svgWrap(px(5, 4, 6, 8, '#a6f0e3') + px(4, 6, 8, 4, '#d4fff8'), extraClass);
    case 'ominous_banner': return svgWrap(px(4, 1, 8, 13, '#475569') + px(5, 2, 6, 5, '#94a3b8') + px(5, 8, 6, 4, '#1e293b') + px(6, 4, 1, 1, '#111') + px(9, 4, 1, 1, '#111'), extraClass);
    case 'cat_stats': return renderCatFaceSvg('tabby', extraClass);

    // Iconic 3D Isometric Blocks!
    case 'grass_block': return renderIsoCube('#65b83b', '#87603c', '#6b4a2c', px(2, 5, 2, 2, '#53a32e') + px(4, 6, 2, 2, '#53a32e') + px(6, 7, 2, 2, '#53a32e') + px(8, 7, 2, 2, '#418523') + px(10, 6, 2, 2, '#418523') + px(12, 5, 2, 2, '#418523'), extraClass);
    case 'podzol': return renderIsoCube('#7d5129', '#87603c', '#6b4a2c', px(2, 5, 6, 2, '#69401d') + px(8, 6, 6, 2, '#523014'), extraClass);
    case 'mycelium': return renderIsoCube('#877487', '#87603c', '#6b4a2c', px(2, 5, 6, 2, '#736173') + px(8, 6, 6, 2, '#5e4e5e'), extraClass);
    case 'dirt': case 'coarse_dirt': return renderIsoCube('#966a44', '#855c3a', '#69472b', px(4, 8, 2, 1, '#5e4026') + px(10, 9, 2, 1, '#4f351e'), extraClass);
    case 'grass_path': return renderIsoCube('#c9b06b', '#87603c', '#6b4a2c', px(2, 5, 6, 1, '#b59955') + px(8, 6, 6, 1, '#997f42'), extraClass);
    case 'sand': return renderIsoCube('#ede0a4', '#dbd092', '#bfb277', '', extraClass);
    case 'red_sand': return renderIsoCube('#d47539', '#bd642d', '#994d1f', '', extraClass);
    case 'gravel': return renderIsoCube('#949090', '#807c7c', '#666262', px(4, 8, 2, 1, '#555') + px(10, 9, 2, 1, '#a8a4a4'), extraClass);
    case 'stone': case 'infested_stone': case 'smooth_stone': return renderIsoCube('#9ea3a8', '#858a8f', '#6b7075', px(4, 8, 3, 1, '#70757a') + px(9, 10, 3, 1, '#575c61'), extraClass);
    case 'cobblestone': case 'infested_cobblestone': return renderIsoCube('#94999e', '#7a7f85', '#5e6369', px(3, 7, 2, 2, '#54585e') + px(5, 9, 2, 2, '#a3a8ad') + px(9, 8, 2, 2, '#474b50') + px(11, 10, 2, 2, '#7d8287'), extraClass);
    case 'mossy_cobblestone': return renderIsoCube('#708f62', '#647d5a', '#4e6346', px(4, 8, 2, 2, '#559638') + px(10, 9, 2, 2, '#417829'), extraClass);
    case 'obsidian': return renderIsoCube('#2a1d3d', '#1b1129', '#120b1c', px(5, 4, 2, 1, '#4c346e') + px(9, 9, 2, 2, '#3a2557'), extraClass);
    case 'crying_obsidian': return renderIsoCube('#2a1d3d', '#1b1129', '#120b1c', px(4, 8, 2, 3, '#a855f7') + px(10, 7, 2, 3, '#c084fc') + px(6, 3, 2, 1, '#9333ea'), extraClass);
    case 'bedrock': return renderIsoCube('#595c61', '#3b3e42', '#26282b', px(4, 7, 2, 2, '#787c82') + px(10, 9, 2, 2, '#141517'), extraClass);
    case 'ancient_debris': return renderIsoCube('#785c4f', '#63483d', '#4a342c', px(5, 3, 6, 2, '#4a342c') + px(3, 8, 4, 2, '#8a6d60') + px(9, 9, 4, 2, '#33221c'), extraClass);
    case 'netherrack': return renderIsoCube('#803333', '#692626', '#4f1b1b', px(4, 8, 2, 2, '#4f1b1b') + px(10, 9, 2, 2, '#8f3d3d'), extraClass);
    case 'soul_sand': case 'soul_soil': return renderIsoCube('#5c463a', '#4a372d', '#36271f', px(4, 8, 2, 2, '#291c15') + px(10, 8, 2, 2, '#291c15'), extraClass);
    case 'basalt': case 'polished_basalt': return renderIsoCube('#696b73', '#52545c', '#3b3d45', px(4, 6, 1, 6, '#383a42') + px(10, 6, 1, 6, '#26282e'), extraClass);
    case 'blackstone': case 'polished_blackstone': return renderIsoCube('#3b3945', '#2a2833', '#1c1b24', px(4, 8, 2, 2, '#4d4a59') + px(10, 9, 2, 2, '#14131a'), extraClass);
    case 'glowstone': return renderIsoCube('#f7d872', '#d9a841', '#a87822', px(5, 3, 3, 2, '#fff7c2') + px(4, 8, 2, 2, '#fff29c') + px(10, 8, 2, 2, '#825914'), extraClass);
    case 'shroomlight': return renderIsoCube('#ffba59', '#e88b35', '#bd611e', px(6, 3, 4, 2, '#fff099') + px(5, 8, 2, 2, '#ffe073'), extraClass);
    case 'magma_block': return renderIsoCube('#73261a', '#4f1a12', '#36100b', px(5, 3, 4, 2, '#f97316') + px(4, 8, 3, 2, '#f59e0b') + px(9, 9, 3, 2, '#ea580c'), extraClass);
    case 'tnt': return renderIsoCube('#c9322c', '#bd2b26', '#941f1b', px(2, 8, 6, 3, '#f2f2f2') + px(8, 8, 6, 3, '#d9d9d9') + px(3, 9, 4, 1, '#1c1c1c') + px(9, 9, 4, 1, '#1c1c1c'), extraClass);
    case 'cactus': return renderIsoCube('#5ca832', '#498f24', '#346e17', px(1, 6, 1, 1, '#1f420e') + px(14, 7, 1, 1, '#1f420e') + px(4, 7, 1, 5, '#346e17') + px(11, 7, 1, 5, '#25520f') + px(6, 3, 1, 1, '#d4e8b5') + px(9, 4, 1, 1, '#d4e8b5'), extraClass);
    case 'bee_nest': case 'beehive': return renderIsoCube('#e6b84c', '#cf9c36', '#a67721', px(2, 8, 6, 1, '#754e12') + px(8, 8, 6, 1, '#5e3d0c') + px(4, 10, 2, 2, '#2b1b06'), extraClass);
    case 'honey_block': return renderIsoCube('#f7be38', '#e69d1e', '#bd7a0e', px(4, 7, 3, 4, '#ffd966'), extraClass);
    case 'honeycomb_block': return renderIsoCube('#f5aa22', '#db8a14', '#b0660a', px(4, 8, 2, 2, '#ffd059') + px(10, 8, 2, 2, '#8a4c05'), extraClass);
    case 'slime_block': return renderIsoCube('#84e86b', '#63c94b', '#48a333', px(5, 7, 3, 3, '#3b8729'), extraClass);
    case 'hay_block': return renderIsoCube('#dec24b', '#c9a936', '#a68723', px(2, 8, 6, 2, '#b82825') + px(8, 8, 6, 2, '#8f1b19'), extraClass);
    case 'pumpkin': return renderIsoCube('#d97714', '#c4650e', '#994b08', px(7, 2, 2, 2, '#5c7826'), extraClass);
    case 'carved_pumpkin': case 'jack_o_lantern': {
      const face = name === 'jack_o_lantern' ? '#fef08a' : '#261408';
      return renderIsoCube('#d97714', '#c4650e', '#994b08', px(3, 7, 2, 2, face) + px(6, 8, 1, 2, face) + px(3, 10, 4, 2, face), extraClass);
    }
    case 'melon': return renderIsoCube('#8eb835', '#789e29', '#5b7a1c', px(4, 6, 1, 6, '#486314') + px(11, 6, 1, 6, '#394f0f'), extraClass);
    case 'bookshelf': return renderIsoCube('#c9a263', '#a88146', '#7a5a2d', px(3, 7, 1, 3, '#c93832') + px(5, 7, 1, 3, '#3878c9') + px(9, 7, 1, 3, '#48a842') + px(11, 7, 1, 3, '#d9a420') + px(3, 10, 4, 1, '#5c4221') + px(9, 10, 4, 1, '#473218'), extraClass);
    case 'crafting_table': return renderIsoCube('#b8854b', '#9c6e3b', '#755029', px(5, 3, 6, 2, '#6e4720') + px(4, 8, 2, 3, '#472c12') + px(10, 8, 2, 3, '#cbd5e1'), extraClass);
    case 'furnace': case 'blast_furnace': case 'smoker': return renderIsoCube('#8f9499', '#757a80', '#5a5e63', px(3, 7, 4, 2, '#242629') + px(3, 10, 4, 2, '#f97316'), extraClass);
    case 'chest': case 'trapped_chest': return renderIsoCube('#b8813b', '#9c6a2b', '#754c1c', px(2, 7, 12, 1, '#472c0e') + px(6, 7, 2, 2, '#e2e8f0'), extraClass);
    case 'ender_chest': return renderIsoCube('#234f52', '#17383b', '#0e2426', px(2, 7, 12, 1, '#081517') + px(6, 7, 2, 2, '#f5c842') + px(4, 3, 3, 2, '#2dd4bf'), extraClass);
    case 'beacon': return renderIsoCube('#8ce3ff', '#4bc7f5', '#2a9dc9', px(5, 5, 6, 5, '#e0f7ff') + px(4, 11, 8, 2, '#241438'), extraClass);
    case 'lodestone': return renderIsoCube('#8f969e', '#6f7680', '#525861', px(5, 3, 6, 2, '#525861') + px(4, 8, 3, 3, '#b8c0c9') + px(9, 8, 3, 3, '#383d45'), extraClass);
    case 'respawn_anchor': return renderIsoCube('#2f1c47', '#211333', '#150c21', px(5, 3, 6, 2, '#facc15') + px(3, 8, 4, 2, '#a855f7') + px(9, 8, 4, 2, '#9333ea'), extraClass);
    case 'enchanting_table': return svgWrap(px(2, 6, 12, 8, '#1e132e') + px(2, 5, 12, 3, '#dc2626') + px(5, 2, 6, 4, '#92400e') + px(6, 3, 4, 2, '#fef3c7'), extraClass);
    case 'anvil': case 'chipped_anvil': case 'damaged_anvil': return svgWrap(px(2, 3, 12, 4, '#595d63') + px(3, 3, 10, 2, '#7d828a') + px(5, 7, 6, 3, '#3e4147') + px(3, 10, 10, 4, '#4c5057'), extraClass);
    case 'brewing_stand': return svgWrap(px(3, 12, 10, 2, '#64748b') + px(7, 3, 2, 9, '#facc15') + px(4, 5, 8, 2, '#f59e0b') + px(3, 8, 3, 3, '#38bdf8') + px(10, 8, 3, 3, '#c084fc'), extraClass);
    case 'cauldron': return svgWrap(px(2, 4, 12, 9, '#484c52') + px(3, 5, 10, 3, '#26292e') + px(3, 13, 3, 2, '#36393e') + px(10, 13, 3, 2, '#36393e'), extraClass);
    case 'hopper': return svgWrap(px(2, 3, 12, 4, '#5c6169') + px(4, 7, 8, 4, '#474b52') + px(6, 11, 4, 3, '#36393e'), extraClass);
    case 'target': return renderIsoCube('#f2e6d0', '#e0d2ba', '#c2b299', px(4, 7, 3, 4, '#dc2626') + px(9, 7, 3, 4, '#b81d1d') + px(6, 3, 4, 2, '#dc2626'), extraClass);
    case 'lectern': return svgWrap(px(3, 2, 10, 5, '#c9a263') + px(5, 3, 6, 2, '#f5f0e1') + px(6, 7, 4, 5, '#a88146') + px(3, 12, 10, 2, '#7a5a2d'), extraClass);
    case 'stonecutter': return svgWrap(px(2, 8, 12, 6, '#8a8f96') + px(5, 3, 6, 5, '#cfd6de') + px(6, 4, 4, 3, '#949ea8'), extraClass);
    case 'grindstone': return svgWrap(px(4, 3, 8, 8, '#94999e') + px(2, 9, 3, 5, '#85603c') + px(11, 9, 3, 5, '#85603c'), extraClass);
    case 'bell': return svgWrap(px(2, 2, 12, 2, '#7a5a2d') + px(5, 4, 6, 7, '#f5c82e') + px(4, 9, 8, 3, '#d9a41a') + px(7, 12, 2, 2, '#8a610b'), extraClass);
    case 'end_stone': return renderIsoCube('#ebe8a9', '#d6d18d', '#b8b270', px(4, 8, 2, 2, '#b8b270') + px(10, 9, 2, 2, '#9c9658'), extraClass);
    case 'purpur_block': case 'purpur_pillar': return renderIsoCube('#b885b8', '#9c689c', '#7a4d7a', px(2, 8, 12, 1, '#5c365c'), extraClass);
    case 'end_portal_frame': return renderIsoCube('#4b9485', '#d6d18d', '#b8b270', px(5, 3, 6, 2, '#2a6b5e'), extraClass);
    case 'nether_portal': return svgWrap(px(2, 1, 12, 14, '#1e142e') + px(4, 3, 8, 10, '#9333ea') + px(5, 4, 6, 8, '#c084fc'), extraClass);
    case 'ice': case 'packed_ice': case 'blue_ice': return renderIsoCube('#a6d8ff', '#7cbff5', '#529ce0', px(4, 7, 3, 2, '#e0f2ff'), extraClass);
    case 'snow_block': case 'snow': return renderIsoCube('#ffffff', '#e6eff7', '#c7d9eb', '', extraClass);
    case 'clay': return renderIsoCube('#b0b8c9', '#969fb0', '#7a8294', '', extraClass);
    case 'sponge': case 'wet_sponge': return renderIsoCube(name === 'wet_sponge' ? '#b8b038' : '#e6db4c', name === 'wet_sponge' ? '#9e962b' : '#ccc036', name === 'wet_sponge' ? '#7d751f' : '#a69a24', px(4, 8, 2, 2, '#7d721a') + px(10, 9, 2, 2, '#695f14'), extraClass);
    case 'prismarine': case 'dark_prismarine': case 'prismarine_bricks': return renderIsoCube('#66b5a5', '#4c9487', '#357368', px(4, 8, 2, 2, '#8ce0cf'), extraClass);
    case 'bone_block': return renderIsoCube('#f2eee1', '#ded9c8', '#bfb9a6', px(6, 3, 4, 2, '#c9c2ad'), extraClass);
    case 'nether_wart_block': return renderIsoCube('#9e1b22', '#821218', '#5e0a0f', px(4, 8, 2, 2, '#ba2931'), extraClass);
    case 'warped_wart_block': return renderIsoCube('#1f9e8e', '#157d70', '#0c5950', px(4, 8, 2, 2, '#34bfa9'), extraClass);
    case 'dried_kelp_block': return renderIsoCube('#3b4f2b', '#2b3b1f', '#1d2914', px(2, 8, 12, 1, '#5e7844'), extraClass);
    case 'torch': case 'soul_torch': case 'redstone_torch': {
      const flame = name === 'soul_torch' ? '#4ce8ff' : (name === 'redstone_torch' ? '#ef4444' : '#facc15');
      return svgWrap(px(7, 6, 2, 8, '#85582e') + px(6, 3, 4, 4, flame) + px(7, 2, 2, 2, '#ffffff'), extraClass);
    }
    case 'lantern': case 'soul_lantern': {
      const glow = name === 'soul_lantern' ? '#4ce8ff' : '#facc15';
      return svgWrap(px(7, 2, 2, 2, '#596169') + px(5, 4, 6, 9, '#3e444a') + px(6, 6, 4, 5, glow), extraClass);
    }
    case 'campfire': case 'soul_campfire': {
      const fire = name === 'soul_campfire' ? '#4ce8ff' : '#f97316';
      return svgWrap(px(2, 11, 12, 3, '#7d542d') + px(5, 4, 6, 7, fire) + px(6, 6, 4, 5, name === 'soul_campfire' ? '#cbf7ff' : '#fde047'), extraClass);
    }
    case 'ladder': return svgWrap(px(3, 2, 2, 12, '#9c6e3b') + px(11, 2, 2, 12, '#9c6e3b') + px(5, 4, 6, 2, '#b8854b') + px(5, 8, 6, 2, '#b8854b') + px(5, 11, 6, 2, '#b8854b'), extraClass);
    case 'scaffolding': return svgWrap(px(2, 2, 12, 2, '#d4b859') + px(2, 4, 2, 10, '#85b842') + px(12, 4, 2, 10, '#85b842') + px(4, 7, 8, 1, '#c4a648'), extraClass);
    case 'cobweb': return svgWrap(px(2, 2, 12, 1, '#e2e8f0') + px(2, 13, 12, 1, '#e2e8f0') + px(2, 2, 1, 12, '#e2e8f0') + px(13, 2, 1, 12, '#e2e8f0') + px(5, 5, 6, 1, '#cbd5e1') + px(5, 10, 6, 1, '#cbd5e1') + px(7, 2, 2, 12, '#cbd5e1') + px(2, 7, 12, 2, '#cbd5e1'), extraClass);
    case 'chain': return svgWrap(px(6, 2, 4, 4, '#64748b') + px(7, 3, 2, 2, '#11111100') + px(7, 5, 2, 6, '#94a3b8') + px(6, 10, 4, 4, '#64748b'), extraClass);
    case 'iron_bars': return svgWrap(px(3, 2, 2, 12, '#94a3b8') + px(7, 2, 2, 12, '#cbd5e1') + px(11, 2, 2, 12, '#94a3b8') + px(2, 7, 12, 2, '#64748b'), extraClass);
    case 'wheat': return svgWrap(px(4, 4, 2, 9, '#d4a62a') + px(7, 2, 2, 11, '#eab308') + px(10, 5, 2, 8, '#ca8a04'), extraClass);
    case 'sugar_cane': case 'bamboo': return svgWrap(px(4, 2, 2, 12, '#78c94b') + px(7, 3, 2, 11, '#5ca834') + px(10, 2, 2, 12, '#8be05c'), extraClass);
    case 'kelp': case 'seagrass': case 'vine': case 'grass': case 'tall_grass': case 'fern': case 'large_fern': case 'lily_pad':
      return svgWrap(px(3, 6, 2, 8, '#489e32') + px(6, 3, 3, 11, '#63bf45') + px(10, 5, 3, 9, '#3c8528'), extraClass);
    case 'nether_wart': return svgWrap(px(3, 7, 10, 6, '#9e1b22') + px(4, 4, 3, 4, '#c92a32') + px(9, 5, 3, 4, '#c92a32'), extraClass);
    case 'wither_rose': return svgWrap(px(7, 7, 2, 7, '#1f2937') + px(5, 3, 6, 5, '#111827') + px(6, 4, 4, 3, '#374151'), extraClass);
    case 'wither_skeleton_skull': return renderHostileMobSvg('wither_skeleton', extraClass);
    case 'skeleton_skull': return renderHostileMobSvg('skeleton', extraClass);
    case 'zombie_head': return renderHostileMobSvg('zombie', extraClass);
    case 'creeper_head': return renderHostileMobSvg('creeper', extraClass);
    case 'dragon_head': return renderHostileMobSvg('ender_dragon', extraClass);
    case 'player_head': return svgWrap(px(3, 3, 10, 10, '#c99674') + px(3, 3, 10, 3, '#3d2817') + px(5, 7, 2, 1, '#fff') + px(6, 7, 1, 1, '#46489e') + px(9, 7, 2, 1, '#fff') + px(9, 7, 1, 1, '#46489e') + px(6, 10, 4, 2, '#693c26'), extraClass);
  }

  // ==========================================================================
  // SMART PROCEDURAL PATTERN MATCHERS FOR ALL 1,000+ MINECRAFT 1.16.1 ITEMS
  // ==========================================================================

  // Ores
  if (name.endsWith('_ore')) {
    const isNether = name.startsWith('nether_');
    const fleck =
      name.includes('diamond') ? '#4cf2e7' :
      name.includes('emerald') ? '#22c55e' :
      name.includes('gold') ? '#facc15' :
      name.includes('iron') ? '#e0b89c' :
      name.includes('coal') ? '#1e2024' :
      name.includes('redstone') ? '#ef4444' :
      name.includes('lapis') ? '#2563eb' :
      name.includes('quartz') ? '#f5f2eb' : '#cbd5e1';
    const [t, l, r] = isNether ? ['#803333', '#692626', '#4f1b1b'] : ['#9ea3a8', '#858a8f', '#6b7075'];
    return renderIsoCube(t, l, r, px(5, 3, 2, 1, fleck) + px(3, 8, 2, 2, fleck) + px(10, 9, 2, 2, fleck) + px(6, 10, 1, 2, fleck), extraClass);
  }

  // Mineral Blocks
  if (name === 'gold_block') return renderIsoCube('#ffe45c', '#f2bd24', '#c28d0e', '', extraClass);
  if (name === 'iron_block') return renderIsoCube('#f0f4f7', '#d4dce3', '#a6b0ba', '', extraClass);
  if (name === 'diamond_block') return renderIsoCube('#7ffcf2', '#3be0d6', '#1ba39c', '', extraClass);
  if (name === 'emerald_block') return renderIsoCube('#5ef289', '#22c55e', '#14873e', '', extraClass);
  if (name === 'netherite_block') return renderIsoCube('#5e5461', '#453e47', '#2c272e', '', extraClass);
  if (name === 'lapis_block') return renderIsoCube('#3b6de0', '#254eb8', '#183482', '', extraClass);
  if (name === 'redstone_block') return renderIsoCube('#f53b3b', '#c91e1e', '#8f1010', '', extraClass);
  if (name === 'coal_block') return renderIsoCube('#33363d', '#212329', '#131417', '', extraClass);
  if (name === 'quartz_block' || name.includes('quartz')) return renderIsoCube('#f5f2ea', '#e3dfd3', '#c4bfb2', '', extraClass);

  // Check dye prefix (wool, concrete, terracotta, stained_glass, bed, carpet, banner, dye)
  let dyeKey = null;
  for (const k of Object.keys(DYE_COLORS)) {
    if (name.startsWith(`${k}_`)) { dyeKey = k; break; }
  }
  if (dyeKey) {
    const [hi, mid, dark] = DYE_COLORS[dyeKey];
    if (name.endsWith('_bed')) return svgWrap(px(2, 6, 12, 6, mid) + px(2, 6, 4, 4, '#f8fafc') + px(2, 11, 2, 3, '#7d542d') + px(12, 11, 2, 3, '#7d542d'), extraClass);
    if (name.endsWith('_carpet')) return svgWrap(px(2, 9, 12, 4, mid) + px(3, 8, 10, 2, hi), extraClass);
    if (name.endsWith('_banner')) return svgWrap(px(4, 1, 8, 12, mid) + px(5, 2, 6, 10, hi) + px(7, 13, 2, 2, '#7d542d'), extraClass);
    if (name.endsWith('_dye')) return svgWrap(px(5, 4, 6, 8, mid) + px(4, 6, 8, 5, hi) + px(6, 5, 2, 2, '#ffffff66'), extraClass);
    if (name.endsWith('_stained_glass') || name.endsWith('_stained_glass_pane')) return svgWrap(px(2, 2, 12, 12, mid) + px(3, 3, 10, 10, `${hi}66`) + px(4, 4, 3, 2, '#ffffff88'), extraClass);
    return renderIsoCube(hi, mid, dark, '', extraClass);
  }

  // Check wood prefix (planks, log, wood, stem, hyphae, leaves, stairs, slab, fence, door, trapdoor, boat, sign, button, pressure_plate, sapling)
  let woodKey = null;
  for (const k of Object.keys(WOOD_COLORS)) {
    if (name.includes(k)) { woodKey = k; break; }
  }
  if (woodKey) {
    const [hi, mid, dark] = WOOD_COLORS[woodKey];
    if (name.endsWith('_leaves')) return renderIsoCube('#5bb83c', '#44942b', '#2e6b1b', px(4, 7, 2, 2, '#245214') + px(10, 9, 2, 2, '#6ed44a'), extraClass);
    if (name.endsWith('_sapling')) return svgWrap(px(7, 8, 2, 6, '#755029') + px(4, 3, 8, 6, '#52b035') + px(5, 2, 6, 3, '#75d455'), extraClass);
    if (name.endsWith('_door')) return svgWrap(px(4, 1, 8, 14, mid) + px(5, 2, 6, 5, hi) + px(5, 8, 6, 6, dark) + px(10, 8, 1, 2, '#cbd5e1'), extraClass);
    if (name.endsWith('_trapdoor')) return svgWrap(px(2, 4, 12, 8, mid) + px(4, 6, 3, 4, dark) + px(9, 6, 3, 4, dark), extraClass);
    if (name.endsWith('_boat')) return svgWrap(px(2, 7, 12, 4, mid) + px(4, 11, 8, 2, dark) + px(4, 6, 8, 2, hi), extraClass);
    if (name.endsWith('_sign')) return svgWrap(px(2, 3, 12, 7, hi) + px(3, 4, 10, 5, mid) + px(7, 10, 2, 4, dark), extraClass);
    if (name.endsWith('_fence') || name.endsWith('_fence_gate')) return svgWrap(px(3, 3, 3, 11, mid) + px(10, 3, 3, 11, mid) + px(2, 5, 12, 2, hi) + px(2, 9, 12, 2, hi), extraClass);
    if (name.endsWith('_slab')) return svgWrap(px(2, 8, 12, 5, mid) + px(2, 7, 12, 2, hi), extraClass);
    if (name.endsWith('_stairs')) return svgWrap(px(2, 9, 12, 5, dark) + px(5, 6, 9, 5, mid) + px(8, 3, 6, 4, hi), extraClass);
    if (name.endsWith('_button')) return svgWrap(px(5, 6, 6, 4, mid) + px(5, 6, 6, 1, hi), extraClass);
    if (name.endsWith('_pressure_plate')) return svgWrap(px(2, 10, 12, 3, mid) + px(2, 9, 12, 1, hi), extraClass);
    if (name.endsWith('_log') || name.endsWith('_stem')) return renderIsoCube(hi, dark, '#3a2717', px(4, 6, 1, 6, mid) + px(10, 6, 1, 6, dark), extraClass);
    return renderIsoCube(hi, mid, dark, px(2, 8, 12, 1, dark), extraClass);
  }

  // Generic suffixes (glass, bricks, stone variants, rails, minecarts, nuggets, seeds, flowers, corals, music discs, spawn eggs)
  if (name === 'glass' || name === 'glass_pane') return svgWrap(px(2, 2, 12, 12, '#a6d8f5') + px(3, 3, 10, 10, '#e0f4ff44') + px(4, 4, 3, 2, '#ffffffcc') + px(9, 10, 2, 2, '#ffffff99'), extraClass);
  if (name.endsWith('_minecart') || name === 'minecart') return svgWrap(px(2, 6, 12, 6, '#7a828c') + px(3, 7, 10, 4, '#525861') + px(4, 12, 2, 2, '#363a40') + px(10, 12, 2, 2, '#363a40'), extraClass);
  if (name.endsWith('_rail') || name === 'rail') return svgWrap(px(3, 2, 2, 12, '#cbd5e1') + px(11, 2, 2, 12, '#cbd5e1') + px(2, 4, 12, 2, '#9c6b3b') + px(2, 9, 12, 2, '#9c6b3b') + (name.includes('powered') || name.includes('detector') ? px(7, 2, 2, 12, '#ef4444') : ''), extraClass);
  if (name.endsWith('_nugget')) {
    const col = name.includes('gold') ? '#facc15' : '#cfd6de';
    return svgWrap(px(5, 5, 6, 6, col) + px(6, 4, 4, 8, col) + px(6, 5, 2, 2, '#ffffff88'), extraClass);
  }
  if (name.endsWith('_seeds')) return svgWrap(px(4, 5, 2, 2, '#8bc34a') + px(8, 4, 2, 2, '#689f38') + px(10, 8, 2, 2, '#8bc34a') + px(5, 9, 2, 2, '#558b2f') + px(7, 7, 2, 2, '#9ccc65'), extraClass);
  if (name.startsWith('music_disc_')) return svgWrap(px(3, 4, 10, 8, '#1e2026') + px(4, 3, 8, 10, '#2c2f38') + px(6, 6, 4, 4, '#4ade80') + px(7, 7, 2, 2, '#111'), extraClass);
  if (name.endsWith('_door')) return svgWrap(px(4, 1, 8, 14, '#cbd5e1') + px(5, 2, 6, 5, '#e2e8f0') + px(5, 8, 6, 6, '#94a3b8'), extraClass);
  if (name.endsWith('_trapdoor')) return svgWrap(px(2, 4, 12, 8, '#cbd5e1') + px(4, 6, 3, 4, '#64748b') + px(9, 6, 3, 4, '#64748b'), extraClass);
  if (name.endsWith('_button')) return svgWrap(px(5, 6, 6, 4, '#858a8f') + px(5, 6, 6, 1, '#adb3ba'), extraClass);
  if (name.endsWith('_pressure_plate')) {
    const col = name.includes('light') ? '#facc15' : (name.includes('heavy') ? '#dbe1e6' : (name.includes('blackstone') ? '#3b3945' : '#858a8f'));
    return svgWrap(px(2, 10, 12, 3, col) + px(2, 9, 12, 1, '#ffffff44'), extraClass);
  }
  if (name.endsWith('_slab')) return svgWrap(px(2, 8, 12, 5, '#8a8f96') + px(2, 7, 12, 2, '#aeb4bd'), extraClass);
  if (name.endsWith('_stairs')) return svgWrap(px(2, 9, 12, 5, '#6e737a') + px(5, 6, 9, 5, '#8a8f96') + px(8, 3, 6, 4, '#adb3ba'), extraClass);
  if (name.endsWith('_wall')) return svgWrap(px(5, 3, 6, 11, '#8a8f96') + px(2, 5, 12, 8, '#757a80'), extraClass);
  if (name.includes('brick')) {
    const isRed = name.includes('red_nether') || name === 'bricks';
    const isNether = name.includes('nether');
    const isBlack = name.includes('blackstone');
    const [t, l, r] = isBlack ? ['#3b3945', '#2b2933', '#1d1c24'] : (isNether ? ['#5c2832', '#471d26', '#301218'] : (isRed ? ['#b85842', '#994330', '#732e1f'] : ['#9ea3a8', '#858a8f', '#6b7075']));
    return renderIsoCube(t, l, r, px(2, 8, 12, 1, '#1a1a1f44') + px(5, 6, 1, 5, '#1a1a1f44') + px(10, 6, 1, 5, '#1a1a1f44'), extraClass);
  }
  if (name.includes('sandstone')) {
    const isRed = name.includes('red_');
    return renderIsoCube(isRed ? '#d47539' : '#ede0a4', isRed ? '#bd642d' : '#d6c889', isRed ? '#994d1f' : '#b8aa6e', px(2, 8, 12, 1, '#00000022'), extraClass);
  }
  if (name.includes('granite')) return renderIsoCube('#b87d69', '#9c6553', '#7a4d3f', '', extraClass);
  if (name.includes('diorite')) return renderIsoCube('#e6e6e8', '#ccccd1', '#a6a6ad', px(4, 8, 2, 2, '#808088'), extraClass);
  if (name.includes('andesite')) return renderIsoCube('#9e9fa3', '#84868a', '#686a6e', '', extraClass);
  if (name.includes('tulip') || name.includes('poppy') || name.includes('dandelion') || name.includes('orchid') || name.includes('allium') || name.includes('bluet') || name.includes('daisy') || name.includes('cornflower') || name.includes('lily') || name.includes('sunflower') || name.includes('lilac') || name.includes('rose') || name.includes('peony') || name.includes('mushroom') || name.includes('fungus')) {
    const petal =
      name.includes('yellow') || name.includes('dandelion') || name.includes('sunflower') ? '#facc15' :
      name.includes('blue') || name.includes('orchid') || name.includes('cornflower') ? '#38bdf8' :
      name.includes('pink') || name.includes('peony') || name.includes('lilac') || name.includes('allium') ? '#f472b6' :
      name.includes('white') || name.includes('daisy') || name.includes('bluet') || name.includes('lily') ? '#f8fafc' :
      name.includes('orange') ? '#fb923c' :
      name.includes('warped') ? '#2dd4bf' :
      name.includes('brown') ? '#a67c52' : '#ef4444';
    return svgWrap(px(7, 8, 2, 6, '#3f8f29') + px(5, 3, 6, 5, petal) + px(6, 4, 4, 3, '#ffffff55'), extraClass);
  }
  if (name.includes('coral')) {
    const c = name.includes('tube') ? '#3b82f6' : (name.includes('brain') ? '#ec4899' : (name.includes('bubble') ? '#a855f7' : (name.includes('fire') ? '#ef4444' : '#facc15')));
    return name.includes('_block') ? renderIsoCube(c, c, '#00000044', '', extraClass) : svgWrap(px(4, 4, 2, 9, c) + px(7, 3, 2, 10, c) + px(10, 5, 2, 8, c) + px(4, 11, 8, 2, c), extraClass);
  }
  if (name.includes('redstone') || name === 'repeater' || name === 'comparator' || name === 'lever' || name === 'observer' || name.includes('piston') || name === 'dispenser' || name === 'dropper' || name === 'daylight_detector') {
    return renderIsoCube('#94999e', '#757a80', '#5a5e63', px(6, 3, 4, 2, '#ef4444') + px(4, 8, 3, 2, '#dc2626'), extraClass);
  }

  // Deterministic isometric voxel block fallback for any remaining uncommon items
  let hash = 0;
  for (let i = 0; i < name.length; i++) hash = (hash * 31 + name.charCodeAt(i)) >>> 0;
  const hue = hash % 360;
  return renderIsoCube(`hsl(${hue}, 50%, 62%)`, `hsl(${hue}, 50%, 48%)`, `hsl(${hue}, 50%, 35%)`, '', extraClass);
}

export function renderCriterionIcon(advId, criterionId, extraClass = 'aa-icon-svg') {
  if (advId === 'minecraft:husbandry/complete_catalogue') {
    const src = SPRITE_MANIFEST.cats[criterionId];
    if (src) return imgTag(src, extraClass);
    const m = criterionId.match(/cat\/(.+)\.png$/i);
    return renderCatFaceSvg(m ? m[1].toLowerCase() : 'tabby', extraClass);
  }
  if (advId === 'minecraft:adventure/adventuring_time' || advId === 'minecraft:nether/explore_nether') {
    const src = SPRITE_MANIFEST.biomes[criterionId];
    if (src) return imgTag(src, extraClass);
    return renderBiomeLandscapeSvg(stripNs(criterionId), extraClass);
  }
  if (advId === 'minecraft:adventure/kill_all_mobs') {
    const src = SPRITE_MANIFEST.mobs[criterionId];
    if (src) return imgTag(src, extraClass);
    return renderHostileMobSvg(stripNs(criterionId), extraClass);
  }
  if (advId === 'minecraft:husbandry/bred_all_animals') {
    const src = SPRITE_MANIFEST.animals[criterionId];
    if (src) return imgTag(src, extraClass);
    return renderAnimalSvg(stripNs(criterionId), extraClass);
  }
  if (advId === 'minecraft:husbandry/balanced_diet') {
    const src = SPRITE_MANIFEST.food[criterionId];
    if (src) return imgTag(src, extraClass);
    return renderItemIcon(criterionId, extraClass);
  }
  return renderItemIcon(criterionId, extraClass);
}
