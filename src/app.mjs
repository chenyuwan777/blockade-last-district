import { createGame, TOWERS, MODULES, ENEMIES, TERRAINS, COLS, ROWS, expand, build, moveTower, upgrade, sell, equip, towerStats, waveInfo, startWave, overload, step, chooseReward, reroll, serialize, deserialize, COMMANDERS, BIOMES, DIFFICULTIES, SPECIALIZATIONS, RELICS, chooseSpecialization, castSkill, chooseRelic, upgradeCost } from './engine.mjs';
import { Renderer } from './render.mjs';

const $ = id => document.getElementById(id);
const KEY = 'forkfoundry.save.v2';
const setup = { commander: 'warden', biome: 'forest', difficulty: 'standard' };
const ui = { started: false, selected: null, tool: null, moving: false, hover: null, paths: true, paused: false, speed: 1, manual: null, modalKey: '', sound: false, skillTarget: false, reducedMotion: window.matchMedia('(prefers-reduced-motion: reduce)').matches };
let game = createGame(), saved = readSave(), lastTime = performance.now(), uiTime = 0, saveTime = 0, toastTimer, audioContext;
const renderer = new Renderer($('field'));
const towerKeys = ['bolt', 'mortar', 'frost', 'arc', 'alchemist', 'beacon'];
function readSave() { try { const raw = localStorage.getItem(KEY); return raw ? deserialize(raw) : null; } catch { return null; } }
function save() {
  if (!ui.started) return;
  try { localStorage.setItem(KEY, serialize(game)); $('save-status').textContent = '◇ 进度已自动保存在本机'; }
  catch { $('save-status').textContent = '本机存档不可用，请勿关闭页面'; }
}
const renderedHTML = new Map();
function setHTML(id, html) {
  // Compare our template, not browser-normalized HTML, to preserve buttons and keyboard focus.
  if (renderedHTML.get(id) !== html) { $(id).innerHTML = html; renderedHTML.set(id, html); }
}
function toast(text) { $('toast').textContent = text; $('toast').classList.add('visible'); clearTimeout(toastTimer); toastTimer = setTimeout(() => $('toast').classList.remove('visible'), 2600); }
function sound(type = 'click') {
  if (!ui.sound) return;
  try {
    audioContext ||= new (window.AudioContext || window.webkitAudioContext)();
    audioContext.resume();
    const oscillator = audioContext.createOscillator(), gain = audioContext.createGain(), now = audioContext.currentTime;
    oscillator.type = type === 'leak' ? 'triangle' : 'sine';
    oscillator.frequency.setValueAtTime(type === 'build' ? 430 : type === 'reward' ? 660 : type === 'leak' ? 150 : 330, now);
    oscillator.frequency.exponentialRampToValueAtTime(type === 'reward' ? 1100 : type === 'leak' ? 70 : 230, now + .16);
    gain.gain.setValueAtTime(.04, now); gain.gain.exponentialRampToValueAtTime(.001, now + .2);
    oscillator.connect(gain); gain.connect(audioContext.destination); oscillator.start(now); oscillator.stop(now + .21);
  } catch { ui.sound = false; }
}
function resetSelection() { ui.tool = null; ui.selected = null; ui.moving = false; ui.skillTarget = false; }
function begin(resume = false, seed) {
  game = resume && saved ? saved : createGame(seed, setup);
  if (resume) Object.assign(setup, { commander: game.commander, biome: game.biome, difficulty: game.difficulty });
  ui.started = true; ui.paused = resume && game.phase === 'combat'; ui.manual = null; ui.modalKey = ''; ui.speed = 1;
  resetSelection(); sound('reward'); save(); updateUI();
}
function chooseTool(type) {
  if (!ui.started || game.phase !== 'build' || ui.manual) return;
  ui.tool = ui.tool === type ? null : type; ui.selected = null; ui.moving = false; ui.skillTarget = false;
  updateUI();
}
function clickCell(point) {
  if (!ui.started || ui.manual || !['build', 'combat'].includes(game.phase) || !point) return;
  const { x, y } = point;
  if (ui.skillTarget) {
    if (castSkill(game, x, y)) { ui.skillTarget = false; sound('reward'); save(); toast(`${COMMANDERS[game.commander].skillName}已释放。`); }
    else toast('请选择已探索的区域，技能需在战斗阶段释放。');
  } else if (ui.moving) {
    if (moveTower(game, ui.selected, x, y)) { ui.moving = false; sound('build'); save(); toast('搬迁完成。地形加成已重新计算。'); }
    else toast('请选择已探索、没有道路和其他塔的可建造空地。');
  } else if (ui.tool) {
    if (game.gold < TOWERS[ui.tool].cost) { toast('废料不足。守住下一波，或回收其他防御塔。'); return; }
    const t = build(game, ui.tool, x, y);
    if (t) { ui.selected = t.id; ui.tool = null; $('sidebar').scrollTop = 0; sound('build'); save(); }
    else toast('这里不能建造。选择道路旁的空地，峡谷只能在高台建造。');
  } else {
    ui.selected = game.towers.find(t => t.x === x && t.y === y)?.id ?? null;
    if (ui.selected) $('sidebar').scrollTop = 0;
  }
  updateUI();
}
function primaryAction() {
  if (!ui.started || ui.manual) return;
  if (game.phase === 'build') {
    if (!game.towers.length) { toast('先部署至少一座防御塔，再迎接敌人。'); return; }
    startWave(game); resetSelection(); ui.paused = false; sound(); save();
  } else if (game.phase === 'combat') { ui.paused = !ui.paused; save(); }
  updateUI();
}
function escape() {
  if (ui.manual) { ui.manual = null; ui.modalKey = ''; }
  else if (ui.tool || ui.selected || ui.moving || ui.skillTarget) resetSelection();
  else if (game.phase === 'combat') ui.paused = !ui.paused;
  updateUI();
}
function updateUI() {
  $('gold').textContent = Math.floor(game.gold);
  setHTML('health', `${game.health} <em>/ ${game.maxHealth}</em>`);
  $('stage-label').textContent = game.stage ? `${BIOMES[game.biome].name} · 第 ${game.stage} 区` : '远征尚未启程';
  $('biome-name').textContent = BIOMES[game.biome].name;
  $('biome-rule').textContent = BIOMES[game.biome].rule;
  $('map-stage').textContent = `第 ${Math.max(1, game.stage)} 幕 / 四幕 · ${game.routes.length} 个入口`;
  document.body.dataset.biome = game.biome;
  $('chapter').textContent = `${String(Math.max(1, game.stage)).padStart(2, '0')} / 04`;
  const combat = game.phase === 'combat', info = waveInfo(game, combat ? game.wave : Math.min(12, game.wave + 1));
  const phaseNames = { expand: '探索阶段', build: '整备阶段', combat: ui.paused ? '战斗暂停' : '防线交战中', reward: '战利品回收', relic: '古物抉择', won: '远征完成', lost: '核心失守' };
  $('phase-label').textContent = phaseNames[game.phase];
  setHTML('wave-title', `${combat ? '正在防守' : '下一波'} <b>${String(info.number).padStart(2, '0')}</b>`);
  $('wave-count').textContent = combat ? `剩余 ${game.pending.length + game.enemies.length}` : '共 12 波';
  setHTML('wave-progress', Array.from({ length: 12 }, (_, i) => `<i class="${i < game.wave - (combat ? 1 : 0) ? 'done' : i === info.number - 1 ? 'active' : ''}"></i>`).join(''));
  $('scout-label').textContent = combat ? '当前敌情' : '下一波侦察';
  $('enemy-total').textContent = `${info.count} 个单位`;
  setHTML('enemy-list', info.types.map(key => `<span class="enemy-chip" title="${ENEMIES[key].name} · 基础生命 ${ENEMIES[key].hp} · 护甲 ${ENEMIES[key].armor}"><i style="background:${ENEMIES[key].color}"></i>${ENEMIES[key].name}</span>`).join(''));
  $('wave-tip').textContent = info.tip;
  setHTML('primary', combat ? `${ui.paused ? '继续防守' : '暂停战斗'} <span>SPACE</span>` : `开始第 ${info.number} 波 <span>SPACE</span>`);
  $('primary').disabled = !ui.started || !['build', 'combat'].includes(game.phase);
  setHTML('speed', `速度 <b>${ui.speed}×</b>`);
  $('overload').disabled = !combat || game.overloadCooldown > 0;
  $('overload').textContent = game.overload > 0 ? `ϟ 超载中 ${Math.ceil(game.overload)}s` : game.overloadCooldown > 0 ? `ϟ 冷却 ${Math.ceil(game.overloadCooldown)}s` : 'ϟ 应急超载';
  $('pause-banner').hidden = !(ui.paused && combat && !ui.manual);
  $('boss-alert').hidden = !game.bossWarning;
  const hint = ui.skillTarget ? `选择${COMMANDERS[game.commander].skillName}的落点 · Esc 取消` : ui.moving ? '搬迁模式：点击新的空地。Esc 取消。' : ui.tool ? `部署${TOWERS[ui.tool].name}：点击道路旁的空地。` : combat ? '点击防御塔查看伤害与索敌。危急时使用应急超载。' : game.phase === 'build' ? '先选下方防御塔，再点击道路旁空地。点击已建造的塔可改造。' : game.phase === 'expand' ? '选择一片新地形，塑造下一段防线。' : '每一次远征，都有不同的解法。';
  $('field-hint').textContent = hint;
  $('field').style.cursor = ui.tool || ui.moving || ui.skillTarget ? 'crosshair' : 'default';
  setHTML('tower-tools', towerKeys.map((key, i) => { const t = TOWERS[key]; return `<button class="tower-card ${ui.tool === key ? 'active' : ''} ${game.gold < t.cost ? 'unaffordable' : ''}" data-tool="${key}" ${game.phase !== 'build' ? 'disabled' : ''} aria-pressed="${ui.tool === key}" title="${t.desc}"><kbd>${i + 1}</kbd><span class="tower-icon tower-sprite" style="--sprite-x:${i % 3 * 50}%;--sprite-y:${Math.floor(i / 3) * 100}%;color:${t.color}" aria-hidden="true"></span><span><strong>${t.name}</strong><small>${t.sub}</small></span><span class="price">${t.cost} ◈</span></button>`; }).join(''));
  $('sidebar').classList.toggle('has-selection', !!ui.selected);
  updateInspector();
  updateCommander();
  updateRelics();
  const counts = {};
  for (const m of game.inventory) counts[m] = (counts[m] || 0) + 1;
  $('inventory-count').textContent = `${game.inventory.length} 件`;
  setHTML('inventory', Object.entries(counts).map(([key, count]) => `<button class="module-token" data-equip="${key}" style="color:${MODULES[key].color}" title="${MODULES[key].name}：${MODULES[key].desc}" aria-label="安装${MODULES[key].name}。${MODULES[key].desc}">${MODULES[key].icon}${count > 1 ? `<sup>${count}</sup>` : ''}</button>`).join('') || '<span class="empty-inventory">守住下一波，获取新模块。</span>');
  $('inventory-hint').textContent = ui.selected ? '点击模块安装 · 点击已装模块卸下' : '选中一座防御塔，安装模块。';
  updateModal();
}
function updateInspector() {
  const t = game.towers.find(t => t.id === ui.selected), disabled = game.phase !== 'build' ? 'disabled' : '';
  if (!t) {
    const spec = ui.tool && TOWERS[ui.tool];
    setHTML('inspector', spec ? `<div class="inspector-empty"><span class="diagram" style="color:${spec.color}">${spec.icon}</span><div><h3>${spec.name} · ${spec.cost} 废料</h3><p>${spec.desc}</p></div></div><div class="stats"><div><strong>${spec.damage}</strong><small>伤害</small></div><div><strong>${spec.range}</strong><small>射程 / 格</small></div><div><strong>${spec.interval}s</strong><small>攻击间隔</small></div></div><p>点击战场空地建造。浅色圆环显示射程。</p>` : '<div class="inspector-empty"><span class="diagram">⌘</span><div><h3>让防线产生化学反应</h3><p>选择一座防御塔，安装模块、升级或调整索敌。</p></div></div><p style="margin-top:18px">试试「冰棱 + 碎甲火炮」：先减速，再用增伤打穿铁甲。</p>');
    return;
  }
  const stats = towerStats(game, t), spec = TOWERS[t.type];
  const branches = SPECIALIZATIONS[t.type] || [];
  const chosenBranch = branches.find(b => b.id === t.specialization);
  const branchHTML = chosenBranch ? `<div class="specialized"><span>${chosenBranch.icon}</span><div><strong>${chosenBranch.name}</strong><p>${chosenBranch.desc}</p></div></div>` : `<div class="branch-heading">选择专精 <small>${t.level < 2 ? '先升至 2 级' : '每塔仅可选择一条'}</small></div><div class="branch-grid">${branches.map(b => `<button data-specialization="${b.id}" ${game.phase !== 'build' || t.level < 2 || game.gold < b.cost ? 'disabled' : ''} title="${b.desc}"><span>${b.icon}</span><strong>${b.name}</strong><small>${b.cost} ◈</small><p>${b.desc}</p></button>`).join('')}</div>`;
  setHTML('inspector', `<div class="inspector-title"><h3><span style="color:${spec.color}">${spec.icon}</span> ${spec.name}</h3><span class="level-badge">LEVEL ${t.level}</span></div><div class="stats"><div><strong>${Math.round(stats.damage)}</strong><small>伤害</small></div><div><strong>${stats.range.toFixed(1)}</strong><small>射程 / 格</small></div><div><strong id="tower-damage">—</strong><small>累计输出</small></div></div><div class="slots">${[0, 1].map(i => t.modules[i] ? `<button class="slot filled" data-remove="${t.modules[i]}" ${disabled} title="${MODULES[t.modules[i]].desc} 点击卸下。">${MODULES[t.modules[i]].icon} ${MODULES[t.modules[i]].name}</button>` : '<span class="slot">＋ 空模块槽</span>').join('')}</div><div class="tower-actions"><button class="upgrade" data-action="upgrade" ${disabled || (t.level >= 3 || game.gold < upgradeCost(game, t) ? 'disabled' : '')}>${t.level >= 3 ? '已达最高等级' : `升级 · ${upgradeCost(game, t)} ◈`}</button><button data-action="move" ${disabled}>${ui.moving ? '正在搬迁…' : '免费搬迁'}</button><button class="priority" data-action="priority">索敌：${t.priority === 'first' ? '最前' : '最强'}</button><button class="sell" data-action="sell" ${disabled}>回收 · ${Math.floor(t.spent * .8)} ◈</button></div>${branchHTML}`);
  $('tower-damage').textContent = Math.round(t.damage);
}
function showModal(key, html) {
  if (ui.modalKey === key) return;
  const wasHidden = $('modal').hidden;
  ui.modalKey = key; $('modal').innerHTML = html; $('modal').hidden = false;
  $('modal').querySelector('.modal')?.setAttribute('role', 'dialog');
  $('modal').querySelector('.modal')?.setAttribute('aria-modal', 'true');
  $('modal').querySelector('.modal')?.setAttribute('aria-label', $('modal').querySelector('h2')?.textContent || '远征选项');
  if (wasHidden || key === 'welcome') $('modal').querySelector('button')?.focus({ preventScroll: true });
}
function updateModal() {
  if (ui.manual === 'help') { helpModal(); return; }
  if (ui.manual === 'codex') { codexModal(); return; }
  if (ui.manual === 'settings') { settingsModal(); return; }
  if (ui.manual === 'setup') { setupModal(); return; }
  if (!ui.started) { setupModal(); return; }
  if (ui.manual === 'menu') {
    showModal('menu', `<section class="modal help-modal"><span class="eyebrow">远征暂停</span><h2>在岔路口歇一会儿。</h2><p class="modal-intro">当前进度已保存在本机。种子 ${game.seed} · 第 ${game.wave} 波。</p><div class="menu-list"><button data-action="close">继续当前远征</button><button data-action="help">玩法与快捷键</button><button data-action="codex">敌情与构筑图鉴</button><button data-action="settings">音效与画面设置</button><button class="danger" data-action="confirm-restart">重新开始 / 开启新远征</button></div></section>`); return;
  }
  if (ui.manual === 'confirm') {
    showModal('confirm', `<section class="modal help-modal"><span class="eyebrow">重新出发</span><h2>放下这条防线？</h2><p class="modal-intro">当前远征存档将被新的远征替换。使用相同种子可以重试相同的地形随机序列。</p><div class="menu-list"><button data-action="close">保留当前远征</button><button data-action="retry">使用相同种子重试</button><button class="danger" data-action="new">开启新的随机远征</button></div></section>`); return;
  }
  if (game.phase === 'expand') {
    showModal(`expand-${game.stage}`, `<section class="modal"><div class="modal-head"><div><span class="eyebrow">探索 · 决定你的下一步</span><h2>${game.stage ? '新的岔路，新的可能。' : '第一片地形，由你选择。'}</h2><p class="modal-intro">扩张路线，揭开新的建造区域。每种地形都会改变这局的打法。</p></div><span class="modal-step">SECTOR ${String(game.stage + 1).padStart(2, '0')} / 04</span></div><div class="choice-grid">${Object.entries(TERRAINS).map(([key, t]) => `<button class="choice-card" data-terrain="${key}"><div class="choice-art" style="background:${key === 'gorge' ? '#3c4035' : key === 'mine' ? '#463d2f' : '#23493e'}"><span class="terrain-symbol" style="color:${t.color}">${t.icon}</span></div><small>${t.en}</small><h3>${t.name}</h3><p>${t.text}</p><span class="benefit">＋ ${t.benefit}</span><span class="risk">取舍 · ${t.risk}</span><span class="choose-label">探索这片地形 <span>⌘</span></span></button>`).join('')}</div><div class="modal-footer"><span>第 3、6、9 波后可再次扩张 · 已建防线保留</span><span>种子 ${game.seed}</span></div></section>`); return;
  }
  if (game.phase === 'relic') { relicModal(); return; }
  if (game.phase === 'reward') {
    const report = game.lastReport;
    showModal(`reward-${game.wave}-${game.offers.join(',')}-${game.rerolls}`, `<section class="modal"><div class="modal-head"><div><span class="eyebrow">第 ${game.wave} 波完成 · 回收战利品</span><h2>给防线一点新灵感。</h2><p class="modal-intro">击败 ${report.kills} 个敌人 · 核心损失 ${report.leaks} · 结算 +${report.reward} 废料</p></div><span class="modal-step">选择一件模块</span></div><div class="choice-grid">${game.offers.map(key => { const m = MODULES[key]; return `<button class="choice-card" data-reward="${key}"><div class="choice-art"><span class="terrain-symbol" style="color:${m.color}">${m.icon}</span></div><small>${m.tag} · MODULE</small><h3>${m.name}</h3><p>${m.desc}</p><span class="choose-label">加入仓库 <span>＋</span></span></button>`; }).join('')}</div><div class="modal-footer"><button class="subtle-btn" data-action="reroll" ${game.rerolls <= 0 ? 'disabled' : ''}>刷新选择 · 剩余 ${game.rerolls} 次</button><span>整备时可随时卸下并重新安装</span><button class="text-btn" data-reward="salvage">全部回收 · +25 废料</button></div></section>`); return;
  }
  if (['won', 'lost'].includes(game.phase)) {
    const won = game.phase === 'won', entries = Object.entries(game.damageByType).sort((a, b) => b[1] - a[1]);
    const leaks = Object.entries(game.escaped).sort((a, b) => b[1] * ENEMIES[b[0]].leak - a[1] * ENEMIES[a[0]].leak);
    showModal(`result-${game.phase}`, `<section class="modal help-modal"><span class="eyebrow">${won ? '远征成功 · 火种仍在燃烧' : '远征结束 · 每次失守都是一份情报'}</span><h2>${won ? '这条路，你守住了。' : '下一条路，会有新解。'}</h2><p class="modal-intro">种子 ${game.seed} · ${game.stage} 片区域 · ${game.routes.length} 个入口</p><div class="result-grid"><div class="result-stat"><strong>${game.wave}<small>/ 12 波</small></strong><small>防守进度</small></div><div class="result-stat"><strong>${game.kills}</strong><small>击败敌人</small></div><div class="result-stat"><strong>${Math.round(game.totalDamage).toLocaleString()}</strong><small>累计伤害</small></div></div><div class="damage-bars">${entries.map(([type, damage]) => `<div class="damage-row"><span>${TOWERS[type].name}</span><div class="damage-track"><i style="width:${damage / Math.max(1, entries[0][1]) * 100}%;background:${TOWERS[type].color}"></i></div><span>${Math.round(damage)}</span></div>`).join('')}</div><p class="report">${leaks.length ? `主要漏怪：<strong>${ENEMIES[leaks[0][0]].name} × ${leaks[0][1]}</strong>。${leaks[0][0] === 'runner' ? '尝试增加冰棱覆盖，或选择湿地延长敌人停留时间。' : leaks[0][0] === 'armor' || leaks[0][0] === 'boss' ? '尝试碎甲棱镜，并升级覆盖终点的主力输出塔。' : '优先覆盖多条路线的交汇处，适时使用应急超载。'}` : '核心没有受到任何损伤。尝试矿区增加入口，挑战更复杂的防线。'}</p><div class="result-actions"><button class="secondary" data-action="retry">相同种子再试</button><button class="primary" data-action="new">开启新远征</button></div></section>`); return;
  }
  $('modal').hidden = true; ui.modalKey = '';
}
function helpModal() {
  showModal('help', `<section class="modal help-modal"><span class="eyebrow">工坊手册</span><h2>把岔路变成你的优势。</h2><ul><li><strong>先布塔：</strong>点击底部防御塔，再点击道路旁空地。浅色圆环是射程；道路、核心和峡谷岩壁不能建造。</li><li><strong>再改造：</strong>点击已部署的塔，再点击仓库模块安装。六种防御塔，每塔两个槽；整备时点击已装模块可卸下，搬塔免费，回收返还 80% 废料与全部模块。</li><li><strong>守住 12 波：</strong>查看敌情后开战。第 3、6、9 波后扩张；矿场增加敌人和收入，湿地减速并减少收入，峡谷给该区防御塔增伤。</li><li><strong>用好超载：</strong>战斗时按 Q 使用指挥官技能（再次点击战场选择落点），按 E 或点击应急超载，全塔攻速 +60%、免疫干扰 5 秒，冷却 24 秒。Boss 出现干扰标记后可以用它救场。</li><li><strong>专精与古物：</strong>塔升到 2 级后可选择一条专精，每座塔只能选一次。每三波获得古物，整局生效；可在右侧查看已获得的古物。</li><li><strong>快捷键：</strong>1–6 选择塔，空格开战 / 暂停，E 超载，U 升级选中塔，Esc 取消。战场获得焦点后，方向键移动光标、回车选择 / 部署。</li></ul><p class="modal-intro">进度只保存在当前浏览器。切换标签页会暂停；从存档恢复战斗后也会暂停，准备好再继续。</p><button class="primary" data-action="close">明白了</button></section>`);
}

function targetSkill() {
  if (!ui.started || game.phase !== 'combat' || game.skillCooldown > 0 || ui.manual) return;
  const active = ui.skillTarget;
  resetSelection(); ui.skillTarget = !active;
  if (ui.skillTarget) toast(`点击战场释放「${COMMANDERS[game.commander].skillName}」`);
  updateUI();
}
function updateCommander() {
  const c = COMMANDERS[game.commander];
  const ready = game.phase === 'combat' && game.skillCooldown <= 0;
  setHTML('commander-panel', `<div class="commander-top"><span class="commander-emblem" style="--commander-color:${c.color}">${c.icon}</span><div><small>${c.title}</small><h3>${c.name}</h3></div><kbd>Q</kbd></div><p class="commander-passive">${c.passive}</p><button data-action="skill" class="skill-button ${ui.skillTarget ? 'targeting' : ''}" ${!ready ? 'disabled' : ''} title="${c.skillDesc}"><span>${c.skillName}</span><b>${ui.skillTarget ? '选择落点' : game.skillCooldown > 0 ? `${Math.ceil(game.skillCooldown)}s` : '选择目标'}</b></button><p class="skill-description">${c.skillDesc}</p>`);
}
function updateRelics() {
  const list = game.relics || [];
  setHTML('relic-list', list.length ? list.map(id => `<span class="relic-badge" style="color:${RELICS[id].color}" title="${RELICS[id].name}：${RELICS[id].desc}">${RELICS[id].icon}<span>${RELICS[id].name}</span></span>`).join('') : '<span class="empty-relic">第 3、6、9 波后获得古物，改变整局规则。</span>');
}
function setupModal() {
  const commander = COMMANDERS[setup.commander], biome = BIOMES[setup.biome];
  const canResume = saved && !['won', 'lost'].includes(saved.phase);
  showModal(`setup-${setup.commander}-${setup.biome}-${setup.difficulty}`, `<section class="modal campaign-lobby"><div class="lobby-art"><div class="lobby-shade"></div><div class="lobby-caption"><span class="wordmark">FORKFOUNDRY · CHRONICLES OF THE RIFT</span><h2>岔路工坊</h2><p>裂境远征</p><span class="lobby-tagline">六座工坊，十二条专精。<br>在每一次岔路中，创造你的传奇防线。</span></div><span class="edition">第二章 · 指挥官与古物</span></div><div class="lobby-body"><div class="lobby-title"><div><span class="eyebrow">远征配置</span><h3>由谁来守护火种？</h3></div><button class="text-btn" data-action="codex">查阅战地手册</button></div><div class="commander-choices">${Object.entries(COMMANDERS).map(([id,c]) => `<button class="commander-choice ${setup.commander === id ? 'selected' : ''}" data-commander="${id}" aria-pressed="${setup.commander === id}" style="--commander-color:${c.color}"><span class="portrait-symbol">${c.icon}</span><div><small>${c.title}</small><strong>${c.name}</strong></div><p>${c.passive}</p><span class="commander-choice-skill">主动 · ${c.skillName}</span></button>`).join('')}</div><div class="selected-skill"><span>${commander.icon}</span><p><strong>${commander.skillName}</strong> ${commander.skillDesc}</p><small>冷却 ${commander.cooldown}s</small></div><div class="expedition-config"><div class="biome-config"><div class="setup-label">选择战区 <small>环境会改变战斗规则</small></div><div class="segmented biome-tabs">${Object.entries(BIOMES).map(([id,b]) => `<button data-biome="${id}" class="${setup.biome === id ? 'selected' : ''}" aria-pressed="${setup.biome === id}"><span>${b.icon}</span>${b.name}</button>`).join('')}</div><p class="config-rule">${biome.rule}</p></div><div class="difficulty-config"><div class="setup-label">远征难度</div><div class="segmented">${Object.entries(DIFFICULTIES).map(([id,d]) => `<button data-difficulty="${id}" class="${setup.difficulty === id ? 'selected' : ''}" aria-pressed="${setup.difficulty === id}">${d.name}</button>`).join('')}</div><p class="config-rule">${DIFFICULTIES[setup.difficulty].desc}</p></div></div><div class="embark-row"><div><strong>十二波攻势 · 四幕远征</strong><small>指挥官技能 / 独占专精 / 模块组合 / 全局古物</small></div><div class="embark-actions">${ui.started ? '<button class="secondary" data-action="close">返回当前远征</button>' : canResume ? `<button class="secondary" data-action="resume">继续 · 第 ${saved.wave || 1} 波</button>` : ''}<button class="primary embark" data-action="embark">启程远征 <span>✦</span></button></div></div><p class="version">v0.2 · 本地单人试玩 · 自动存档${canResume || ui.started ? ' · 启程将替换当前远征存档' : ''}</p></div></section>`);
}
function relicModal() {
  showModal(`relic-${game.wave}-${game.relicOffers.join(',')}`, `<section class="modal relic-modal"><div class="modal-head"><div><span class="eyebrow">古代遗迹 · 幕间抉择</span><h2>被遗忘的力量，重新苏醒。</h2><p class="modal-intro">选择一件古物。它的效果会持续到这场远征结束，并与专精和模块叠加。</p></div><span class="modal-step">第 ${game.stage} 幕完成</span></div><div class="choice-grid">${game.relicOffers.map(id => { const r=RELICS[id]; return `<button class="choice-card relic-choice" data-relic="${id}"><div class="choice-art"><span class="terrain-symbol" style="color:${r.color}">${r.icon}</span></div><small>ANCIENT RELIC · 本局生效</small><h3>${r.name}</h3><p>${r.desc}</p><span class="choose-label">纳入构筑 <span>✦</span></span></button>`; }).join('')}</div><div class="modal-footer"><span>随后扩张下一片区域 · 已有塔、专精和模块全部保留</span></div></section>`);
}
const enemyTactics = {
  raider:'成群进入战场。范围伤害适合集中清理。', runner:'移动速度很快。冰棱和湿地能够延长输出窗口。',
  armor:'厚重护甲削减每次命中伤害。使用碎甲、腐蚀或高伤害火炮。', shield:'先击破护盾，再削减生命。持续输出优于孤立的一次攻击。',
  brood:'死亡后分裂为两只疾奔狼。留出后续火力，不要只看原本的单位数。', healer:'周期性治疗附近单位。优先击杀，或用范围火力同时压制。',
  sentinel:'抵抗魔法伤害。搭配物理火炮和连弩，避免单一伤害来源。', berserker:'受伤后变得更加危险。控制并集中火力，尽快消灭。',
  boss:'生命降至 65% / 30% 时转阶段：林海召唤援军，荒原加速，永霜重建护盾。蓄力干扰可用超载抵消。'
};
function codexModal() {
  showModal('codex', `<section class="modal codex-modal"><div class="modal-head"><div><span class="eyebrow">FIELD COMPENDIUM</span><h2>知晓对手，选择解法。</h2><p class="modal-intro">敌人基础属性随波次与难度提高。下面展示基础数据及战术特性。</p></div><button class="icon-btn" data-action="close" aria-label="关闭图鉴">×</button></div><div class="codex-grid">${Object.entries(ENEMIES).map(([id,e]) => `<article class="codex-entry"><span class="enemy-emblem" style="--enemy-color:${e.color}">${id === 'boss' ? '♜' : id === 'healer' ? '✚' : id === 'armor' || id === 'sentinel' ? '⬟' : '◆'}</span><div><h3>${e.name}</h3><small>生命 ${e.hp} · 护甲 ${e.armor}${e.resistance ? ` · 魔抗 ${e.resistance * 100}%` : ` · 移速 ${e.speed}`}</small><p>${e.desc || enemyTactics[id] || '观察波次情报，搭配不同种类的防御塔。'}</p></div></article>`).join('')}</div><div class="codex-bottom"><h3>可尝试的构筑</h3><div class="build-recipes"><p><b>冰棱 + 碎甲火炮</b><span>控制聚怪，再利用减速增伤。</span></p><p><b>炼金 + 连弩</b><span>腐蚀护甲，强化高频物理命中。</span></p><p><b>星炬 + 核心火力群</b><span>牺牲一个塔位，为附近输出塔提供增益。</span></p></div></div><button class="primary" data-action="close">返回远征</button></section>`);
}
function settingsModal() {
  showModal(`settings-${ui.sound}-${ui.paths}-${ui.reducedMotion}`, `<section class="modal help-modal"><span class="eyebrow">远征设置</span><h2>让战场适合你的节奏。</h2><div class="settings-list"><button data-action="toggle-sound" aria-pressed="${ui.sound}"><span><strong>合成音效</strong><small>建造、奖励和核心受击提示</small></span><b>${ui.sound ? '开启' : '关闭'}</b></button><button data-action="toggle-paths" aria-pressed="${ui.paths}"><span><strong>路径指引</strong><small>显示敌人前进方向</small></span><b>${ui.paths ? '开启' : '关闭'}</b></button><button data-action="toggle-motion" aria-pressed="${ui.reducedMotion}"><span><strong>减少环境动态</strong><small>减少装饰粒子与环境动画</small></span><b>${ui.reducedMotion ? '开启' : '关闭'}</b></button></div><p class="modal-intro">战斗速度可在战场中切换为 1 / 2 / 3 倍。切换到其他标签页时自动暂停。</p><button class="primary" data-action="close">返回远征</button></section>`);
}

document.addEventListener('click', event => {
  const b = event.target.closest('button'); if (!b || b.disabled) return;
  if (b.dataset.commander) { setup.commander = b.dataset.commander; ui.modalKey = ''; }
  if (b.dataset.biome) { setup.biome = b.dataset.biome; ui.modalKey = ''; }
  if (b.dataset.difficulty) { setup.difficulty = b.dataset.difficulty; ui.modalKey = ''; }
  if (b.dataset.specialization) { if (chooseSpecialization(game, ui.selected, b.dataset.specialization)) { sound('build'); save(); toast('专精已解锁，攻击方式已改变。'); } }
  if (b.dataset.relic) { if (chooseRelic(game, b.dataset.relic)) { sound('reward'); save(); ui.modalKey = ''; } }
  if (b.dataset.tool) { chooseTool(b.dataset.tool); return; }
  if (b.dataset.terrain) { if (expand(game, b.dataset.terrain)) { sound('reward'); save(); ui.modalKey = ''; } }
  if (b.dataset.reward) { if (chooseReward(game, b.dataset.reward)) { sound('reward'); save(); ui.modalKey = ''; } }
  if (b.dataset.equip) {
    if (!ui.selected) toast('先点击战场上的一座防御塔。');
    else if (equip(game, ui.selected, b.dataset.equip)) { sound('build'); save(); toast(`已安装${MODULES[b.dataset.equip].name}。`); }
    else toast(game.phase !== 'build' ? '请在两波之间的整备阶段安装模块。' : '模块槽已满，或已安装同名模块。点击已装模块可卸下。');
  }
  if (b.dataset.remove) { equip(game, ui.selected, b.dataset.remove, true); save(); }
  const action = b.dataset.action;
  if (action === 'new') { ui.manual = 'setup'; ui.modalKey = ''; }
  if (action === 'embark') begin();
  if (action === 'resume') begin(true);
  if (action === 'retry') { Object.assign(setup, { commander: game.commander, biome: game.biome, difficulty: game.difficulty }); begin(false, game.seed); }
  if (action === 'skill') targetSkill();
  if (action === 'codex') { ui.manual = 'codex'; ui.modalKey = ''; }
  if (action === 'settings') { ui.manual = 'settings'; ui.modalKey = ''; }
  if (action === 'toggle-sound') { ui.sound = !ui.sound; sound(); ui.modalKey = ''; }
  if (action === 'toggle-paths') { ui.paths = !ui.paths; updatePathsButton(); ui.modalKey = ''; }
  if (action === 'toggle-motion') { ui.reducedMotion = !ui.reducedMotion; ui.modalKey = ''; }
  if (action === 'help') { ui.manual = 'help'; ui.modalKey = ''; }
  if (action === 'close') { ui.manual = null; ui.modalKey = ''; }
  if (action === 'confirm-restart') { ui.manual = 'confirm'; ui.modalKey = ''; }
  if (action === 'upgrade') { if (upgrade(game, ui.selected)) sound('build'); save(); }
  if (action === 'move') { ui.moving = true; ui.skillTarget = false; toast('点击新的建造位置，免费搬迁。'); }
  if (action === 'sell') { sell(game, ui.selected); resetSelection(); save(); }
  if (action === 'priority') { const t = game.towers.find(t => t.id === ui.selected); if (t) t.priority = t.priority === 'first' ? 'strong' : 'first'; save(); }
  if (action === 'reroll') { reroll(game); ui.modalKey = ''; save(); }
  updateUI();
});
$('primary').addEventListener('click', primaryAction);
$('speed').addEventListener('click', () => { ui.speed = ui.speed === 1 ? 2 : ui.speed === 2 ? 3 : 1; updateUI(); });
$('overload').addEventListener('click', () => { if (overload(game)) { sound('reward'); toast(game.notice); save(); updateUI(); } });
$('help').addEventListener('click', () => { ui.manual = 'help'; ui.modalKey = ''; updateUI(); });
$('menu').addEventListener('click', () => { if (ui.started) { save(); ui.manual = 'menu'; ui.modalKey = ''; updateUI(); } });
$('brand').addEventListener('click', () => { if (ui.started) { save(); ui.manual = 'menu'; ui.modalKey = ''; updateUI(); } });
$('sound').addEventListener('click', () => { ui.sound = !ui.sound; $('sound').textContent = ui.sound ? '♫' : '♪'; $('sound').setAttribute('aria-label', ui.sound ? '关闭音效' : '开启音效'); $('sound').style.color = ui.sound ? '#c5dc9f' : '#97a799'; sound(); toast(ui.sound ? '音效已开启' : '音效已关闭'); });
function updatePathsButton() { $('paths').innerHTML = `路径指引 <span>${ui.paths ? '开' : '关'}</span>`; $('paths').setAttribute('aria-pressed', String(ui.paths)); }
$('paths').addEventListener('click', () => { ui.paths = !ui.paths; updatePathsButton(); });
$('codex').addEventListener('click', () => { ui.manual = 'codex'; ui.modalKey = ''; updateUI(); });
$('field').addEventListener('pointermove', e => { ui.hover = renderer.point(e); });
$('field').addEventListener('pointerleave', () => { ui.hover = null; });
$('field').addEventListener('click', e => clickCell(renderer.point(e)));
$('field').addEventListener('contextmenu', e => { e.preventDefault(); resetSelection(); updateUI(); });
document.addEventListener('keydown', e => {
  if (e.key === 'Tab' && !$('modal').hidden) {
    const focusables = [...$('modal').querySelectorAll('button:not(:disabled), a[href]')];
    if (!focusables.length) return;
    const first = focusables[0], last = focusables.at(-1);
    if (e.shiftKey && (document.activeElement === first || !$('modal').contains(document.activeElement))) { e.preventDefault(); last.focus(); }
    else if (!e.shiftKey && (document.activeElement === last || !$('modal').contains(document.activeElement))) { e.preventDefault(); first.focus(); }
    return;
  }
  if (e.key === 'Escape') { escape(); return; }
  if (!ui.started || ui.manual || !$('modal').hidden || e.repeat) return;
  const onButton = document.activeElement?.tagName === 'BUTTON';
  if (e.code === 'Space' && !onButton) { e.preventDefault(); primaryAction(); }
  if ('123456'.includes(e.key) && e.key.length === 1) { chooseTool(towerKeys[Number(e.key) - 1]); $('field').focus({ preventScroll: true }); }
  if (e.key.toLowerCase() === 'q') { targetSkill(); }
  if (e.key.toLowerCase() === 'e') { if (overload(game)) { sound('reward'); save(); } updateUI(); }
  if (e.key.toLowerCase() === 'u') { if (upgrade(game, ui.selected)) { save(); sound('build'); } updateUI(); }
  if (document.activeElement === $('field')) {
    if (e.key.startsWith('Arrow')) {
      e.preventDefault(); const p = ui.hover || { x: 18, y: 6 };
      ui.hover = { x: Math.max(0, Math.min(COLS - 1, p.x + (e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0))), y: Math.max(0, Math.min(ROWS - 1, p.y + (e.key === 'ArrowDown' ? 1 : e.key === 'ArrowUp' ? -1 : 0))) };
    }
    if (e.key === 'Enter') { e.preventDefault(); clickCell(ui.hover || { x: 18, y: 6 }); }
  }
});
document.addEventListener('visibilitychange', () => { if (document.hidden && ui.started) { if (game.phase === 'combat') ui.paused = true; save(); updateUI(); } lastTime = performance.now(); });
window.addEventListener('beforeunload', save);
function frame(now) {
  const elapsed = Math.min((now - lastTime) / 1000, .1); lastTime = now;
  if (ui.started && !ui.paused && !ui.manual && game.phase === 'combat') {
    const beforePhase = game.phase, beforeHealth = game.health;
    // Substeps keep fast-forward numerically equivalent to normal-speed combat.
    let remaining = elapsed * ui.speed;
    while (remaining > 0 && game.phase === 'combat') { const dt = Math.min(1 / 60, remaining); step(game, dt); remaining -= dt; }
    if (game.health < beforeHealth) sound('leak');
    if (game.phase !== beforePhase) { sound('reward'); resetSelection(); save(); ui.modalKey = ''; updateUI(); }
  }
  renderer.draw(game, ui, now / 1000);
  if (now - uiTime > 120) { updateUI(); uiTime = now; }
  if (ui.started && now - saveTime > 3000) { save(); saveTime = now; }
  requestAnimationFrame(frame);
}
updateUI(); requestAnimationFrame(frame);
