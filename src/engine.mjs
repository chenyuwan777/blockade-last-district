export const COLS = 23;
export const ROWS = 15;
export const VERSION = 2;
export const TOWERS = {
  bolt: { name: '连弩', sub: '稳定单体', cost: 45, damage: 21, interval: .72, range: 3.2, color: '#f3c56c', icon: '⤧', desc: '快速射击。适合穿透、击退与破甲构筑。' },
  mortar: { name: '榴火炮', sub: '范围爆破', cost: 75, damage: 33, interval: 1.7, range: 3.8, color: '#f18e62', icon: '✹', desc: '轰击半径 1.15 格内的敌人，擅长清理密集虫群。' },
  frost: { name: '冰棱', sub: '减速控制', cost: 55, damage: 9, interval: .85, range: 2.9, color: '#80d9e0', icon: '❄', desc: '命中降低 48% 移速，持续 1.6 秒。控制不叠加。' },
  alchemist: { name: '炼金釜', sub: '剧毒腐蚀', cost: 80, damage: 13, interval: 1.2, range: 3.1, color: '#a9d56c', icon: '⚗', desc: '毒液叠加最多 5 层，每层每秒 4 点伤害，持续 5 秒；攻击附加短暂腐蚀。' },
  beacon: { name: '星炬', sub: '支援光环', cost: 90, damage: 12, interval: 1.1, range: 3.2, color: '#efda98', icon: '✦', desc: '光弹攻击敌人，3 格内其他防御塔攻速 +12%；多个光环取最高值。' },
  arc: { name: '电弧', sub: '连锁打击', cost: 70, damage: 17, interval: 1.05, range: 2.9, color: '#bba5ef', icon: 'ϟ', desc: '电流在附近 3 个目标间跳跃，每次保留 78% 伤害。' }
};
export const COMMANDERS = {
  warden: { name: '瑟琳', title: '霜林守望者', icon: '❄', color: '#8fd4e3', desc: '用冰封控制战线，为脆弱的核心争取时间。', passive: '所有防御塔施加的减速持续时间 +35%。', skillName: '凛冬结界', skillDesc: '目标区域敌人冻结 2 秒，并留下持续 6 秒的减速结界；Boss 冻结缩短。', cooldown: 24, radius: 2.2 },
  pyromancer: { name: '阿什', title: '余烬术士', icon: '♨', color: '#f2a075', desc: '爆发与持续灼烧，将拥挤的道路变成火海。', passive: '灼烧和毒素的持续伤害 +30%。', skillName: '陨火天降', skillDesc: '目标区域造成 110 点真实伤害，留下持续 5 秒、每秒 18 点伤害的火场。', cooldown: 28, radius: 2.1 },
  engineer: { name: '布拉姆', title: '锈金工程师', icon: '⚙', color: '#e8c17c', desc: '用更强的经济快速升级，在关键时刻重新启动防线。', passive: '初始废料 +45，普通升级费用降低 20%。', skillName: '磁暴脉冲', skillDesc: '目标区域敌人失去全部护盾并眩晕 2 秒，范围内防御塔立即就绪并解除干扰。', cooldown: 26, radius: 2.5 }
};
export const BIOMES = {
  forest: { name: '翡翠林海', en: 'EMERALD WILDS', icon: '❧', color: '#91b96d', desc: '古树守护着失落工坊，晨雾中藏着虫群。', rule: '生命之泉：每守过 3 波，核心恢复 1 点完整度。' },
  desert: { name: '赤铜荒原', en: 'COPPER BADLANDS', icon: '☀', color: '#dba375', desc: '古代铸造厂的废墟，被灼热风沙掩埋。', rule: '灼热季风：持续伤害 +40%，所有敌人移速 +10%。' },
  tundra: { name: '永霜边境', en: 'FROSTBOUND REACH', icon: '❄', color: '#9cbfdd', desc: '被冰雪封存的天文工坊，仍点亮最后一盏星炬。', rule: '极寒：敌人移速 −10%，防御塔攻击间隔 +10%。' }
};
export const DIFFICULTIES = {
  story: { name: '旅人', desc: '敌人生命 80% · 初始废料 +30 · 核心 25', hp: .8, gold: 30, health: 25 },
  standard: { name: '远征', desc: '标准敌人 · 核心 20 · 完整战略挑战', hp: 1, gold: 0, health: 20 },
  veteran: { name: '灾厄', desc: '敌人生命 135% · 核心 15 · 精英敌人更早登场', hp: 1.35, gold: 0, health: 15 }
};
export const SPECIALIZATIONS = {
  bolt: [
    { id: 'deadeye', name: '鹰眼猎手', icon: '⌖', cost: 80, desc: '射程 +1.4，伤害 ×2.2，攻击间隔 ×1.5；子弹自动贯穿。' },
    { id: 'volley', name: '风暴连弩', icon: '⤧', cost: 80, desc: '每次攻击同时射向 3 个目标，单发伤害为原来的 65%。' }
  ],
  mortar: [
    { id: 'napalm', name: '焚城熔炉', icon: '♨', cost: 90, desc: '炮弹留下 4 秒火场，每秒造成 12 点持续伤害。' },
    { id: 'siege', name: '破城重炮', icon: '✹', cost: 90, desc: '伤害 ×2.1，无视护甲；爆炸半径降为 0.65 格，射速降低。' }
  ],
  frost: [
    { id: 'glacier', name: '永冻方尖碑', icon: '❄', cost: 75, desc: '射程 +0.4；每第三次命中冻结敌人 1.2 秒，Boss 效果缩短。' },
    { id: 'rime', name: '裂晶棱塔', icon: '◇', cost: 75, desc: '命中附加 3 秒脆弱，使目标受到的所有伤害提高 25%。' }
  ],
  arc: [
    { id: 'tempest', name: '雷暴尖塔', icon: 'ϟ', cost: 90, desc: '基础电流可命中 6 个目标，弹射衰减减轻至每跳 88%。' },
    { id: 'capacitor', name: '震荡电容', icon: '◎', cost: 90, desc: '每第四次攻击释放电磁震荡，伤害附近敌人并短暂眩晕。' }
  ],
  alchemist: [
    { id: 'plague', name: '瘟疫温室', icon: '⚗', cost: 85, desc: '每次命中叠加 2 层毒素，目标死亡时将毒素传给附近敌人。' },
    { id: 'solvent', name: '蚀甲实验室', icon: '◈', cost: 85, desc: '腐蚀持续 5 秒并清除目标护甲；每次命中额外溶解 25 护盾。' }
  ],
  beacon: [
    { id: 'warbanner', name: '黎明战旗', icon: '⚑', cost: 95, desc: '3.8 格内其他防御塔攻速 +28%、伤害 +12%。光环不叠加。' },
    { id: 'dynamo', name: '星核反应堆', icon: '✦', cost: 95, desc: '每波额外生产 8 废料；拥有至少一座时，统领技能冷却速度 +25%。' }
  ]
};
export const RELICS = {
  longshot: { name: '游猎者之眼', icon: '⌖', color: '#d7c594', desc: '所有防御塔射程 +0.5；距离超过 3 格的直接命中伤害 +20%。' },
  embers: { name: '凤凰余烬', icon: '♨', color: '#e8a47c', desc: '灼烧中的敌人死亡时爆炸，对 1.2 格内敌人造成 28 点真实伤害。' },
  permafrost: { name: '冬神指骨', icon: '❄', color: '#99cedd', desc: '所有减速持续时间额外 +60%；冻结目标受到的直接伤害 +20%。' },
  ledger: { name: '锈金账簿', icon: '◈', color: '#dfc07b', desc: '每波结束按现有废料获得 8% 利息，单波最多 24 废料。' },
  heart: { name: '古树之心', icon: '❧', color: '#b5d58e', desc: '每波结束恢复 2 点核心完整度。无法超过上限。' },
  conductor: { name: '风暴王冠', icon: 'ϟ', color: '#baa5ec', desc: '所有防御塔每第四次攻击额外弹射 2 个目标。' },
  siegecraft: { name: '围城法典', icon: '⚒', color: '#d0ac87', desc: '攻击目标附近至少有 4 名敌人时，直接伤害 +30%。' },
  bloodpact: { name: '赤月契约', icon: '☾', color: '#db8c8f', desc: '全塔伤害 +25%；每波结算损失 1 点核心完整度，最低保留 1 点。' },
  hourglass: { name: '回响沙漏', icon: '⌛', color: '#c7c7a0', desc: '统领技能冷却速度 +35%，应急超载冷却从 24 秒降为 18 秒。' }
};
export const MODULES = {
  pierce: { name: '贯穿箭芯', icon: '⇥', color: '#f3c56c', desc: '射线延伸 2 格，额外穿透最多 3 个敌人，造成 65% 伤害。', tag: '穿透' },
  push: { name: '斥力线圈', icon: '◎', color: '#a5d6ba', desc: '主目标后退 0.65 格；同一敌人每 2 秒最多被击退一次。', tag: '位移' },
  shatter: { name: '碎甲棱镜', icon: '◇', color: '#80d9e0', desc: '所有命中无视护甲；对减速目标额外造成 35% 伤害。', tag: '破甲' },
  burn: { name: '余烬引信', icon: '♨', color: '#f18e62', desc: '命中附加每秒 7 点灼烧，持续 3 秒；重复命中刷新持续时间。', tag: '持续' },
  chain: { name: '导流触点', icon: 'ϟ', color: '#bba5ef', desc: '额外弹射 2 个目标。电弧塔装配后最多命中 5 个目标。', tag: '连锁' },
  scope: { name: '远望镜', icon: '⊕', color: '#e9d6b4', desc: '射程增加 0.9 格。适合覆盖长直道与分叉。', tag: '射程' },
  rapid: { name: '超频齿轮', icon: '⚙', color: '#f3c56c', desc: '攻击速度提高 35%，单次伤害降低 10%。', tag: '攻速' },
  bounty: { name: '回收磁环', icon: '◈', color: '#a5d6ba', desc: '每次击杀额外回收 2 废料。', tag: '经济' }
};
export const TERRAINS = {
  gorge: { name: '回声峡谷', en: 'ECHO CANYON', color: '#e8b575', icon: '⛰', benefit: '该区防御塔伤害 +20%', risk: '只能在道路邻近的高台建造', text: '把长直道变成射击走廊，让贯穿与远程火力发挥作用。' },
  mine: { name: '锈金矿场', en: 'RUSTVEIN MINES', color: '#f39b6d', icon: '◈', benefit: '每波结算额外 +12 废料', risk: '新增一个入口；每波敌人数 +15%', text: '更多资源，也要守住更多方向。适合范围火力与经济流。' },
  bog: { name: '荧光湿地', en: 'LUMEN MARSH', color: '#87d4c4', icon: '≈', benefit: '该区道路上的敌人移速 −25%', risk: '每波结算收益 −6 废料', text: '用时间换取火力。持续伤害与控制组合能在这里充分生效。' }
};
export const ENEMIES = {
  raider: { name: '林地掠夺者', hp: 38, speed: 1.15, armor: 0, gold: 3, leak: 1, color: '#d7b092', radius: .18 },
  runner: { name: '疾奔狼', hp: 27, speed: 1.95, armor: 0, gold: 3, leak: 1, color: '#e8cb83', radius: .15 },
  armor: { name: '铁甲虫', hp: 105, speed: .77, armor: 9, gold: 6, leak: 2, color: '#a4b0bd', radius: .24 },
  shield: { name: '护盾卫', hp: 75, shield: 42, speed: .95, armor: 2, gold: 5, leak: 2, color: '#82cbd8', radius: .22 },
  brood: { name: '裂殖体', hp: 94, speed: .9, armor: 1, gold: 5, leak: 2, color: '#c5a6d8', radius: .25 },
  healer: { name: '林地祭司', hp: 65, speed: 1.05, armor: 0, gold: 6, leak: 2, color: '#a5d6ba', radius: .19 },
  sentinel: { name: '符文守卫', hp: 140, speed: .82, armor: 2, resistance: .55, gold: 7, leak: 2, color: '#ba93dd', radius: .25 },
  berserker: { name: '狂怒战兽', hp: 130, speed: .95, armor: 3, gold: 7, leak: 2, color: '#e79578', radius: .25 },
  boss: { name: '裂地巨像', hp: 1450, shield: 150, speed: .48, armor: 12, gold: 60, leak: 20, color: '#ed9575', radius: .46 }
};
const WAVE_TYPES = [
  ['raider'], ['raider', 'runner'], ['raider', 'armor'],
  ['runner', 'raider', 'shield'], ['armor', 'raider', 'runner'], ['brood', 'raider', 'shield'],
  ['runner', 'healer', 'sentinel'], ['armor', 'shield', 'berserker'], ['brood', 'healer', 'sentinel'],
  ['runner', 'berserker', 'brood'], ['armor', 'sentinel', 'brood'], ['boss', 'armor', 'runner', 'healer']
];
const clamp = (n, a, b) => Math.max(a, Math.min(b, n));
const distance = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);

export function createGame(seed = Math.floor(Math.random() * 999999), options = {}) {
  const commander = COMMANDERS[options.commander] ? options.commander : 'warden';
  const biome = BIOMES[options.biome] ? options.biome : 'forest';
  const difficulty = DIFFICULTIES[options.difficulty] ? options.difficulty : 'standard';
  const g = {
    version: VERSION, seed, rng: seed >>> 0 || 1, phase: 'expand', wave: 0, stage: 0,
    gold: 185 + DIFFICULTIES[difficulty].gold + (commander === 'engineer' ? 45 : 0), health: DIFFICULTIES[difficulty].health, maxHealth: DIFFICULTIES[difficulty].health, frontier: 17,
    commander, biome, difficulty, relics: [], relicOffers: [], skillCooldown: 0, zones: [], skillDamage: 0,
    cells: Array.from({ length: COLS * ROWS }, (_, i) => ({ x: i % COLS, y: Math.floor(i / COLS), terrain: 'forest', unlocked: i % COLS >= 17, road: false, buildable: true })),
    routes: [Array.from({ length: 5 }, (_, i) => ({ x: 17 + i, y: 7 }))],
    towers: [], enemies: [], effects: [], pending: [], inventory: ['scope'], offers: [],
    time: 0, spawnTimer: 0, id: 0, mines: 0, bogs: 0, rerolls: 2, overload: 0, overloadCooldown: 0,
    kills: 0, totalDamage: 0, escaped: {}, waveKills: 0, waveLeaks: 0, lastReport: null, damageByType: {},
    bossWarning: null, notice: '', log: ['远征准备就绪。选择第一片地形。']
  };
  markRoads(g);
  return g;
}
export function random(g) { g.rng = (Math.imul(1664525, g.rng) + 1013904223) >>> 0; return g.rng / 4294967296; }
export function cellAt(g, x, y) { return g.cells[y * COLS + x]; }
function markRoads(g) { for (const route of g.routes) for (const p of route) cellAt(g, p.x, p.y).road = true; }
function message(g, text) { g.notice = text; g.log.unshift(text); g.log = g.log.slice(0, 5); }
function prependPath(startX, end, viaY) {
  const p = [{ x: startX, y: viaY }];
  let x = startX, y = viaY;
  while (x < end.x - 1) p.push({ x: ++x, y });
  while (y !== end.y) p.push({ x, y: y += Math.sign(end.y - y) });
  p.push({ ...end });
  return p.slice(0, -1);
}
export function expand(g, terrain) {
  if (g.phase !== 'expand' || !TERRAINS[terrain] || g.stage >= 4) return false;
  const oldX = g.frontier, newX = oldX - 4;
  const mainOld = g.routes[0][0];
  const shift = random(g) < .5 ? -2 : 2;
  const mainY = terrain === 'gorge' ? mainOld.y : clamp(mainOld.y + shift, 4, 10);
  const prior = g.routes.map(route => route.map(p => ({ ...p })));
  g.routes = g.routes.map((route, i) => [...prependPath(newX, route[0], i === 0 ? mainY : route[0].y), ...route]);
  if (terrain === 'mine') {
    const occupied = new Set(g.routes.map(r => r[0].y));
    const y = [mainY + 3, mainY - 3, 2, 12, 1, 13, 3, 11].find(v => v >= 1 && v <= 13 && !occupied.has(v));
    if (y !== undefined) g.routes.push([...prependPath(newX, mainOld, y), ...prior[0]]);
    g.mines++;
  }
  if (terrain === 'bog') g.bogs++;
  for (const cell of g.cells) {
    if (cell.x >= newX && cell.x < oldX) {
      cell.unlocked = true; cell.terrain = terrain;
      cell.buildable = cell.y >= 1 && cell.y <= 13;
    }
  }
  markRoads(g);
  if (terrain === 'gorge') {
    for (const c of g.cells.filter(c => c.x >= newX && c.x < oldX)) {
      c.buildable = c.y >= 1 && c.y <= 13 && g.cells.some(p => p.road && Math.hypot(p.x - c.x, p.y - c.y) <= 2.2);
    }
  }
  g.frontier = newX; g.stage++; g.phase = 'build';
  message(g, `${TERRAINS[terrain].name}已接入。侦察下一波，布置你的防线。`);
  return true;
}
export function canBuild(g, x, y) {
  if (x < 0 || y < 0 || x >= COLS || y >= ROWS) return false;
  const c = cellAt(g, x, y);
  return g.phase === 'build' && c.unlocked && c.buildable && !c.road && !g.towers.some(t => t.x === x && t.y === y) && !(x >= 20 && Math.abs(y - 7) <= 1);
}
export function build(g, type, x, y) {
  if (!TOWERS[type] || g.gold < TOWERS[type].cost || !canBuild(g, x, y)) return null;
  const t = { id: ++g.id, type, x, y, level: 1, modules: [], specialization: null, shots: 0, cooldown: 0, damage: 0, kills: 0, spent: TOWERS[type].cost, angle: -Math.PI / 2, disabled: 0, priority: 'first' };
  g.gold -= t.spent; g.towers.push(t); message(g, `${TOWERS[type].name}已部署。`); return t;
}
export function moveTower(g, id, x, y) {
  const t = g.towers.find(t => t.id === id);
  if (!t || !canBuild(g, x, y)) return false;
  t.x = x; t.y = y; return true;
}
export function upgradeCost(g, t) { return t ? Math.round(35 * t.level * (g.commander === 'engineer' ? .8 : 1)) : Infinity; }
export function upgrade(g, id) {
  const t = g.towers.find(t => t.id === id), cost = upgradeCost(g, t);
  if (g.phase !== 'build' || !t || t.level >= 3 || g.gold < cost) return false;
  g.gold -= cost; t.spent += cost; t.level++; return true;
}
export function chooseSpecialization(g, id, key) {
  const t = g.towers.find(t => t.id === id), spec = t && SPECIALIZATIONS[t.type]?.find(s => s.id === key);
  if (g.phase !== 'build' || !t || t.level < 2 || t.specialization || !spec || g.gold < spec.cost) return false;
  g.gold -= spec.cost; t.spent += spec.cost; t.specialization = key;
  message(g, `${TOWERS[t.type].name}已进阶为「${spec.name}」。`); return true;
}
export function sell(g, id) {
  const t = g.towers.find(t => t.id === id);
  if (g.phase !== 'build' || !t) return false;
  g.gold += Math.floor(t.spent * .8); g.inventory.push(...t.modules);
  g.towers = g.towers.filter(t => t.id !== id); return true;
}
export function equip(g, id, module, remove = false) {
  const t = g.towers.find(t => t.id === id);
  if (g.phase !== 'build' || !t) return false;
  if (remove) {
    const index = t.modules.indexOf(module);
    if (index < 0) return false;
    t.modules.splice(index, 1); g.inventory.push(module); return true;
  }
  const index = g.inventory.indexOf(module);
  if (index < 0 || t.modules.includes(module) || t.modules.length >= 2) return false;
  g.inventory.splice(index, 1); t.modules.push(module); return true;
}
export function towerStats(g, t) {
  const base = TOWERS[t.type], mods = t.modules, spec = t.specialization;
  const terrainBonus = cellAt(g, t.x, t.y).terrain === 'gorge' ? 1.2 : 1;
  const beacons = g.towers.filter(b => b.type === 'beacon' && b.id !== t.id && b.disabled <= 0 && distance(b, t) <= (b.specialization === 'warbanner' ? 3.8 : 3));
  const banner = beacons.some(b => b.specialization === 'warbanner');
  return {
    damage: base.damage * (1 + (t.level - 1) * .4) * terrainBonus * (mods.includes('rapid') ? .9 : 1) * (spec === 'deadeye' ? 2.2 : spec === 'volley' ? .65 : spec === 'siege' ? 2.1 : 1) * (banner ? 1.12 : 1) * (g.relics.includes('bloodpact') ? 1.25 : 1),
    interval: base.interval / (mods.includes('rapid') ? 1.35 : 1) / (g.overload > 0 ? 1.6 : 1) / (beacons.length ? banner ? 1.28 : 1.12 : 1) * (spec === 'deadeye' ? 1.5 : spec === 'siege' ? 1.3 : 1) * (g.biome === 'tundra' ? 1.1 : 1),
    range: base.range + (t.level - 1) * .15 + (mods.includes('scope') ? .9 : 0) + (spec === 'deadeye' ? 1.4 : spec === 'glacier' ? .4 : 0) + (g.relics.includes('longshot') ? .5 : 0)
  };
}
export function waveInfo(g, number = g.wave + 1) {
  const n = clamp(number, 1, 12), types = [...WAVE_TYPES[n - 1]];
  if (g.difficulty === 'veteran' && n >= 4 && n < 7) types.push(n % 2 ? 'sentinel' : 'berserker');
  return { number: n, types, count: Math.round((7 + n * 2) * (1 + .15 * g.mines)), reward: 30 + n * 2 + g.mines * 12 - g.bogs * 6 + g.towers.filter(t => t.specialization === 'dynamo').length * 8,
    tip: n === 12 ? `巨像会在 65% / 30% 生命时${g.biome === 'forest' ? '召唤援军' : g.biome === 'desert' ? '狂暴加速' : '重建护盾'}；蓄力干扰可用应急超载抵消。` : types.includes('sentinel') ? '符文守卫减免 55% 魔法伤害。连弩、火炮和炼金毒素能应对；狂怒战兽半血后加速。' : types.includes('berserker') ? '狂怒战兽生命低于一半时移速 +65%。用冰棱控制或集中爆发。' : types.includes('armor') ? '铁甲虫会削减单次伤害。高伤害火炮或碎甲棱镜更有效。' : types.includes('healer') ? '修复蜂会治疗附近敌人。选中塔，将索敌切换为「最强」。' : types.includes('brood') ? '裂殖体被击败后分裂为两只疾奔狼。准备范围火力。' : types.includes('runner') ? '疾奔狼速度很快。冰棱与湿地能争取攻击时间。' : '建立交叉火力，尽量让道路处于多个防御塔的射程中。' };
}
export function startWave(g) {
  if (g.phase !== 'build' || g.wave >= 12) return false;
  const info = waveInfo(g);
  g.wave++; g.phase = 'combat'; g.waveKills = 0; g.waveLeaks = 0; g.spawnTimer = .6;
  g.overloadCooldown = 0; g.bossWarning = null;
  g.pending = Array.from({ length: info.count }, (_, i) => {
    let type = info.types[i % info.types.length];
    if (g.wave === 12) type = i === Math.floor(info.count * .45) ? 'boss' : info.types[1 + i % (info.types.length - 1)];
    return { type, route: Math.floor(random(g) * g.routes.length) };
  });
  message(g, `第 ${g.wave} 波开始。${info.tip}`); return true;
}
export function overload(g) {
  if (g.phase !== 'combat' || g.overloadCooldown > 0) return false;
  g.overload = 5; g.overloadCooldown = g.relics.includes('hourglass') ? 18 : 24;
  for (const t of g.towers) t.disabled = 0;
  g.bossWarning = null;
  g.effects.push({ kind: 'overload', x: 21, y: 7, life: 1, maxLife: 1 });
  message(g, '应急超载：全塔攻速 +60%，免疫干扰 5 秒。'); return true;
}
export function castSkill(g, x, y) {
  if (g.phase !== 'combat' || g.skillCooldown > 0 || !Number.isFinite(x) || !Number.isFinite(y) || x < 0 || x >= COLS || y < 0 || y >= ROWS || !cellAt(g, Math.floor(x), Math.floor(y)).unlocked) return false;
  const def = COMMANDERS[g.commander], point = { x, y };
  g.skillCooldown = def.cooldown;
  g.effects.push({ kind: 'skill', x, y, radius: def.radius, color: def.color, life: 1, maxLife: 1 });
  for (const e of [...g.enemies]) {
    if (e.hp <= 0 || distance(e, point) > def.radius) continue;
    if (g.commander === 'pyromancer') hurt(g, e, 110, null, true);
    else if (g.commander === 'warden') { e.stun = e.type === 'boss' ? .65 : 2; e.slow = 6; }
    else { e.shield = 0; e.stun = e.type === 'boss' ? .65 : 2; }
  }
  if (g.commander === 'pyromancer') g.zones.push({ kind: 'fire', x, y, radius: def.radius, life: 5, damage: 18, owner: null });
  if (g.commander === 'warden') g.zones.push({ kind: 'frost', x, y, radius: def.radius, life: 6, damage: 0, owner: null });
  if (g.commander === 'engineer') for (const t of g.towers) if (distance(t, point) <= def.radius) { t.cooldown = 0; t.disabled = 0; }
  message(g, `${def.name}施放了「${def.skillName}」。`); return true;
}
export function routeLength(route) { return route.length - 1; }
export function positionAt(route, progress) {
  const i = clamp(Math.floor(progress), 0, route.length - 1), next = route[Math.min(i + 1, route.length - 1)];
  const t = clamp(progress - i, 0, 1);
  return { x: route[i].x + (next.x - route[i].x) * t, y: route[i].y + (next.y - route[i].y) * t };
}
function spawn(g, type, route, progress = 0, child = false) {
  const def = ENEMIES[type], scale = (1 + Math.max(0, g.wave - 1) * .13) * DIFFICULTIES[g.difficulty].hp;
  const e = { id: ++g.id, type, route, progress, hp: def.hp * scale * (child ? .65 : 1), maxHp: def.hp * scale * (child ? .65 : 1), shield: (def.shield || 0) * scale,
    slow: 0, stun: 0, vulnerable: 0, poison: 0, poisonStacks: 0, poisonOwner: null, corrosion: 0, burn: 0, burnOwner: null, pushImmune: 0, healTimer: 1.5, bossTimer: 7, bossPhase: 0, hit: 0, ...positionAt(g.routes[route], progress) };
  g.enemies.push(e); return e;
}
function hurt(g, e, amount, tower, dot = false) {
  if (e.hp <= 0) return;
  const mods = tower?.modules || [], spec = tower?.specialization;
  const armored = e.corrosion > 0 ? 0 : ENEMIES[e.type].armor;
  const magic = tower && ['arc', 'frost', 'beacon'].includes(tower.type);
  let dmg = dot ? amount : Math.max(amount * .15, amount - (mods.includes('shatter') || spec === 'siege' ? 0 : armored));
  if (!dot && magic) dmg *= 1 - (ENEMIES[e.type].resistance || 0);
  if (!dot && mods.includes('shatter') && e.slow > 0) dmg *= 1.35;
  if (!dot && g.relics.includes('longshot') && tower && distance(tower, e) > 3) dmg *= 1.2;
  if (!dot && g.relics.includes('permafrost') && e.stun > 0) dmg *= 1.2;
  if (!dot && g.relics.includes('siegecraft') && g.enemies.filter(other => other.hp > 0 && distance(other, e) < 1.5).length >= 4) dmg *= 1.3;
  if (e.vulnerable > 0) dmg *= 1.25;
  const actual = Math.min(e.hp + e.shield, dmg);
  const absorbed = Math.min(e.shield, dmg); e.shield -= absorbed; e.hp -= dmg - absorbed;
  g.totalDamage += actual;
  if (tower) { tower.damage += actual; g.damageByType[tower.type] = (g.damageByType[tower.type] || 0) + actual; }
  else g.skillDamage += actual;
  e.hit = .12;
  if (!dot) {
    if (tower?.type === 'frost') {
      e.slow = 1.6 * (g.commander === 'warden' ? 1.35 : 1) * (g.relics.includes('permafrost') ? 1.6 : 1);
      if (spec === 'rime') e.vulnerable = 3;
      if (spec === 'glacier' && tower.shots % 3 === 0) e.stun = e.type === 'boss' ? .35 : 1.2;
    }
    if (tower?.type === 'alchemist') {
      e.poison = 5; e.poisonStacks = Math.min(5, e.poisonStacks + (spec === 'plague' ? 2 : 1)); e.poisonOwner = tower.id;
      e.corrosion = spec === 'solvent' ? 5 : 1;
      if (spec === 'solvent') e.shield = Math.max(0, e.shield - 25);
    }
    if (mods.includes('burn')) { e.burn = 3; e.burnOwner = tower.id; }
  }
  if (e.hp <= 0) {
    g.kills++; g.waveKills++; g.gold += ENEMIES[e.type].gold + (mods.includes('bounty') ? 2 : 0);
    if (tower) tower.kills++;
    g.effects.push({ kind: 'death', x: e.x, y: e.y, color: ENEMIES[e.type].color, life: .5, maxLife: .5 });
    if (e.type === 'brood') { spawn(g, 'runner', e.route, e.progress, true); spawn(g, 'runner', e.route, Math.max(0, e.progress - .3), true); }
    if (spec === 'plague' && e.poison > 0) {
      for (const other of g.enemies) if (other.hp > 0 && distance(other, e) < 1.5) { other.poison = Math.max(other.poison, 4); other.poisonStacks = Math.min(5, other.poisonStacks + e.poisonStacks); other.poisonOwner = tower.id; }
    }
    if (e.burn > 0 && g.relics.includes('embers')) {
      g.effects.push({ kind: 'blast', x: e.x, y: e.y, life: .45, maxLife: .45, color: '#ef996d' });
      for (const other of [...g.enemies]) if (other.hp > 0 && distance(other, e) < 1.2) hurt(g, other, 28, tower, true);
    }
  }
}
function attack(g, t, target, stats) {
  const mods = t.modules, spec = t.specialization, origin = { x: t.x, y: t.y };
  t.shots++;
  t.angle = Math.atan2(target.y - t.y, target.x - t.x);
  g.effects.push({ kind: t.type === 'arc' ? 'arc' : 'shot', x: t.x, y: t.y, tx: target.x, ty: target.y, color: TOWERS[t.type].color, life: .18, maxLife: .18 });
  hurt(g, target, stats.damage, t);
  const hit = new Set([target.id]);
  if (t.type === 'mortar') {
    g.effects.push({ kind: 'blast', x: target.x, y: target.y, life: .4, maxLife: .4, color: TOWERS.mortar.color });
    for (const e of [...g.enemies]) if (e.hp > 0 && !hit.has(e.id) && distance(e, target) <= (spec === 'siege' ? .65 : 1.15)) { hurt(g, e, stats.damage * .8, t); hit.add(e.id); }
  }
  if (spec === 'napalm') {
    if (g.zones.filter(z => z.owner === t.id).length < 6) g.zones.push({ kind: 'fire', x: target.x, y: target.y, radius: 1.2, life: 4, damage: 12, owner: t.id });
  }
  if (spec === 'volley') {
    const others = g.enemies.filter(e => e.hp > 0 && !hit.has(e.id) && distance(e, t) <= stats.range).sort((a, b) => distance(a, target) - distance(b, target)).slice(0, 2);
    for (const e of others) { hurt(g, e, stats.damage, t); hit.add(e.id); g.effects.push({ kind: 'shot', x: t.x, y: t.y, tx: e.x, ty: e.y, color: TOWERS.bolt.color, life: .18, maxLife: .18 }); }
  }
  if (spec === 'capacitor' && t.shots % 4 === 0) {
    for (const e of g.enemies) if (e.hp > 0 && distance(e, target) <= 1.8) { hurt(g, e, 25, t); e.stun = e.type === 'boss' ? .15 : .65; }
    g.effects.push({ kind: 'blast', x: target.x, y: target.y, life: .4, maxLife: .4, color: '#bca8f0' });
  }
  if (mods.includes('pierce') || spec === 'deadeye') {
    const dx = Math.cos(t.angle), dy = Math.sin(t.angle), length = distance(origin, target) + 2;
    const hits = g.enemies.filter(e => e.hp > 0 && !hit.has(e.id)).map(e => ({ e, along: (e.x - t.x) * dx + (e.y - t.y) * dy, across: Math.abs((e.x - t.x) * dy - (e.y - t.y) * dx) })).filter(v => v.along > 0 && v.along <= length && v.across < .38).sort((a, b) => a.along - b.along).slice(0, 3);
    for (const { e } of hits) { hurt(g, e, stats.damage * .65, t); hit.add(e.id); }
    g.effects.push({ kind: 'shot', x: t.x, y: t.y, tx: t.x + dx * length, ty: t.y + dy * length, color: '#f3c56c', life: .22, maxLife: .22 });
  }
  const jumps = (t.type === 'arc' ? spec === 'tempest' ? 5 : 2 : 0) + (mods.includes('chain') ? 2 : 0) + (g.relics.includes('conductor') && t.shots % 4 === 0 ? 2 : 0);
  let previous = target;
  for (let i = 0; i < jumps; i++) {
    const next = g.enemies.filter(e => e.hp > 0 && !hit.has(e.id) && distance(e, previous) <= 2.3).sort((a, b) => distance(a, previous) - distance(b, previous))[0];
    if (!next) break;
    g.effects.push({ kind: 'arc', x: previous.x, y: previous.y, tx: next.x, ty: next.y, color: '#c0acef', life: .22, maxLife: .22 });
    hurt(g, next, stats.damage * Math.pow(spec === 'tempest' ? .88 : .78, i + 1), t); hit.add(next.id); previous = next;
  }
  if (mods.includes('push') && target.hp > 0 && target.pushImmune <= 0 && target.type !== 'boss') {
    target.progress = Math.max(0, target.progress - .65); target.pushImmune = 2;
    Object.assign(target, positionAt(g.routes[target.route], target.progress));
  }
}
export function rollOffers(g) {
  const pool = Object.keys(MODULES); g.offers = [];
  for (let i = 0; i < 3; i++) g.offers.push(pool.splice(Math.floor(random(g) * pool.length), 1)[0]);
}
export function reroll(g) {
  if (g.phase !== 'reward' || g.rerolls <= 0) return false;
  g.rerolls--; rollOffers(g); return true;
}
export function chooseReward(g, module) {
  if (g.phase !== 'reward' || (!g.offers.includes(module) && module !== 'salvage')) return false;
  if (module === 'salvage') g.gold += 25; else g.inventory.push(module);
  g.offers = []; g.phase = g.wave > 0 && g.wave % 3 === 0 && g.stage < 4 ? 'relic' : 'build';
  if (g.phase === 'relic') {
    const pool = Object.keys(RELICS).filter(key => !g.relics.includes(key)); g.relicOffers = [];
    while (g.relicOffers.length < 3 && pool.length) g.relicOffers.push(pool.splice(Math.floor(random(g) * pool.length), 1)[0]);
  }
  message(g, module === 'salvage' ? '回收奖励：+25 废料。' : `获得「${MODULES[module].name}」。选中防御塔即可安装。`);
  return true;
}
export function chooseRelic(g, id) {
  if (g.phase !== 'relic' || !g.relicOffers.includes(id) || g.relics.includes(id)) return false;
  g.relics.push(id); g.relicOffers = []; g.phase = 'expand';
  message(g, `发现遗物「${RELICS[id].name}」。效果持续整场远征。`); return true;
}
function finishWave(g) {
  const info = waveInfo(g, g.wave);
  const interest = g.relics.includes('ledger') ? Math.min(24, Math.floor(g.gold * .08)) : 0;
  g.gold += info.reward + interest;
  if (g.relics.includes('bloodpact')) g.health = Math.max(1, g.health - 1);
  g.health = Math.min(g.maxHealth, g.health + (g.relics.includes('heart') ? 2 : 0) + (g.biome === 'forest' && g.wave % 3 === 0 ? 1 : 0));
  g.lastReport = { wave: g.wave, kills: g.waveKills, leaks: g.waveLeaks, reward: info.reward + interest };
  g.overload = 0; g.bossWarning = null; g.effects = []; g.zones = [];
  if (g.wave >= 12) { g.phase = 'won'; message(g, '裂地巨像已击败。工坊的火种保住了。'); }
  else { g.phase = 'reward'; rollOffers(g); message(g, `第 ${g.wave} 波守住了。选择一个新模块。`); }
}
export function step(g, dt) {
  if (g.phase !== 'combat') return;
  dt = clamp(dt, 0, .05); g.time += dt;
  g.skillCooldown = Math.max(0, g.skillCooldown - dt * (1 + (g.relics.includes('hourglass') ? .35 : 0) + (g.towers.some(t => t.specialization === 'dynamo') ? .25 : 0)));
  g.overload = Math.max(0, g.overload - dt); g.overloadCooldown = Math.max(0, g.overloadCooldown - dt);
  for (const fx of g.effects) fx.life -= dt;
  g.effects = g.effects.filter(f => f.life > 0);
  g.spawnTimer -= dt;
  if (g.pending.length && g.spawnTimer <= 0) {
    const next = g.pending.shift(); spawn(g, next.type, next.route);
    g.spawnTimer = Math.max(.32, .8 - g.wave * .028);
  }
  const dotFactor = (g.commander === 'pyromancer' ? 1.3 : 1) * (g.biome === 'desert' ? 1.4 : 1);
  for (const zone of g.zones) {
    zone.life -= dt;
    for (const e of [...g.enemies]) if (e.hp > 0 && distance(e, zone) <= zone.radius) {
      if (zone.kind === 'frost') e.slow = Math.max(e.slow, .3);
      else hurt(g, e, zone.damage * dt * dotFactor, g.towers.find(t => t.id === zone.owner), true);
    }
  }
  g.zones = g.zones.filter(z => z.life > 0);
  for (const e of [...g.enemies]) {
    if (e.hp <= 0) continue;
    e.stun = Math.max(0, e.stun - dt); e.vulnerable = Math.max(0, e.vulnerable - dt); e.corrosion = Math.max(0, e.corrosion - dt);
    if (e.poison > 0) { e.poison -= dt; hurt(g, e, 4 * e.poisonStacks * dt * dotFactor, g.towers.find(t => t.id === e.poisonOwner), true); if (e.hp <= 0) continue; } else e.poisonStacks = 0;
    e.slow = Math.max(0, e.slow - dt); e.pushImmune = Math.max(0, e.pushImmune - dt); e.hit = Math.max(0, e.hit - dt);
    if (e.burn > 0) { e.burn -= dt; hurt(g, e, 7 * dt * dotFactor, g.towers.find(t => t.id === e.burnOwner), true); if (e.hp <= 0) continue; }
    if (e.type === 'healer' && (e.healTimer -= dt) <= 0) {
      e.healTimer = 1.5;
      for (const ally of g.enemies) if (ally.hp > 0 && ally.id !== e.id && distance(e, ally) < 2) ally.hp = Math.min(ally.maxHp, ally.hp + 9);
      g.effects.push({ kind: 'heal', x: e.x, y: e.y, life: .5, maxLife: .5, color: '#a5d6ba' });
    }
    if (e.type === 'boss' && e.bossPhase < 2 && e.hp / e.maxHp < (e.bossPhase === 0 ? .65 : .3)) {
      e.bossPhase++;
      g.effects.push({ kind: 'blast', x: e.x, y: e.y, life: .8, maxLife: .8, color: BIOMES[g.biome].color });
      if (g.biome === 'forest') {
        for (let i = 0; i < 3; i++) spawn(g, i === 2 ? 'healer' : 'raider', e.route, Math.max(0, e.progress - .35 * i));
        message(g, `巨像第 ${e.bossPhase} 阶段：林地援军已出现。`);
      } else if (g.biome === 'tundra') {
        e.shield += 180 * DIFFICULTIES[g.difficulty].hp;
        message(g, `巨像第 ${e.bossPhase} 阶段：冰晶护盾已重建。`);
      } else message(g, `巨像第 ${e.bossPhase} 阶段：狂暴移速提高，尽快集火。`);
    }
    if (e.type === 'boss' && (e.bossTimer -= dt) <= 0) {
      e.bossTimer = 9;
      const victim = g.towers.slice().sort((a, b) => distance(a, e) - distance(b, e))[0];
      if (victim && g.overload <= 0) g.bossWarning = { towerId: victim.id, remaining: 3, x: victim.x, y: victim.y };
    }
    const cell = cellAt(g, clamp(Math.round(e.x), 0, COLS - 1), clamp(Math.round(e.y), 0, ROWS - 1));
    e.progress += ENEMIES[e.type].speed * (e.stun > 0 ? 0 : 1) * (e.slow > 0 ? .52 : 1) * (cell.terrain === 'bog' ? .75 : 1) * (g.biome === 'desert' ? 1.1 : g.biome === 'tundra' ? .9 : 1) * (e.type === 'berserker' && e.hp < e.maxHp / 2 ? 1.65 : 1) * (e.type === 'boss' && g.biome === 'desert' ? 1 + e.bossPhase * .3 : 1) * dt;
    Object.assign(e, positionAt(g.routes[e.route], e.progress));
    if (e.progress >= routeLength(g.routes[e.route])) {
      const damage = ENEMIES[e.type].leak;
      g.health = Math.max(0, g.health - damage); g.waveLeaks += damage;
      g.escaped[e.type] = (g.escaped[e.type] || 0) + 1; e.hp = 0;
      g.effects.push({ kind: 'leak', x: 21, y: 7, life: .65, maxLife: .65, color: '#f18e62' });
    }
  }
  if (g.health <= 0) { g.phase = 'lost'; g.bossWarning = null; message(g, '核心失守。回顾防线，下一次可以做得更好。'); return; }
  if (g.bossWarning) {
    g.bossWarning.remaining -= dt;
    if (g.bossWarning.remaining <= 0) {
      const t = g.towers.find(t => t.id === g.bossWarning.towerId);
      if (t && g.overload <= 0) t.disabled = 3;
      g.bossWarning = null;
    }
  }
  for (const t of g.towers) {
    t.disabled = Math.max(0, t.disabled - dt); t.cooldown -= dt;
    if (t.cooldown > 0 || t.disabled > 0) continue;
    const stats = towerStats(g, t);
    const targets = g.enemies.filter(e => e.hp > 0 && distance(e, t) <= stats.range);
    targets.sort(t.priority === 'strong' ? (a, b) => b.hp + b.shield - a.hp - a.shield : (a, b) => (routeLength(g.routes[a.route]) - a.progress) - (routeLength(g.routes[b.route]) - b.progress));
    if (targets.length) { attack(g, t, targets[0], stats); t.cooldown = stats.interval; }
  }
  g.enemies = g.enemies.filter(e => e.hp > 0);
  if (!g.pending.length && !g.enemies.length) finishWave(g);
}
export function serialize(g) { return JSON.stringify({ ...g, effects: [] }); }
export function deserialize(text) {
  try {
    const g = JSON.parse(text);
    if (g.version !== VERSION || !['expand', 'build', 'combat', 'reward', 'relic', 'won', 'lost'].includes(g.phase)) return null;
    if (!Array.isArray(g.cells) || g.cells.length !== COLS * ROWS || !Array.isArray(g.routes) || !g.routes.length || !Array.isArray(g.towers) || !Array.isArray(g.enemies) || !Array.isArray(g.inventory) || !Array.isArray(g.pending)) return null;
    if (![g.health, g.gold, g.wave, g.rng, g.stage, g.time].every(Number.isFinite) || g.wave < 0 || g.wave > 12 || g.stage < 0 || g.stage > 4) return null;
    if (g.routes.some(r => !Array.isArray(r) || r.length < 2 || r.some(p => !Number.isInteger(p.x) || !Number.isInteger(p.y) || p.x < 0 || p.x >= COLS || p.y < 0 || p.y >= ROWS))) return null;
    if (g.towers.some(t => !TOWERS[t.type] || !Array.isArray(t.modules) || t.modules.some(m => !MODULES[m])) || g.inventory.some(m => !MODULES[m]) || g.enemies.some(e => !ENEMIES[e.type] || !g.routes[e.route])) return null;
    if (!COMMANDERS[g.commander] || !BIOMES[g.biome] || !DIFFICULTIES[g.difficulty] || !Array.isArray(g.relics) || g.relics.some(r => !RELICS[r]) || !Array.isArray(g.relicOffers) || !Array.isArray(g.zones) || !Number.isFinite(g.skillCooldown)) return null;
    if (g.towers.some(t => t.specialization && !SPECIALIZATIONS[t.type].some(s => s.id === t.specialization))) return null;
    g.effects = []; return g;
  } catch { return null; }
}
