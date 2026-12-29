'use strict';
const $=id=>document.getElementById(id);
const world=$('world'),marks=$('marks'),ctx=marks.getContext('2d'),map=$('map');
const names={police:'警署',warehouse:'物资仓',apartments:'公寓',market:'餐厅',clinic:'医疗站',power:'变电站',laundry:'洗衣店'};
const key=mode=>'blockade.phone.v1.'+mode;
let reviewOnly=false;
const storage=()=>reviewOnly?sessionStorage:localStorage;
let state,kind='move',reportTimer,zoomDistance=0,targets=[],xSize=1,ySize=1,ready=false;
const send=(op,params={})=>{if(ready)window.issueOrder(JSON.stringify({op,...params}));};
const write=(el,text)=>{if(el.textContent!==String(text))el.textContent=text;};
const visible=(el,show)=>{if(el.hidden===show)el.hidden=!show;};
const two=n=>String(n).padStart(2,'0');
const time=n=>two(Math.floor(n/60))+':'+two(n%60);
function read(mode){try{return storage().getItem(key(mode))||'';}catch{return '';}}
function updateSaves(){
  for(const button of document.querySelectorAll('[data-load]'))button.hidden=!read(button.dataset.load);
}
window.rememberGame=(mode,save)=>{
  try{if(save)storage().setItem(key(mode),save);else storage().removeItem(key(mode));}
  catch{flashReport('无法使用本机存储，请保持页面打开');}
  updateSaves();
};
window.flashReport=(msg)=>{
  clearTimeout(reportTimer);$('report').textContent=msg;$('report').hidden=false;
  reportTimer=setTimeout(()=>{$('report').hidden=true;},2450);
};
window.onGameReady=review=>{
  reviewOnly=review;
  ready=true;clearTimeout(loadTimer);updateSaves();
  $('loading').hidden=true;$('retry').hidden=true;$('choices').hidden=false;
};
const teams=[],members=[],floors=[];
for(let i=0;i<4;i++){
  const card=document.createElement('button');card.dataset.team=i;
  card.append(document.createElement('b'),document.createElement('small'));$('teams').append(card);teams.push(card);
  const row=document.createElement('div'),info=document.createElement('div'),help=document.createElement('button');
  info.append(document.createElement('span'),document.createElement('br'),document.createElement('small'));
  help.textContent='呼叫医疗';row.append(info,help);$('members').append(row);members.push({info,help});
  const floor=document.createElement('button');floor.dataset.floor=i;floor.textContent=(i+1)+'F';$('floors').append(floor);floors.push(floor);
}
function fit(){
  const w=Math.max(1,map.clientWidth),h=Math.max(1,map.clientHeight);
  if(xSize===w&&ySize===h)return;
  xSize=w;ySize=h;
  for(const canvas of [marks,world]){
    const ratio=Math.min(devicePixelRatio||1,canvas===marks?2:1.5);
    canvas.width=Math.round(w*ratio);canvas.height=Math.round(h*ratio);
  }
  ctx.setTransform(marks.width/w,0,0,marks.height/h,0,0);
  if(state?.live)draw(state);
}
new ResizeObserver(fit).observe(map);
window.addEventListener('resize',fit);
fit();
function point(p){return [p[0]*xSize,p[1]*ySize];}
function dot(pt,r,color,stroke='#172627'){
  const [x,y]=point(pt);
  ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fillStyle=color;ctx.fill();ctx.strokeStyle=stroke;ctx.lineWidth=1.2;ctx.stroke();
}
function label(pt,name,color,op,params,offset=0){
  const [x,base]=point(pt),y=base+offset;
  if(x<0||x>xSize||y<-8||y>ySize+8)return;
  ctx.font='bold 14px system-ui,sans-serif';
  const w=ctx.measureText(name).width+16;
  const cx=Math.min(xSize-w/2-1,Math.max(w/2+1,x));
  ctx.fillStyle='#0f1b1ef2';ctx.fillRect(cx-w/2,y-13,w,26);
  ctx.fillStyle=color;ctx.fillRect(cx-w/2,y+11,w,2);ctx.textAlign='center';ctx.textBaseline='middle';ctx.fillText(name,cx,y-1);
  targets.push({x:cx,y,w:Math.max(w,37),op,params});
}
function draw(s){
  ctx.clearRect(0,0,xSize,ySize);targets=[];
  if(s.path.length>1){
    ctx.strokeStyle='#ffe0a7';ctx.lineWidth=2.5;ctx.beginPath();ctx.setLineDash([2,5]);ctx.lineCap='round';
    s.path.forEach((p,i)=>i?ctx.lineTo(...point(p)):ctx.moveTo(...point(p)));ctx.stroke();ctx.setLineDash([]);
  }
  if(!s.room.id){
    for(const b of s.sites)label(b.pt,names[b.id]+(b.rescued?' ✓':''),b.safe?'#abdfc1':'#f8e5c3','inspect',{id:b.id});
    if(kind==='move'){
      const [x,y]=point(s.junction);ctx.strokeStyle='#ffd088';ctx.lineWidth=2;ctx.beginPath();ctx.arc(x,y,10,0,2*Math.PI);ctx.stroke();
      targets.push({x,y,w:39,op:'junction',params:{}});
      if(s.zoom>1.25)label(s.junction,'中央路口','#ffd088','junction',{},-28);
    }
  }else{
    for(const item of s.room.items)label(item.pt,'搜','#ffd574','search',{id:item.id});
  }
  for(const z of s.enemies)dot(z,3.7,'#f26051');
  for(const c of s.people)dot(c.pt,4.2,'#ffd67a');
  if(!s.room.id)for(const [i,t] of s.squads.entries()){
    if(!t.count)continue;
    const [x,y]=point(t.pt);
    ctx.fillStyle=t.color;ctx.strokeStyle=i===s.team?'#fff':'#17282c';ctx.lineWidth=i===s.team?2.5:1;
    ctx.beginPath();ctx.arc(x,y-9,10,0,2*Math.PI);ctx.fill();ctx.stroke();
    ctx.fillStyle='#172025';ctx.font='bold 13px system-ui';ctx.textAlign='center';ctx.textBaseline='middle';ctx.fillText(i+1,x,y-9);
  }
}
function showTeam(){
  const t=state.squads[state.team];
  write($('teamName'),t.name+' · '+t.count+' 人');
  write($('teamInfo'),t.location+'　'+t.action+'　药包 '+t.kits+'　手雷 '+t.grenades);
  write($('supply'),'公共库存　弹药 '+state.ammo+'　药品 '+state.meds+'　零件 '+state.parts);
  t.members.forEach((m,i)=>{
    const {info,help}=members[i];
    write(info.firstChild,m.name+'　'+m.rank+'　'+Math.max(0,m.hp)+' / '+m.max);
    write(info.lastChild,m.hp>0?m.task+'　弹药 '+m.ammo+' + '+m.reserve:'已阵亡');
    help.dataset.aid=m.id;visible(help,m.hp>0&&m.hp<m.max);
  });
}
function render(s){
  const end=!!s.result;
  visible($('home'),!s.live||end);visible($('choices'),!s.live);visible($('result'),end&&s.live);
  if(!s.live||end){
    if(end){write($('outcome'),s.phase==='victory'?'撤离成功':'行动中止');write($('summary'),s.result+'　击杀 '+s.kills);}
    $('roster').hidden=true;return;
  }
  const prep=s.phase==='preparation',run=$('run'),selected=s.squads[s.team];
  write($('clock'),time(s.time));write($('speed'),s.speed+'×');write($('wave'),s.paused?'已暂停':prep?'部署':'第 '+s.wave+' 波');
  write(run,prep?'开始行动':s.paused?'继续':'暂停');run.dataset.op=prep?'start':'pause';
  const alert=s.ready?'剩 '+time(Math.max(0,(s.trial?120:540)-s.time)):s.trial?'01:30 接应':'08:00 撤离';
  write($('objective'),s.trial?'诊所护送　'+s.rescued+'/3 已接应　'+alert:'搜救 '+s.rescued+'/12　'+(s.power?'供电正常':'待修电')+'　到场 '+s.evac+'　'+alert);
  s.squads.forEach((t,i)=>{
    const card=teams[i];card.style.setProperty('--team',t.color);card.classList.toggle('picked',i===s.team);
    write(card.firstChild,(i+1)+' '+t.name);write(card.lastChild,t.wounded?t.wounded+' 人受伤':t.count?t.count+'人 · '+t.action:'失联');
    card.lastChild.classList.toggle('hurt',!!t.wounded);
  });
  if(!$('roster').hidden)showTeam();
  const b=s.room;visible($('street'),!b.id);visible($('room'),!!b.id);
  if(b.id){
    write($('roomName'),b.name+' · '+b.title);
    visible($('floors'),b.floors>1);
    floors.forEach((btn,i)=>{visible(btn,i<b.floors);btn.classList.toggle('active',i===b.floor);});
    write($('roomInfo'),(b.secured?'已控制':'待控制')+' · 结构 '+b.hp+' · 门 '+b.door+(b.left?' · 待救 '+b.left+' 人':'')+(b.id==='power'?' · 零件 '+s.parts:''));
    write($('deploy'),(b.left?'搜救':'驻防')+' '+(b.floor+1)+'F');
    write($('repair'),b.id==='power'&&!s.power?'恢复供电':'修复');
    visible($('restock'),['clinic','police','warehouse'].includes(b.id));
  }else{
    const tip=s.trial&&s.people.some(p=>p.task.includes('躲避'))?'居民受到威胁，先清理附近感染者':s.trial&&s.people.length&&s.people.every(p=>p.task.includes('集合点'))?'居民已到路口，守到车队接应':s.trial&&s.time<5?'选 1 步枪队，开始行动后点「去路口」':prep?'点路面移动，点建筑查看楼层和任务':selected.action+' · '+s.info;
    write($('hint'),kind==='move'?tip:kind==='grenade'?'点目标投掷手雷，点手雷按钮取消':'点路面攻击前进，再点推进取消');
  }
  for(const btn of document.querySelectorAll('[data-kind]'))btn.classList.toggle('active',kind===btn.dataset.kind);
  draw(s);
}
window.receiveGame=data=>{state=JSON.parse(data);render(state);};
document.addEventListener('click',event=>{
  const el=event.target.closest('button');if(!el)return;
  if(el.id==='retry'){location.reload();return;}
  const d=el.dataset;
  if(d.new||d.load){
    const mode=d.new||d.load,stored=read(mode);
    if(d.new&&stored&&!confirm('新行动会替换这个模式的本机进度。继续吗？'))return;
    kind='move';send(d.new?'new':'load',{mode,data:d.load?stored:''});return;
  }
  if(!state)return;
  if(d.panel){$('roster').hidden=d.panel==='close';if(d.panel==='unit')showTeam();return;}
  if(d.kind){kind=kind===d.kind?'move':d.kind;render(state);return;}
  kind='move';
  if(d.team!==undefined)send('select',{team:Number(d.team)});
  else if(d.floor!==undefined)send('inspect',{id:state.room.id,floor:Number(d.floor)});
  else if(d.aid)send('aid',{member:d.aid});
  else if(d.op){if(el.closest('#roster'))$('roster').hidden=true;send(d.op);}
});
const touches=new Map();
let dragged=false,origin;
const range=()=>{const [a,b]=touches.values();return Math.hypot(a.x-b.x,a.y-b.y);};
map.addEventListener('pointerdown',e=>{
  if(e.target.closest('button')||!state?.live)return;
  map.setPointerCapture(e.pointerId);
  const p={x:e.clientX,y:e.clientY};
  touches.set(e.pointerId,p);
  if(touches.size===1){dragged=false;origin=p;}
  else{dragged=true;zoomDistance=range();}
});
map.addEventListener('pointermove',e=>{
  if(!touches.has(e.pointerId))return;
  const old=touches.get(e.pointerId),p={x:e.clientX,y:e.clientY};
  if(!dragged&&Math.hypot(p.x-origin.x,p.y-origin.y)<6)return;
  touches.set(e.pointerId,p);dragged=true;
  if(touches.size>1){
    const r=range();send('view',{factor:r/Math.max(1,zoomDistance)});zoomDistance=r;
  }else send('view',{dx:(p.x-old.x)/xSize,dy:(p.y-old.y)/xSize});
});
function release(e){
  if(!touches.delete(e.pointerId)||dragged||e.type!=='pointerup')return;
  const rect=map.getBoundingClientRect(),x=e.clientX-rect.left,y=e.clientY-rect.top;
  const hit=targets.filter(t=>Math.abs(t.x-x)<t.w/2&&Math.abs(t.y-y)<19).sort((a,b)=>Math.hypot(x-a.x,y-a.y)-Math.hypot(x-b.x,y-b.y))[0];
  const action=kind;kind='move';
  if(hit&&action==='move')send(hit.op,hit.params);else send('tap',{kind:action,x:x/rect.width,y:y/rect.height});
}
for(const name of ['pointerup','pointercancel','lostpointercapture'])map.addEventListener(name,release);
map.addEventListener('wheel',e=>{e.preventDefault();send('view',{factor:Math.exp(-e.deltaY*.002)});},{passive:false});
function suspend(){touches.clear();if(state?.live&&!state.result)send('suspend');}
document.addEventListener('visibilitychange',()=>{if(document.hidden)suspend();});
window.addEventListener('pagehide',suspend);
function failed(reason){
  if(ready)return;
  write($('loading'),reason||'加载失败，请用新版 Safari 打开链接并检查网络。');$('retry').hidden=false;
}
const loadTimer=setTimeout(()=>failed('接入时间较长，可继续等候或重新加载。'),50000);
async function boot(){
  if(!window.DecompressionStream||!window.WebAssembly||!window.WebGL2RenderingContext){
    failed('请在支持 WebGL 2 和压缩流的新版 Safari 中打开。');return;
  }
  const rawFetch=window.fetch.bind(window);
  window.fetch=async(file,...options)=>{
    if(file!=='district.wasm')return rawFetch(file,...options);
    const response=await rawFetch('district.wasm.bin',...options);
    if(!response.ok)throw Error('wasm transfer failed');
    return new Response(response.body.pipeThrough(new DecompressionStream('gzip')),{headers:{'Content-Type':'application/wasm'}});
  };
  try{
    const engine=new Engine({canvas:world,executable:'district',mainPack:'district.pck',canvasResizePolicy:0,focusCanvas:false,
      persistentPaths:[],args:['--audio-driver','Dummy'],onProgress:(done,total)=>{
        if(!ready&&total>0)write($('loading'),'接入街区　'+Math.min(99,Math.round(100*done/total))+'%');
      }});
    await engine.startGame();
  }finally{window.fetch=rawFetch;}
}
boot().catch(e=>{console.error(e);failed();});
