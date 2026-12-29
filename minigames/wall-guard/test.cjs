'use strict';
const assert=require('node:assert/strict');
const test=require('node:test');
const path=require('node:path');
const fs=require('node:fs');
const vm=require('node:vm');
const B=require('./src/battle');
const {createApp}=require('./src/app');
const release=path.resolve(__dirname,'../../dist/wall-guard-v0.1.0');
const key='wallguard.campaign.v1';
const store=()=>new Map();
function canvas(){
  const noop=()=>{};
  const ctx=new Proxy({}, {get:(obj,k)=>k in obj?obj[k]:noop});
  return {getContext:()=>ctx};
}
function session(storage){
  let phase;
  const app=createApp({canvas:canvas(),size:()=>({width:390,height:760,ratio:1}),load:()=>{},
    read:k=>storage.get(k),write:(k,v)=>storage.set(k,v),status:value=>{phase=value;}});
  const touch=(x,y,ex=x,ey=y)=>{app.pointer('start',x,y);app.pointer('end',ex,ey);};
  return {app,touch,phase:()=>phase,data:()=>JSON.parse(storage.get(key))};
}
test('三张地图均可用正常招募、升级与增援通关，所有敌类可见',()=>{
  for(let map=0;map<3;map++){
    const s=B.newGame(map,14),seen=new Set(),choices=[];
    for(let frame=0;frame<18000;frame++){
      if(s.phase==='prep'){
        for(const [i,t] of [[3,2],[1,0],[5,3]])B.hire(s,i,t);
        for(const i of [3,2,4,0,1])if(s.slots[i])B.train(s,i);
        B.waveStart(s);
      }
      if(s.phase==='choice'){choices.push(s.wave);assert.equal(new Set(s.offers).size,3);B.pick(s,s.offers[0]);}
      for(const e of s.enemies)seen.add(e.type);
      B.tick(s,.05);
      if(['win','loss'].includes(s.phase))break;
    }
    assert.equal(s.phase,'win',B.MAPS[map].name);assert.deepEqual(choices,[2,4]);assert.equal(seen.size,6);
    console.log(B.MAPS[map].name+' 通关战斗用时 '+Math.round(s.elapsed)+' 秒');
  }
});
test('开局兵额、资源、移动停火、墙段维修及上限',()=>{
  const s=B.newGame();assert.equal(s.slots.filter(Boolean).length,3);
  assert.equal(B.hire(s,0,0),false);assert.equal(B.hire(s,1,3),true);
  assert.equal(s.coins,31);assert.equal(B.build(s,0),true);assert.equal(s.walls[0].max,145);
  s.coins=200;assert.equal(B.repair(s,0),false);s.walls[0].hp=30;
  assert.equal(B.repair(s,0),true);assert.equal(s.walls[0].hp,66);
  assert.equal(B.move(s,0,2),true);assert.equal(B.move(s,2,4),false);
  B.waveStart(s);s.enemies.push({id:30,type:1,hp:50,max:50,lane:0,p:1,dx:0,bite:10,hit:0,slow:0});
  B.tick(s,.1);assert(!s.shots.some(shot=>shot.i===0||shot.i===2));
  assert(s.walls[0].hp>66);assert.equal(s.walls[1].hp,100);
});
test('点击招兵、拖动换位，切后台与跨进程读档均保持战况',()=>{
  const memory=store(),a=session(memory);
  a.touch(194,630);a.touch(103,430);a.touch(240,580);assert.equal(a.data().run.slots[1].type,2);
  a.touch(103,430,350,430);assert.equal(a.data().run.slots[5].type,2);
  a.touch(190,720);a.app.frame(0);a.app.frame(100);a.app.hide();
  const saved=a.data().run;assert.equal(saved.wave,1);assert.equal(saved.enemies.length,1);
  a.app.frame(5000);a.app.show();assert.equal(a.phase(),'paused');assert.deepEqual(a.data().run,saved);
  const b=session(memory);b.touch(195,630);assert.equal(b.phase(),'battle');assert.deepEqual(b.data().run.enemies,saved.enemies);
});
test('结算与营地奖励一同落盘，重载和再开不会重复发放',()=>{
  const memory=store(),s=B.newGame(0,9);s.wave=6;s.phase='battle';s.spawn=0;
  memory.set(key,JSON.stringify({v:1,shop:0,materials:0,run:s}));
  const a=session(memory);a.touch(190,630);a.app.frame(10);assert.equal(a.phase(),'win');
  assert.equal(a.data().materials,8);assert.equal(a.data().run,null);a.app.frame(100);
  const b=session(memory);b.touch(180,700);assert.equal(b.data().shop,1);assert.equal(b.data().materials,0);
  b.touch(170,630);assert.equal(b.data().run.coins,59);assert.equal(b.data().best[0],6);
});
test('失守流程可重开，损坏存档可回到营地',()=>{
  const memory=store();memory.set(key,'{"oops"');assert.equal(session(memory).phase(),'home');
  const s=B.newGame();s.wave=3;s.phase='battle';s.walls[1].hp=1;s.slots.fill(null);
  s.enemies.push({id:7,type:1,p:1,dx:0,lane:1,hp:20,max:20,bite:0,hit:0,slow:0});
  memory.set(key,JSON.stringify({v:1,run:s}));const a=session(memory);
  a.touch(190,630);a.app.frame(0);assert.equal(a.phase(),'loss');assert.equal(a.data().materials,2);
  a.touch(195,467);a.touch(190,630);assert.equal(a.phase(),'prep');assert.equal(a.data().run.wave,0);
});
test('撤退需要二次确认，结束后能选择其他街区',()=>{
  const a=session(store());a.touch(195,630);a.touch(354,33);a.touch(195,503);
  a.touch(195,384);assert.equal(a.phase(),'paused');assert(a.data().run);
  a.touch(195,503);a.touch(195,461);assert.equal(a.phase(),'home');assert.equal(a.data().run,null);
  a.touch(345,557);a.touch(195,630);assert.equal(a.data().run.map,1);
});
function platform(name){
  const directory=path.join(release,name),storage=store(),ev={},frames=[],images=[];
  const api={createCanvas:canvas,getSystemInfoSync:()=>({windowWidth:390,windowHeight:760,pixelRatio:1}),
    createImage:()=>({set src(name){assert(fs.statSync(path.join(directory,name)).size>0);images.push(name);this.width=1024;this.height=512;this.onload();}}),
    getStorageSync:k=>storage.get(k),setStorageSync:(k,v)=>storage.set(k,v)};
  for(const e of ['TouchStart','TouchMove','TouchEnd','TouchCancel','Hide','Show','WindowResize'])api['on'+e]=cb=>{ev[e]=cb;};
  let visits=0;
  if(name==='douyin'){
    api.checkScene=options=>options.success({isExist:true});
    api.navigateToScene=options=>{assert.equal(options.scene,'sidebar');visits++;};
  }
  const context=vm.createContext({[name==='wechat'?'wx':'tt']:api,requestAnimationFrame:cb=>frames.push(cb)});
  const cache=new Map();
  function load(file){
    if(!path.extname(file))file+='.js';if(cache.has(file))return cache.get(file).exports;
    const m={exports:{}};cache.set(file,m);
    const fn=vm.runInContext('(function(require,module){'+fs.readFileSync(file,'utf8')+'\n})',context);
    fn(id=>load(path.resolve(path.dirname(file),id)),m);return m.exports;
  }
  load(path.join(directory,'game.js'));
  function tap(x,y){const e={changedTouches:[{identifier:9,clientX:x,clientY:y}]};ev.TouchStart(e);ev.TouchEnd(e);}
  return {ev,frames,images,tap,visits:()=>visits,data:()=>JSON.parse(storage.get(key))};
}
for(const name of ['wechat','douyin'])test(name+' 构建包从 game.js 启动、加载包内美术、保存和暂停',()=>{
  const p=platform(name);assert.equal(p.images.length,2);assert.equal(p.frames.length,1);
  p.tap(190,630);p.tap(190,719);p.frames.shift()(0);p.ev.Hide();assert.equal(p.data().run.wave,1);
  p.ev.Show({});p.ev.WindowResize();p.tap(190,350);p.tap(350,35);p.tap(195,428);
  assert.equal(p.data().run.phase,'battle');
});
test('抖音侧边栏真实入口参数与普通返回分开，奖励一次',()=>{
  const p=platform('douyin');p.tap(190,190);p.tap(190,414);assert.equal(p.visits(),1);
  p.ev.Hide();p.ev.Show({scene:'011001'});p.tap(190,414);assert.equal(p.visits(),2);
  p.ev.Hide();p.ev.Show({launch_from:'homepage',location:'sidebar_card'});p.tap(190,414);
  assert.equal(p.data().materials,3);p.ev.Show({scene:'261036'});p.tap(190,190);p.tap(190,414);assert.equal(p.data().materials,3);
});
