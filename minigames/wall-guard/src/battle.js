'use strict';
const UNITS = [
  {name:'步枪兵', role:'连射', cost:20, damage:11, delay:0.95},
  {name:'投弹兵', role:'范围', cost:28, damage:16, delay:2.4},
  {name:'炮兵', role:'破盾', cost:36, damage:34, delay:3.25},
  {name:'工程兵', role:'维修', cost:24, damage:0, delay:2.4}
];
const MAPS = [
  {name:'南门集市', setting:'均衡来袭', hp:1, routes:[1,0,2,1,0,2]},
  {name:'河湾渡口', setting:'左岸告急', hp:1.1, routes:[0,0,1,0,2,1]},
  {name:'钟楼长街', setting:'右翼重围', hp:1.18, routes:[2,1,2,0,2,0]}
];
const PERKS = [
  ['双响', '步枪兵命中时追加三成五伤害'], ['快装', '步枪兵射击间隔缩短'],
  ['长弹匣','步枪兵每击伤害增加'], ['碎片','投弹爆炸范围扩大'],
  ['黏土弹','被投弹击中的敌人减速'], ['重弹','炮兵伤害增加'],
  ['快炮','炮兵装填更快'], ['加固','三段城墙上限和耐久增加'],
  ['木工班','工兵单次修复增加'], ['军需车','立即获得 45 补给'],
  ['回收','每次击退多得 1 补给'], ['远望','守军更早发现远处敌人']
];
const ENEMIES=[
  {name:'漫步怪',hp:26,speed:0.044,power:4,sprite:4},
  {name:'快递怪',hp:18,speed:0.073,power:3,sprite:5},
  {name:'盾牌怪',hp:48,speed:0.036,power:6,sprite:6},
  {name:'攀墙怪',hp:28,speed:0.059,power:7,sprite:5},
  {name:'壮汉',hp:65,speed:0.037,power:8,sprite:4},
  {name:'破门王',hp:235,speed:0.029,power:15,sprite:7}
];
const FINAL_WAVE=6;
function rng(s){s.seed=(Math.imul(1664525,s.seed)+1013904223)>>>0;return s.seed/4294967296;}
function guard(type){return {type,level:1,cool:0,walk:0,from:-1,pulse:0};}
function newGame(map=0,seed=Date.now(),workshop=0){
  return {v:1,map,seed:seed>>>0,phase:'prep',wave:0,coins:55+workshop*4,
    walls:Array.from({length:3},()=>({level:1,max:100,hp:100})),
    slots:[guard(0),null,guard(1),null,guard(0),null],enemies:[],shots:[],
    perks:Array(12).fill(0),offers:[],focus:0,spawn:0,spawnTime:0,spawned:0,id:0,
    elapsed:0,kills:0,earned:0};
}
function waveStart(s){
  if(s.phase!=='prep'||s.wave>=FINAL_WAVE)return false;
  s.wave++;s.phase='battle';s.spawn=8+s.wave*4;s.spawned=0;s.spawnTime=0;return true;
}
function canOrder(s){return ['prep','battle'].includes(s.phase);}
function hire(s,slot,type){
  if(!canOrder(s)||!Number.isInteger(slot)||slot<0||slot>=6||s.slots[slot]||!UNITS[type]||s.coins<UNITS[type].cost)return false;
  s.coins-=UNITS[type].cost;s.slots[slot]=guard(type);return true;
}
function move(s,from,to){
  if(!canOrder(s)||!Number.isInteger(to)||to<0||to>5||from===to||!s.slots[from]||s.slots[from].walk>0||(s.slots[to]&&s.slots[to].walk>0))return false;
  [s.slots[from],s.slots[to]]=[s.slots[to],s.slots[from]];
  for(const [i,j] of [[from,to],[to,from]])if(s.slots[i]){s.slots[i].from=j;s.slots[i].walk=0.85;}
  return true;
}
function unitCost(u){return 12+10*u.level;}
function train(s,i){const u=s.slots[i];if(!canOrder(s)||!u||u.level>=4||s.coins<unitCost(u))return false;s.coins-=unitCost(u);u.level++;return true;}
function wallCost(w){return 25*w.level;}
function build(s,i){const w=s.walls[i];if(!canOrder(s)||!w||w.level>=3||s.coins<wallCost(w))return false;s.coins-=wallCost(w);w.level++;w.max+=45;w.hp=Math.min(w.max,w.hp+55);return true;}
function repair(s,i){const w=s.walls[i];if(!canOrder(s)||!w||w.hp>=w.max||s.coins<10)return false;s.coins-=10;w.hp=Math.min(w.max,w.hp+36);return true;}
function entryLane(s,n){
  const routes=MAPS[s.map].routes;
  const index=s.wave>=3&&n%8<4?Math.floor(n/8)+s.wave:n+s.wave;
  return routes[index%routes.length];
}
function spawn(s){
  const map=MAPS[s.map],n=s.spawned++;
  let type=n%5===1?1:0;
  if(s.wave>=2&&n%5===2)type=2;
  if(s.wave>=3&&n%6===3)type=3;
  if(s.wave>=4&&n%7===4)type=4;
  if(s.wave===FINAL_WAVE&&s.spawn===1)type=5;
  const lane=entryLane(s,n);
  const hp=Math.round(ENEMIES[type].hp*map.hp*(1+0.18*(s.wave-1)));
  s.enemies.push({id:++s.id,type,lane,p:0,dx:rng(s)*0.6-0.3,hp,max:hp,hit:0,slow:0,bite:0});
  s.spawn--;
}
function fire(s,u,i){
  const lane=Math.floor(i/2),spec=UNITS[u.type],k=s.perks;
  if(u.type===3){
    const w=s.walls[lane];if(w.hp>=w.max)return;
    w.hp=Math.min(w.max,w.hp+4+u.level*2+k[8]*4);u.pulse=0.35;u.cool=spec.delay;return;
  }
  let target=null,score=-Infinity;
  for(const e of s.enemies){
    if(e.hp<=0||Math.abs(e.lane-lane)>1||e.p<Math.max(0.02,(e.lane===lane?.22:.58)-0.08*k[11]))continue;
    const value=e.p+0.45*(lane===e.lane)+1.3*(e.id===s.focus);
    if(value>score){score=value;target=e;}
  }
  if(!target)return;
  let dmg=spec.damage*(1+0.48*(u.level-1));
  if(u.type===0)dmg=dmg*(1+0.35*k[0])+4*k[2];
  if(u.type===2)dmg*=1+0.45*k[5];
  function hit(e,amount){e.hp-=e.type===2&&u.type===0?amount*0.55:amount;e.hit=0.18;if(u.type===1&&k[4])e.slow=1.6;}
  hit(target,dmg);
  if(u.type!==0)for(const e of s.enemies)if(e!==target&&e.lane===target.lane&&Math.abs(e.p-target.p)<0.09+(u.type===1?0.04*k[3]:0))hit(e,dmg*0.65);
  s.shots.push({i,type:u.type,lane:target.lane,dx:target.dx,p:target.p,t:0.25});
  u.pulse=0.18;u.cool=spec.delay/(1+0.17*u.level+(u.type===0?k[1]*0.35:u.type===2?k[6]*0.35:0));
}
function offer(s){
  const pool=PERKS.map((_,i)=>i);s.offers=[];
  while(s.offers.length<3)s.offers.push(pool.splice(Math.floor(rng(s)*pool.length),1)[0]);
  s.phase='choice';
}
function pick(s,k){
  if(s.phase!=='choice'||!s.offers.includes(k))return false;
  s.perks[k]++;if(k===9)s.coins+=45;
  if(k===7)for(const w of s.walls){w.max+=25;w.hp+=25;}
  s.offers=[];s.phase='prep';return true;
}
function tick(s,dt){
  if(!canOrder(s))return;
  for(const [i,u] of s.slots.entries())if(u){u.walk=Math.max(0,u.walk-dt);u.pulse=Math.max(0,u.pulse-dt);u.cool=Math.max(0,u.cool-dt);if(s.phase==='battle'&&!u.walk&&!u.cool)fire(s,u,i);}
  if(s.phase!=='battle')return;
  s.elapsed+=dt;s.spawnTime-=dt;if(s.spawn&&s.spawnTime<=0){spawn(s);s.spawnTime=s.wave>=3&&s.spawned%8<4?.72:1.55+.3*rng(s);}
  for(const e of s.enemies){
    if(e.hp<=0){s.kills++;s.coins+=2+s.perks[10];continue;}
    const spec=ENEMIES[e.type];e.hit=Math.max(0,e.hit-dt);e.slow=Math.max(0,e.slow-dt);
    if(e.p<1){e.p=Math.min(1,e.p+dt*spec.speed*(e.slow>0?0.5:1));continue;}
    e.bite-=dt;if(e.bite<=0){const w=s.walls[e.lane];w.hp=Math.max(0,w.hp-spec.power);e.bite=1.5;if(w.hp===0){s.phase='loss';s.earned=Math.max(1,s.wave-1);break;}}
  }
  s.enemies=s.enemies.filter(e=>e.hp>0);
  s.shots=s.shots.filter(v=>(v.t-=dt)>0);
  if(s.phase==='battle'&&s.spawn===0&&s.enemies.length===0){
    s.coins+=14;s.shots=[];s.focus=0;
    if(s.wave===FINAL_WAVE){s.phase='win';s.earned=8+s.map*2;}
    else if(s.wave%2===0)offer(s);else s.phase='prep';
  }
}
module.exports={UNITS,MAPS,PERKS,ENEMIES,FINAL_WAVE,newGame,entryLane,waveStart,hire,move,unitCost,train,wallCost,build,repair,pick,tick};
