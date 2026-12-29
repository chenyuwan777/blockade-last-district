'use strict';
const B = require('./battle');
const {W,H,draw,enemyPoint} = require('./draw');
const STORE = 'wallguard.campaign.v1';
const integer = (v,min,max) => Number.isInteger(v)&&v>=min&&v<=max;
const numeric = (v,min,max) => Number.isFinite(v)&&v>=min&&v<=max;
function usable(s){
  if(!s||s.v!==1||!integer(s.map,0,2)||!integer(s.wave,0,6)||!['prep','battle','choice'].includes(s.phase))return false;
  if(!Array.isArray(s.slots)||s.slots.length!==6||!s.slots.every(u=>!u||(integer(u.type,0,3)&&integer(u.level,1,4)&&numeric(u.walk,0,1)&&integer(u.from,-1,5)&&numeric(u.cool,0,30)&&numeric(u.pulse,0,1))))return false;
  if(!Array.isArray(s.walls)||s.walls.length!==3||!s.walls.every(w=>w&&integer(w.level,1,3)&&numeric(w.max,1,2000)&&numeric(w.hp,0,w.max)))return false;
  if(!Array.isArray(s.enemies)||s.enemies.length>100||!s.enemies.every(e=>e&&integer(e.type,0,5)&&integer(e.lane,0,2)&&integer(e.id,1,1000000)&&numeric(e.p,0,1)&&numeric(e.dx,-.31,.31)&&numeric(e.max,1,10000)&&numeric(e.hp,0,e.max)&&[e.hit,e.slow,e.bite].every(Number.isFinite)))return false;
  if(!Array.isArray(s.perks)||s.perks.length!==12||!s.perks.every(k=>integer(k,0,6))||!Array.isArray(s.offers)||!s.offers.every(k=>integer(k,0,11)))return false;
  if(s.phase==='choice'&&(s.offers.length!==3||new Set(s.offers).size!==3))return false;
  return ['seed','coins','id','focus','kills','spawn','spawned','wave'].every(k=>integer(s[k],0,0xffffffff))&&Number.isFinite(s.spawnTime)&&numeric(s.elapsed,0,1e8);
}
function createApp(host) {
  const canvas=host.canvas,c=canvas.getContext('2d'),images={},boxes=[];
  const profile={materials:0,shop:0,claimed:false,best:[0,0,0]};
  let restored=null;
  try {
    const data=JSON.parse(host.read(STORE)||'null');
    if(data&&data.v===1){
      profile.claimed=data.claimed===true;
      if(integer(data.shop,0,3))profile.shop=data.shop;
      if(integer(data.materials,0,1e8))profile.materials=data.materials;
      if(Array.isArray(data.best)&&data.best.length===3&&data.best.every(n=>integer(n,0,6)))profile.best=data.best;
      if(usable(data.run)){restored=data.run;restored.shots=[];}
    }
  }catch(_){}
  const ui={screen:'home',game:restored||B.newGame(),saved:!!restored,profile,paused:false,slot:0,recruit:-1,
    sidebar:host.sidebar,gift:false,retreat:false,speed:1,clock:0,drag:null,message:'',messageTime:0};
  let width,height,ratio,scale,ox,oy,hidden=false,last=null,sinceSave=0;
  function tell(message){ui.message=message;ui.messageTime=3.2;}
  function save(){
    const run=ui.saved?ui.game:null;
    try {host.write(STORE,JSON.stringify({v:1,materials:profile.materials,shop:profile.shop,claimed:profile.claimed,best:profile.best,run}));}
    catch(_){tell('本机储存暂不可用，本局可以继续。');}
    sinceSave=0;
  }
  function resize(){
    const size=host.size();
    width=Math.max(1,size.width);height=Math.max(1,size.height);ratio=Math.min(2,size.ratio||1);
    const top=Math.min(height*.22,Math.max(0,size.top||0)),bottom=Math.min(height*.15,Math.max(0,size.bottom||0));
    scale=Math.min(width/W,(height-top-bottom)/H);ox=(width-scale*W)/2;oy=top+(height-top-bottom-scale*H)/2;
    canvas.width=Math.round(width*ratio);canvas.height=Math.round(height*ratio);
    ui.drag=null;
  }
  function render(){
    c.setTransform(1,0,0,1,0,0);c.fillStyle='#323b34';c.fillRect(0,0,canvas.width,canvas.height);
    c.setTransform(scale*ratio,0,0,scale*ratio,ox*ratio,oy*ratio);
    c.save();c.beginPath();c.rect(0,0,W,H);c.clip();boxes.length=0;
    draw(c,ui,images,(id,x,y,w,h)=>{if(id===null)boxes.length=0;else boxes.push({id,x,y,w,h});});
    c.restore();
    if(host.status)host.status(ui.screen==='home'?'home':ui.paused?'paused':ui.game.phase);
  }
  function finishPhase(previous){
    const s=ui.game;
    if(s.phase===previous)return;
    ui.recruit=-1;ui.message='';
    if(s.phase==='win'||s.phase==='loss'){
      ui.saved=false;profile.materials+=s.earned;
      profile.best[s.map]=Math.max(profile.best[s.map],s.phase==='win'?6:Math.max(0,s.wave-1));
    }
    save();
  }
  function frame(stamp){
    if(hidden){last=null;return;}
    const dt=last===null?0:Math.max(0,Math.min((stamp-last)/1000,.12));last=stamp;
    ui.clock+=dt;ui.messageTime-=dt;if(ui.messageTime<=0)ui.message='';
    if(ui.screen==='field'&&!ui.paused){
      const s=ui.game,prev=s.phase;
      B.tick(s,dt);
      if(ui.speed===2&&s.phase===prev)B.tick(s,dt);
      finishPhase(prev);
      if(s.phase==='battle'&&(sinceSave+=dt)>4)save();
    }
    render();
  }
  function act(id) {
    const s=ui.game,lane=Math.floor(ui.slot/2);
    if(id==='gift'){ui.gift=true;return;}
    if(id==='giftClose'){ui.gift=false;return;}
    if(id==='giftGo'){
      if(!ui.sidebar||!ui.sidebar.available||profile.claimed)return;
      if(ui.sidebar.fromSidebar){
        profile.claimed=true;profile.materials+=3;ui.gift=false;save();tell('侧边栏补给已入库，获得 3 木料。');
      } else {
        ui.sidebar.visit(()=>{ui.gift=false;tell('未能打开侧边栏，请稍后重试。');render();});
      }
      return;
    }
    if(id==='prev'||id==='next'){if(!ui.saved)ui.game=B.newGame((s.map+(id==='next'?1:2))%3);return;}
    if(id==='workshop'){
      const cost=8*(profile.shop+1);
      if(profile.shop<3&&profile.materials>=cost){profile.shop++;profile.materials-=cost;save();tell('扩建完成，下次出发增加初始补给。');}
      return;
    }
    if(id==='start'){
      if(!ui.saved)ui.game=B.newGame(s.map,Date.now(),profile.shop);
      ui.saved=true;ui.paused=false;ui.screen='field';ui.recruit=-1;save();return;
    }
    if(id==='pause'){ui.retreat=false;ui.paused=true;ui.recruit=-1;save();return;}
    if(id==='resume'){ui.retreat=false;ui.paused=false;ui.message='';return;}
    if(id==='retreat'){ui.retreat=true;return;}
    if(id==='stay'){ui.retreat=false;return;}
    if(id==='abandon'){
      if(!ui.paused||!ui.retreat)return;
      ui.saved=false;ui.retreat=false;id='finish';
    }
    if(id==='home'||id==='finish'){
      ui.screen='home';ui.paused=false;ui.slot=0;ui.speed=1;ui.recruit=-1;ui.message='';
      if(!ui.saved)ui.game=B.newGame(s.map);
      save();return;
    }
    if(id==='wave'){if(B.waveStart(s)){ui.message='';save();}return;}
    if(id==='speed'){ui.speed=ui.speed===1?2:1;return;}
    if(id.startsWith('perk')){if(B.pick(s,Number(id.slice(4)))){tell('增援已到位。');save();}return;}
    if(id.startsWith('slot')){
      ui.slot=Number(id.slice(4));
      if(ui.recruit>=0&&!s.slots[ui.slot])recruit(ui.recruit);
      else if(ui.recruit>=0)tell('点城墙上带 ＋ 的空哨位。');
      return;
    }
    if(id.startsWith('wall')){ui.slot=Number(id.slice(4))*2;ui.recruit=-1;return;}
    if(id.startsWith('hire')){
      const type=Number(id.slice(4));
      if(!s.slots[ui.slot])recruit(type);
      else if(!s.slots.includes(null)){ui.recruit=-1;tell('六个哨位已满，可升兵或拖动换位。');}
      else if(s.coins<B.UNITS[type].cost){ui.recruit=-1;tell('补给不足，击退敌人可以取得补给。');}
      else {ui.recruit=type;tell('为'+B.UNITS[type].name+'点选一个空哨位。');}
      return;
    }
    const changed=id==='train'?B.train(s,ui.slot):id==='repair'?B.repair(s,lane):id==='build'?B.build(s,lane):false;
    if(changed){ui.recruit=-1;tell({train:'守军完成训练。',repair:'城墙抢修完成。',build:'城墙加固完成。'}[id]);save();}
  }
  function recruit(type){
    if(B.hire(ui.game,ui.slot,type)){tell(B.UNITS[type].name+'已就位。');save();}
    else tell('补给不足，暂时无法招募。');
    ui.recruit=-1;
  }
  function findBox(x,y){
    for(let i=boxes.length-1;i>=0;i--){
      const b=boxes[i];if(x>=b.x&&x<b.x+b.w&&y>=b.y&&y<b.y+b.h)return b.id;
    }
    return '';
  }
  function pointer(kind,clientX,clientY){
    if(hidden)return;
    if(kind==='cancel'){ui.drag=null;return;}
    const x=(clientX-ox)/scale,y=(clientY-oy)/scale,id=findBox(x,y);
    if(kind==='start'){ui.drag={sx:x,sy:y,x,y,id,slot:id.startsWith('slot')?Number(id.slice(4)):-1,moved:false};return;}
    const d=ui.drag;if(!d)return;
    d.x=x;d.y=y;if(Math.hypot(x-d.sx,y-d.sy)>9)d.moved=true;
    if(kind!=='end')return;
    ui.drag=null;
    if(d.moved){
      if(d.slot>=0&&id.startsWith('slot')&&B.move(ui.game,d.slot,Number(id.slice(4)))){
        ui.slot=Number(id.slice(4));ui.recruit=-1;tell('守军正在换哨。');save();
      }
    } else if(id&&id===d.id){act(id);}
    else if(!id&&!d.id&&ui.screen==='field'&&!ui.paused&&ui.game.phase==='battle'){
      let closest=null,distance=35;
      for(const e of ui.game.enemies){const p=enemyPoint(e),dist=Math.hypot(x-p.x,y-(p.y-18));if(dist<distance){closest=e;distance=dist;}}
      if(closest){ui.game.focus=closest.id;tell('集火'+B.ENEMIES[closest.type].name);save();}
    }
    render();
  }
  function hide(){hidden=true;last=null;ui.drag=null;if(ui.screen==='field'&&ui.saved){ui.paused=true;save();}}
  function show(){hidden=false;last=null;resize();render();}
  resize();render();
  for(const [key,path] of Object.entries({units:'assets/units.png',field:'assets/field.jpg'}))
    host.load(path,img=>{images[key]=img;if(!hidden)render();});
  return {frame,resize:()=>{resize();render();},pointer,hide,show};
}
module.exports={createApp};
