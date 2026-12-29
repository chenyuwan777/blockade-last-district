'use strict';
const {UNITS, MAPS, PERKS, ENEMIES, FINAL_WAVE, entryLane, unitCost, wallCost} = require('./battle');
const W = 390, H = 760;
const lanes = ['西墙','南门','东墙'];
const ink = '#322e26', paper = '#f7e9c9', red = '#9c432e', blue = '#355569';
const unitColors = ['#627e97','#a55936','#814e39','#978145'];
const slotX = i => 32.5 + 65*i;
function enemyPoint(e) {
  const spread = 0.49+0.51*e.p;
  return {x:195+((e.lane-1)*117+e.dx*95)*spread, y:128+e.p*278};
}
function rect(c,x,y,w,h,fill) {c.fillStyle=fill;c.fillRect(x,y,w,h);}
function line(c,x,y,x2,y2,color,width=1) {
  c.beginPath();c.moveTo(x,y);c.lineTo(x2,y2);c.strokeStyle=color;c.lineWidth=width;c.stroke();
}
function oval(c,x,y,rx,ry,color) {
  c.save();c.translate(x,y);c.scale(rx,ry);c.beginPath();c.arc(0,0,1,0,Math.PI*2);c.fillStyle=color;c.fill();c.restore();
}
function panel(c,x,y,w,h,color,r=7) {
  const q=Math.min(r,w/2,h/2);
  c.beginPath();c.moveTo(x+q,y);c.lineTo(x+w-q,y);c.quadraticCurveTo(x+w,y,x+w,y+q);
  c.lineTo(x+w,y+h-q);c.quadraticCurveTo(x+w,y+h,x+w-q,y+h);c.lineTo(x+q,y+h);
  c.quadraticCurveTo(x,y+h,x,y+h-q);c.lineTo(x,y+q);c.quadraticCurveTo(x,y,x+q,y);
  c.fillStyle=color;c.fill();
}
function label(c,str,x,y,size,color=ink,align='left',bold=false) {
  c.font=(bold?'bold ':'')+size+'px "PingFang SC","Microsoft YaHei",sans-serif';
  c.fillStyle=color;c.textAlign=align;c.textBaseline='middle';c.fillText(String(str),x,y);
}
function picture(c,img,n,x,foot,h) {
  if(!img||!img.width) {
    oval(c,x,foot-h*.36,h*.23,h*.32,unitColors[n]||'#657049');
    oval(c,x,foot-h*.72,h*.19,h*.21,n<4?'#dcb07a':'#8f9a67');return;
  }
  const w=img.width/4, sh=img.height/2;
  c.drawImage(img,n%4*w,Math.floor(n/4)*sh,w,sh,x-h/2,foot-h,h,h);
}
function wall(c,w,lane,selected) {
  const x=lane*130, timber=w.level===1, metal=w.level===3;
  const cap=timber?'#ae794b':metal?'#a5a596':'#d2bc92';
  rect(c,x,404,130,58,timber?'#825432':'#9d896e');
  rect(c,x,435,130,27,timber?'#68432c':'#786c5a');
  if(timber) {
    for(let j=0;j<9;j++){let a=x+j*15;line(c,a,405,a,459,'#553b2a',2);line(c,a+5,417,a+4,443,'#986949');}
    line(c,x+2,451,x+128,414,'#ba8957',5);
  } else {
    for(let j=0;j<3;j++){line(c,x,416+j*14,x+130,416+j*14,'#776a59',1.5);
      for(let k=0;k<4;k++){const a=x+((j%2)*17+k*36);line(c,a,404+j*14,a,416+j*14,'#776a59',1.5);}}
  }
  for(let j=0;j<5;j++){const a=x+3+j*26;panel(c,a,393,18,18,cap,2);rect(c,a,406,18,4,'#624b3c');}
  if(metal)for(const a of [x+14,x+110]){rect(c,a,405,7,50,'#495253');oval(c,a+3.5,413,1.6,1.6,'#e0c69c');}
  rect(c,x,460,130,7,'#50493c');
  if(w.hp<w.max*.65){line(c,x+62,406,x+57,422,'#4c392e',2);line(c,x+57,422,x+66,428,'#4c392e',2);}
  panel(c,x+5,469,120,30,selected?'#384e51':'#423b31',4);
  label(c,lanes[lane]+'  '+Math.ceil(w.hp)+'/'+w.max,x+65,480,11,paper,'center',true);
  rect(c,x+14,490,102,3,'#736f5d');rect(c,x+14,490,102*w.hp/w.max,3,w.hp<w.max*.35?'#e8825d':'#aaba7a');
}
function world(c,ui,s,images) {
  const t=ui.clock;
  if(images.field&&images.field.width)c.drawImage(images.field,0,0,W,590);
  else {rect(c,0,0,W,590,'#c1b475');rect(c,0,0,W,128,'#e7c88e');}
  if(s.map)rect(c,0,0,W,395,s.map===1?'rgba(67,103,130,0.13)':'rgba(153,88,62,0.13)');
  const sorted=s.enemies.slice().sort((a,b)=>a.p-b.p);
  for(const e of sorted) {
    const pos=enemyPoint(e), bob=Math.sin(t*8+e.id)*1.6;
    const h=(27+e.p*31)*(e.type===5?1.48:e.type===4?1.22:e.type===3?.88:1);
    oval(c,pos.x,pos.y,h*.3,h*.065,'rgba(54,45,30,.25)');
    picture(c,images.units,ENEMIES[e.type].sprite,pos.x+(e.hit>0?2:0),pos.y+bob,h);
    if(e.type===3||e.type===4){label(c,e.type===3?'攀':'重',pos.x+h*.27,pos.y-h*.72,10,'#493530','center',true);}
    if(e.hp<e.max||e.id===s.focus){rect(c,pos.x-13,pos.y-h-2,26,3,'#53443b');rect(c,pos.x-13,pos.y-h-2,26*e.hp/e.max,3,'#de8855');}
    if(e.id===s.focus)label(c,'⌖',pos.x,pos.y-h-11,18,'#9b2824','center',true);
  }
  s.walls.forEach((w,i)=>wall(c,w,i,ui.screen==='field'&&Math.floor(ui.slot/2)===i));
  for(let i=0;i<6;i++) {
    const u=s.slots[i], selected=i===ui.slot&&ui.screen==='field';
    const x=slotX(i);oval(c,x,453,25,5,selected?'#f4d488':'#554536');
    if(!u){label(c,'＋',x,434,22,'#d7bf95','center',true);continue;}
    const px=u.walk>0?x+(slotX(u.from)-x)*u.walk/.85:x;
    const bob=u.walk>0?Math.abs(Math.sin(u.walk*18))*4:u.pulse>0?3:0;
    picture(c,images.units,u.type,px,450-bob,56);
    if(u.type===3&&u.pulse>0)label(c,'＋',px+18,401,20,'#b6df9c','center',true);
    for(let k=0;k<u.level;k++)oval(c,px+(k-(u.level-1)/2)*6,457,2,2,'#f5ca70');
  }
  for(const shot of s.shots){
    const a=slotX(shot.i)+10,b=409,p=enemyPoint(shot),ty=p.y-17;
    c.save();c.globalAlpha=Math.min(1,shot.t*6);
    if(shot.type===0){line(c,a,b,p.x,ty,'#ffe29a',1.5);}
    else {const f=1-shot.t/.25;oval(c,a+(p.x-a)*f,b+(ty-b)*f-42*Math.sin(Math.PI*f),4,4,'#4f4235');if(f>.58)oval(c,p.x,ty,10*f,6*f,'#f9be64');}
    c.restore();
  }
}
function draw(c,ui,images,hit) {
  const s=ui.game, selected=ui.slot;
  function button(id,x,y,w,h,caption,fill=blue,fg='#fff3d5',disabled=false) {
    panel(c,x,y+2,w,h,'#594a39');panel(c,x,y,w,h,disabled?'#d4c6aa':fill);
    label(c,caption,x+w/2,y+h/2,14,disabled?'#685f50':fg,'center',true);
    if(!disabled)hit(id,x,y,w,h);
  }
  function sheet(y,height){panel(c,8,y+3,374,height,'#615743',12);panel(c,8,y,374,height,paper,12);}
  world(c,ui,s,images);
  if(ui.screen==='home') {
    rect(c,0,0,W,220,'rgba(51,49,39,.24)');
    label(c,'城墙守卫队',195,84,51,'#483c30','center',true);
    label(c,'城墙守卫队',195,81,51,'#fff0c8','center',true);
    label(c,'选择驻防街区',195,140,16,'#fff3d5','center',true);
    sheet(515,233);
    label(c,MAPS[s.map].name,195,548,27,ink,'center',true);
    label(c,MAPS[s.map].setting+'  ·  六波围城',195,577,14,'#685c47','center');
    if(!ui.saved){button('prev',23,537,44,43,'‹');button('next',323,537,44,43,'›');}
    button('start',29,603,332,54,ui.saved?'继续驻防 · 第 '+Math.max(1,s.wave)+' 波':'进城驻防',red);
    const p=ui.profile, cost=8*(p.shop+1);
    button('workshop',29,681,332,41,'军需所 '+p.shop+' 级  ·  '+p.materials+'/'+cost+' 木料'+(p.shop>=3?'  已满级':'  扩建'),blue,paper,p.shop>=3||p.materials<cost);
    label(c,ui.message||('扩建后，每局初始补给 +4  ·  本区最佳 '+p.best[s.map]+' 波'),195,736,12,ink,'center');
    if(ui.sidebar&&ui.sidebar.available){
      button('gift',115,172,160,42,p.claimed?'侧边栏补给已领':'侧边栏补给 · 3 木料',blue,paper,p.claimed);
      if(ui.gift){
        hit(null);rect(c,0,0,W,H,'rgba(30,34,30,.67)');sheet(220,310);
        label(c,'侧边栏补给',195,268,27,ink,'center',true);
        label(c,'从首页侧边栏找到《城墙守卫队》，',195,323,15,ink,'center');
        label(c,'回到营地即可领取一次 3 木料。',195,351,15,ink,'center');
        button('giftGo',39,390,312,48,ui.sidebar.fromSidebar?'领取 3 木料':'去首页侧边栏',red);
        button('giftClose',39,458,312,42,'返回营地');
      }
    }
    return;
  }
  panel(c,9,10,235,59,'#363d36',9);
  label(c,MAPS[s.map].name,20,28,17,paper,'left',true);
  label(c,(s.phase==='prep'?'待命':'守城')+'  '+s.wave+' / '+FINAL_WAVE+' 波',20,51,13,'#d4d6b6');
  label(c,'补给 '+s.coins,231,39,18,'#f6cd80','right',true);
  button('pause',332,12,48,46,'Ⅱ');
  if(s.phase==='battle') {
    panel(c,12,82,138,24,'rgba(48,53,40,.85)',5);
    label(c,'本波剩余  '+(s.spawn+s.enemies.length)+'  名',21,94,12,paper);
  }
  if(s.phase==='battle'&&s.spawn>0){
    const next=entryLane(s,s.spawned);
    panel(c,230,82,148,24,'rgba(76,54,39,.83)',5);
    label(c,'斥候  ·  '+lanes[next]+'方向来敌',304,94,12,paper,'center');
  }
  for(let i=0;i<6;i++)hit('slot'+i,65*i,388,65,80);
  for(let i=0;i<3;i++)hit('wall'+i,130*i,469,130,38);
  sheet(518,230);
  const u=s.slots[selected], w=s.walls[Math.floor(selected/2)];
  label(c,lanes[Math.floor(selected/2)]+' · '+(u?UNITS[u.type].name+'  Lv.'+u.level:'空哨位'),22,539,16,ink,'left',true);
  label(c,'招募 / 选空位',368,539,12,'#73654e','right');
  for(let i=0;i<4;i++) {
    const x=20+88*i, active=ui.recruit===i;
    panel(c,x,556,82,65,active?'#b36a3d':'#cbbb98',5);
    panel(c,x+2,558,78,61,active?'#f8d797':'#eee2c5',4);
    picture(c,images.units,i,x+20,599,39);
    label(c,UNITS[i].name,x+59,579,12,ink,'center',true);
    label(c,UNITS[i].role,x+59,598,11,'#6c5f4a','center');
    label(c,UNITS[i].cost+' 补给',x+41,610,11,ink,'center');
    hit('hire'+i,x,554,82,68);
  }
  button('train',20,631,111,37,u?(u.level>=4?'精锐满级':'升兵 '+unitCost(u)):'升兵',blue,paper,!u||u.level>=4||s.coins<unitCost(u));
  button('repair',140,631,101,37,'抢修 10',blue,paper,w.hp>=w.max||s.coins<10);
  button('build',250,631,115,37,w.level===3?'墙已加固':'筑墙 '+wallCost(w),blue,paper,w.level>=3||s.coins<wallCost(w));
  const hint=ui.message||(s.phase==='prep'?'拖动守军换哨；点空位后，可在下方招兵。':'点敌人集火；拖动城墙上的守军支援邻段。');
  label(c,hint,195,685,13,ink,'center');
  if(s.phase==='prep')button('wave',22,703,346,37,'迎战第 '+(s.wave+1)+' 波',red);
  else button('speed',22,703,346,37,'行军速度  ×'+ui.speed+'  ·  点击切换',blue);
  if(ui.drag&&ui.drag.moved&&ui.drag.slot>=0&&s.slots[ui.drag.slot]){
    c.save();c.globalAlpha=.8;picture(c,images.units,s.slots[ui.drag.slot].type,ui.drag.x,ui.drag.y+18,62);c.restore();
  }
  if(!ui.paused&&!['choice','win','loss'].includes(s.phase))return;
  hit(null);rect(c,0,0,W,H,'rgba(30,34,30,.66)');
  sheet(189,374);
  if(ui.paused){
    if(ui.retreat){
      label(c,'要撤出本次驻防吗？',195,266,24,ink,'center',true);
      label(c,'本局进度将结束，已入库的木料保留。',195,317,14,ink,'center');
      button('stay',45,358,300,52,'留在战场',blue);
      button('abandon',45,439,300,47,'确认撤回营地',red);
      return;
    }
    label(c,'守军待命',195,255,30,ink,'center',true);
    label(c,ui.message||'战况已暂停',195,297,14,ink,'center');
    button('resume',45,333,300,50,'返回战场',red);
    button('home',45,407,300,47,'保存并回营');
    button('retreat',75,487,240,37,'结束本局并重选街区','#776b58');
    return;
  }
  if(s.phase==='choice'){
    label(c,'军需车抵达',195,232,26,ink,'center',true);
    button('pause',320,205,42,38,'Ⅱ');
    label(c,'选择本局的一项增援',195,261,14,ink,'center');
    s.offers.forEach((id,i)=>{
      const y=288+79*i;panel(c,28,y,334,66,i===0?'#e2ca9c':'#e8d8b7',5);
      label(c,PERKS[id][0],42,y+20,17,ink,'left',true);label(c,PERKS[id][1],42,y+45,13,ink);
      hit('perk'+id,28,y,334,66);
    });return;
  }
  label(c,s.phase==='win'?'城门守住了':'城墙失守',195,261,32,ink,'center',true);
  label(c,'坚守 '+s.wave+' 波  ·  击退 '+s.kills+' 名',195,330,17,ink,'center');
  label(c,'本次带回 '+s.earned+' 木料',195,371,18,red,'center',true);
  button('finish',44,443,302,50,'回营整备',red);
}
module.exports={W,H,draw,enemyPoint};
