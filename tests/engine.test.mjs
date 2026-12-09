import test from 'node:test';
import assert from 'node:assert/strict';
import { createGame, COLS, ROWS, TOWERS, MODULES, expand, build, moveTower, upgrade, sell, equip, canBuild, towerStats, waveInfo, startWave, overload, step, chooseReward, reroll, serialize, deserialize, COMMANDERS, BIOMES, DIFFICULTIES, SPECIALIZATIONS, RELICS, chooseSpecialization, castSkill, chooseRelic } from '../src/engine.mjs';

test('all 81 terrain combinations produce connected, in-bounds routes to the core', () => {
  for (let n = 0; n < 81; n++) {
    const g = createGame(n + 1); let combination = n;
    for (let i = 0; i < 4; i++) {
      g.phase = 'expand';
      const type = ['gorge', 'mine', 'bog'][combination % 3]; combination = Math.floor(combination / 3);
      assert.equal(expand(g, type), true);
      for (const route of g.routes) {
        assert.equal(route[0].x, 17 - 4 * (i + 1));
        assert.deepEqual(route.at(-1), { x: 21, y: 7 });
        for (let j = 0; j < route.length; j++) {
          const p = route[j];
          assert.ok(p.x >= 0 && p.x < COLS && p.y >= 0 && p.y < ROWS);
          assert.ok(g.cells[p.y * COLS + p.x].road);
          if (j) assert.equal(Math.abs(p.x - route[j - 1].x) + Math.abs(p.y - route[j - 1].y), 1);
        }
      }
    }
    assert.equal(g.frontier, 1);
    assert.equal(expand(g, 'mine'), false);
  }
});

test('construction, move, upgrade and salvage preserve resource and module accounting', () => {
  const g = createGame(41); expand(g, 'bog');
  const initialGold = g.gold;
  assert.equal(build(g, 'bolt', 21, 7), null);
  assert.equal(build(g, 'bolt', 0, 0), null);
  assert.equal(build(g, 'bolt', -1, 6), null);
  const a = g.cells.find(c => canBuild(g, c.x, c.y));
  const t = build(g, 'bolt', a.x, a.y);
  assert.equal(g.gold, initialGold - t.spent);
  assert.equal(build(g, 'bolt', a.x, a.y), null);
  assert.equal(equip(g, t.id, 'scope'), true);
  assert.equal(equip(g, t.id, 'scope'), false);
  assert.equal(upgrade(g, t.id), true);
  assert.equal(g.gold, initialGold - t.spent);
  const b = g.cells.find(c => canBuild(g, c.x, c.y));
  assert.equal(moveTower(g, t.id, b.x, b.y), true);
  assert.equal(sell(g, t.id), true);
  assert.equal(g.gold, initialGold - t.spent + Math.floor(t.spent * .8));
  assert.deepEqual(g.inventory, ['scope']);
  assert.equal(g.towers.length, 0);
});

test('terrain tradeoffs and module stats are functional', () => {
  const gorge = createGame(1); expand(gorge, 'gorge');
  const c = gorge.cells.find(c => c.terrain === 'gorge' && canBuild(gorge, c.x, c.y));
  const t = build(gorge, 'bolt', c.x, c.y);
  const baseStats = towerStats(gorge, t);
  gorge.inventory.push('rapid'); equip(gorge, t.id, 'rapid'); equip(gorge, t.id, 'scope');
  assert.ok(Math.abs(towerStats(gorge, t).damage / baseStats.damage - .9) < 1e-10);
  assert.ok(Math.abs(towerStats(gorge, t).range - baseStats.range - .9) < 1e-10);
  assert.ok(Math.abs(towerStats(gorge, t).interval - baseStats.interval / 1.35) < 1e-10);
  const mine = createGame(1); expand(mine, 'mine');
  const bog = createGame(1); expand(bog, 'bog');
  assert.equal(mine.routes.length, 2);
  assert.ok(waveInfo(mine).count > waveInfo(bog).count);
  assert.ok(waveInfo(mine).reward > waveInfo(bog).reward);
});

test('rewards and limited rerolls cannot be farmed outside their phase', () => {
  const g = createGame(5);
  assert.equal(chooseReward(g, 'salvage'), false);
  assert.equal(reroll(g), false);
  g.phase = 'reward';
  assert.equal(reroll(g), true); assert.equal(new Set(g.offers).size, 3);
  assert.equal(reroll(g), true); assert.equal(reroll(g), false);
  const module = g.offers[0]; assert.equal(chooseReward(g, module), true);
  assert.ok(g.inventory.includes(module)); assert.equal(chooseReward(g, module), false);
});

test('combat restrictions, overload cooldown and an undefended defeat', () => {
  const g = createGame(7); expand(g, 'mine');
  const c = g.cells.find(c => canBuild(g, c.x, c.y));
  const t = build(g, 'bolt', c.x, c.y);
  startWave(g);
  assert.equal(upgrade(g, t.id), false); assert.equal(sell(g, t.id), false); assert.equal(equip(g, t.id, 'scope'), false);
  assert.equal(overload(g), true); assert.equal(overload(g), false);
  g.towers = []; // Explicitly exercise a lost core with no damage sources.
  let frames = 0;
  while (!['lost', 'won'].includes(g.phase) && frames++ < 200000) {
    if (g.phase === 'reward') chooseReward(g, 'salvage');
    if (g.phase === 'relic') chooseRelic(g, g.relicOffers[0]);
    if (g.phase === 'expand') expand(g, 'mine');
    if (g.phase === 'build') startWave(g);
    step(g, 1 / 30);
  }
  assert.equal(g.phase, 'lost'); assert.equal(g.health, 0);
  assert.ok(Object.keys(g.escaped).length > 0);
});

test('mid-wave save restores deterministic combat and ignores transient visual effects', () => {
  const g = createGame(88); expand(g, 'gorge');
  build(g, 'mortar', 16, 6); build(g, 'bolt', 18, 6); startWave(g);
  for (let i = 0; i < 250; i++) step(g, 1 / 60);
  const loaded = deserialize(serialize(g)); assert.ok(loaded);
  for (let i = 0; i < 3000; i++) { step(g, 1 / 60); step(loaded, 1 / 60); }
  assert.equal(serialize(g), serialize(loaded));
  assert.equal(deserialize('broken'), null);
  assert.equal(deserialize('{"version":99}'), null);
});

// Use a legal heuristic player: it spends only earned resources and receives actual rewards.
export function autoPlay(seed, terrain = 'gorge', options = {}) {
  const g = createGame(seed, options), report = [];
  function prepare() {
    for (let attempt = 0; attempt < 30; attempt++) {
      const type = g.towers.length % 5 === 2 ? 'frost' : g.towers.length % 3 === 0 ? 'mortar' : 'bolt';
      const candidates = g.cells.filter(c => canBuild(g, c.x, c.y));
      const scored = candidates.map(c => {
        let coverage = 0;
        for (const route of g.routes) for (let i = 0; i < route.length; i++) {
          const p = route[i], dist = Math.hypot(c.x - p.x, c.y - p.y);
          if (dist < TOWERS[type].range - .2) coverage += (i / route.length + .5) / g.routes.length;
        }
        if (c.terrain === 'gorge') coverage *= 1.2;
        return { c, coverage };
      }).sort((a, b) => b.coverage - a.coverage);
      if (g.towers.length < 7 && scored[0] && g.gold >= TOWERS[type].cost) {
        build(g, type, scored[0].c.x, scored[0].c.y);
      } else {
        const target = g.towers.filter(t => t.level < 3 && t.type !== 'frost').sort((a, b) => a.level - b.level)[0];
        if (target && g.gold >= 35 * target.level) upgrade(g, target.id);
        else if (scored[0] && g.gold >= TOWERS[type].cost) build(g, type, scored[0].c.x, scored[0].c.y);
        else break;
      }
    }
    for (const module of [...g.inventory]) {
      const candidates = g.towers.filter(t => t.modules.length < 2 && !t.modules.includes(module));
      candidates.sort((a, b) => (b.type === 'mortar' ? 2 : b.type === 'bolt' ? 1 : 0) - (a.type === 'mortar' ? 2 : a.type === 'bolt' ? 1 : 0));
      if (candidates[0]) equip(g, candidates[0].id, module);
    }
  }
  let frames = 0;
  while (!['lost', 'won'].includes(g.phase) && frames++ < 100000) {
    if (g.phase === 'expand') expand(g, Array.isArray(terrain) ? terrain[g.stage] : terrain);
    if (g.phase === 'reward') {
      report.push({ wave: g.wave, hp: g.health, gold: g.gold, towers: g.towers.length });
      const priority = ['shatter', 'burn', 'chain', 'pierce', 'rapid', 'scope', 'push', 'bounty'];
      chooseReward(g, priority.find(m => g.offers.includes(m)));
    }
    if (g.phase === 'relic') chooseRelic(g, g.relicOffers[0]);
    if (g.phase === 'build') { prepare(); startWave(g); }
    if (g.phase === 'combat') {
      if ((g.enemies.length > 5 || g.bossWarning) && g.overloadCooldown <= 0) overload(g);
      if (g.enemies.length > 3 && g.skillCooldown <= 0) {
        const target = g.enemies[Math.floor(g.enemies.length / 2)];
        castSkill(g, target.x, target.y);
      }
      step(g, 1 / 30);
    }
  }
  return { g, report, frames };
}

test('a legal strategy can complete all twelve waves including the boss', () => {
  const { g, frames } = autoPlay(491827, ['gorge', 'bog', 'mine', 'gorge']);
  assert.ok(frames < 100000, 'simulation terminates');
  assert.equal(g.phase, 'won', `reached wave ${g.wave} with ${g.health} HP`);
  assert.equal(g.wave, 12); assert.ok(g.kills > 100); assert.ok(g.towers.length > 3);
  assert.equal(g.relics.length, 3);
});

test('each tower has two paid, exclusive specializations available only after upgrading', () => {
  assert.equal(Object.keys(TOWERS).length, 6);
  for (const type of Object.keys(TOWERS)) {
    const branches = SPECIALIZATIONS[type];
    assert.equal(branches.length, 2, `${type} has two distinct choices`);
    assert.notEqual(branches[0].id, branches[1].id);
    for (const branch of branches) {
      const g = createGame(212); expand(g, 'gorge');
      const c = g.cells.find(c => canBuild(g, c.x, c.y));
      const t = build(g, type, c.x, c.y);
      assert.equal(chooseSpecialization(g, t.id, branch.id), false, 'level one is not eligible');
      g.gold = 1000; // Isolated transaction fixture, not a balance simulation.
      upgrade(g, t.id);
      const before = g.gold;
      assert.equal(chooseSpecialization(g, t.id, 'missing'), false);
      assert.equal(g.gold, before);
      assert.equal(chooseSpecialization(g, t.id, branch.id), true, `${type}/${branch.id}`);
      assert.equal(g.gold, before - branch.cost);
      const paid = g.gold;
      assert.equal(chooseSpecialization(g, t.id, branch.id), false);
      assert.equal(chooseSpecialization(g, t.id, branches.find(b => b.id !== branch.id).id), false);
      assert.equal(g.gold, paid, 'rejected specialization must not spend resources');
    }
  }
});

test('commander skills reject invalid targets and enforce cooldown without removing the run choice', () => {
  assert.equal(Object.keys(COMMANDERS).length, 3);
  for (const commander of Object.keys(COMMANDERS)) {
    const g = createGame(302, { commander }); expand(g, 'gorge');
    const support = build(g, 'bolt', 14, 6);
    support.cooldown = 100;
    assert.equal(g.commander, commander);
    assert.equal(castSkill(g, 17, 7), false, 'cannot cast during preparation');
    startWave(g);
    for (const [x, y] of [[-1, 7], [COLS, 7], [17, ROWS], [NaN, 7], [17, Infinity], [0, 7]]) {
      assert.equal(castSkill(g, x, y), false, 'outside map or unexplored target rejected');
      assert.equal(g.skillCooldown, 0);
    }
    for (let n = 0; n < 45; n++) step(g, 1 / 60);
    const target = g.enemies[0]; assert.ok(target, 'a legal visible target spawned');
    const initialHp = target.hp;
    if (commander === 'engineer') { target.shield = 40; support.disabled = 3; }
    assert.equal(castSkill(g, target.x, target.y), true);
    if (commander === 'warden') { assert.ok(target.stun > 0); assert.ok(g.zones.some(z => z.kind === 'frost')); }
    if (commander === 'pyromancer') { assert.ok(target.hp < initialHp); assert.ok(g.zones.some(z => z.kind === 'fire')); }
    if (commander === 'engineer') { assert.equal(target.shield, 0); assert.ok(target.stun > 0); assert.equal(support.disabled, 0); assert.equal(support.cooldown, 0); }
    const cooldown = g.skillCooldown; assert.ok(cooldown > 0);
    assert.equal(castSkill(g, target.x, target.y), false);
    assert.equal(g.skillCooldown, cooldown, 'rejected cast neither resets nor spends cooldown');
    step(g, 1 / 60);
    assert.ok(g.skillCooldown < cooldown);
  }
});

test('expedition settings change combat behavior and invalid options fall back safely', () => {
  assert.equal(Object.keys(BIOMES).length, 3); assert.equal(Object.keys(DIFFICULTIES).length, 3);
  const positions = {};
  for (const biome of ['forest', 'desert', 'tundra']) {
    const g = createGame(17, { biome }); expand(g, 'gorge');
    const t = build(g, 'bolt', 18, 4);
    positions[biome] = { interval: towerStats(g, t).interval };
    startWave(g);
    for (let n = 0; n < 60; n++) step(g, 1 / 60);
    positions[biome].progress = g.enemies[0].progress;
  }
  assert.ok(positions.desert.progress > positions.forest.progress);
  assert.ok(positions.tundra.progress < positions.forest.progress);
  assert.ok(positions.tundra.interval > positions.forest.interval);
  const health = {};
  for (const difficulty of ['story', 'standard', 'veteran']) {
    const g = createGame(17, { difficulty }); expand(g, 'gorge'); startWave(g);
    for (let n = 0; n < 45; n++) step(g, 1 / 60);
    health[difficulty] = g.enemies[0].maxHp;
  }
  assert.ok(health.story < health.standard); assert.ok(health.veteran > health.standard);
  const fallback = createGame(17, { commander: 'missing', biome: 'missing', difficulty: 'missing' });
  assert.ok(COMMANDERS[fallback.commander]); assert.ok(BIOMES[fallback.biome]); assert.ok(DIFFICULTIES[fallback.difficulty]);
});

test('milestone relic rewards are distinct, offered explicitly, and cannot be claimed twice', () => {
  const g = createGame(421);
  assert.equal(chooseRelic(g, Object.keys(RELICS)[0]), false);
  g.wave = 3; g.phase = 'reward'; g.offers = ['scope', 'burn', 'chain'];
  assert.equal(chooseReward(g, 'scope'), true);
  assert.equal(g.phase, 'relic');
  assert.equal(g.relicOffers.length, 3); assert.equal(new Set(g.relicOffers).size, 3);
  const notOffered = Object.keys(RELICS).find(id => !g.relicOffers.includes(id));
  assert.equal(chooseRelic(g, notOffered), false);
  const selected = g.relicOffers[0]; assert.equal(chooseRelic(g, selected), true);
  assert.equal(g.phase, 'expand'); assert.ok(g.relics.includes(selected));
  assert.equal(chooseRelic(g, selected), false);
  g.wave = 6; g.phase = 'reward'; g.offers = ['scope', 'burn', 'chain'];
  chooseReward(g, 'burn');
  assert.ok(!g.relicOffers.includes(selected), 'owned relics are not offered again');
});

test('new towers apply poison and support aura in combat rather than only changing labels', () => {
  const poison = createGame(30); expand(poison, 'gorge');
  const alchemist = build(poison, 'alchemist', 14, 6); assert.ok(alchemist);
  startWave(poison);
  for (let n = 0; n < 45; n++) step(poison, 1 / 60);
  assert.ok(poison.enemies.some(e => e.poison > 0 && e.poisonStacks > 0));
  const g = createGame(30); expand(g, 'gorge');
  const bolt = build(g, 'bolt', 18, 6); const before = towerStats(g, bolt).interval;
  const beacon = build(g, 'beacon', 19, 6); assert.ok(beacon);
  assert.ok(towerStats(g, bolt).interval < before, 'nearby support improves attack cadence');
  assert.equal(moveTower(g, beacon.id, 13, 5), true);
  assert.equal(towerStats(g, bolt).interval, before, 'moving away removes aura');
});

test('specialization branches create multishot, freezing, vulnerability, fire and longer chains', () => {
  function fixture(type, specialization) {
    const g = createGame(201); expand(g, 'gorge'); g.gold = 1000;
    const t = build(g, type, 15, 6); upgrade(g, t.id); chooseSpecialization(g, t.id, specialization);
    startWave(g);
    // Armored targets survive long enough to observe each branch in isolation.
    g.pending.forEach(e => { e.type = 'armor'; }); t.cooldown = 100;
    for (let n = 0; n < 300; n++) step(g, 1 / 60);
    return { g, t };
  }
  for (const [type, branch] of [['bolt', 'volley'], ['frost', 'glacier'], ['frost', 'rime'], ['mortar', 'napalm'], ['arc', 'tempest']]) {
    const { g, t } = fixture(type, branch);
    const hpBefore = new Map(g.enemies.map(e => [e.id, e.hp]));
    t.cooldown = 0; if (branch === 'glacier') t.shots = 2;
    step(g, 1 / 60);
    const damaged = g.enemies.filter(e => e.hp < hpBefore.get(e.id));
    if (branch === 'volley') assert.ok(damaged.length >= 3, 'one volley damages three distinct targets');
    if (branch === 'glacier') assert.ok(g.enemies.some(e => e.stun > 0), 'third attack freezes');
    if (branch === 'rime') assert.ok(g.enemies.some(e => e.vulnerable > 0), 'rime exposes a target to team damage');
    if (branch === 'napalm') assert.ok(g.zones.some(z => z.kind === 'fire' && z.owner === t.id && z.damage > 0));
    if (branch === 'tempest') assert.ok(damaged.length >= 6, 'one tempest discharge damages six targets');
  }
});

test('v0.2 saves preserve active commander fields, relics and specialized tower combat', () => {
  const g = createGame(123, { commander: 'pyromancer', biome: 'desert', difficulty: 'veteran' });
  expand(g, 'gorge'); g.gold = 1000;
  const t = build(g, 'mortar', 15, 6); upgrade(g, t.id); chooseSpecialization(g, t.id, 'napalm');
  g.relics = ['hourglass', 'longshot'];
  startWave(g); castSkill(g, 14, 7);
  for (let i = 0; i < 45; i++) step(g, 1 / 60);
  const loaded = deserialize(serialize(g)); assert.ok(loaded);
  assert.equal(loaded.commander, 'pyromancer'); assert.equal(loaded.towers[0].specialization, 'napalm');
  assert.ok(loaded.zones.length); assert.deepEqual(loaded.relics, g.relics);
  for (let i = 0; i < 1500; i++) { step(g, 1 / 60); step(loaded, 1 / 60); }
  assert.equal(serialize(g), serialize(loaded));
  const legacy = JSON.parse(serialize(g)); legacy.version = 1;
  assert.equal(deserialize(JSON.stringify(legacy)), null);
});

test('environment-specific boss phases trigger once per health threshold', () => {
  for (const biome of ['forest', 'desert', 'tundra']) {
    const g = createGame(208, { biome }); expand(g, 'gorge');
    g.wave = 11; startWave(g); g.pending = [{ type: 'boss', route: 0 }];
    for (let i = 0; i < 45; i++) step(g, 1 / 60);
    const boss = g.enemies[0]; assert.equal(boss.type, 'boss');
    const p = boss.progress; step(g, .01); const initialSpeed = (boss.progress - p) / .01;
    for (let phase = 1; phase <= 2; phase++) {
      boss.hp = boss.maxHp * (phase === 1 ? .6 : .25); boss.shield = 0;
      const before = boss.progress; step(g, .01);
      assert.equal(boss.bossPhase, phase);
      if (biome === 'forest') assert.equal(g.enemies.length, 1 + phase * 3);
      if (biome === 'tundra') assert.equal(boss.shield, 180);
      if (biome === 'desert') assert.ok((boss.progress - before) / .01 > initialSpeed);
      const enemies = g.enemies.length, shield = boss.shield;
      for (let n = 0; n < 20; n++) step(g, .01);
      assert.equal(boss.bossPhase, phase);
      assert.equal(g.enemies.length, enemies, 'reinforcements must not spawn each frame');
      assert.equal(boss.shield, shield, 'shield must not regenerate each frame');
    }
  }
});
