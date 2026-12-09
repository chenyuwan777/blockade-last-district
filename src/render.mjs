import { COLS, ROWS, TOWERS, ENEMIES, towerStats, canBuild, COMMANDERS } from './engine.mjs';

const ART_FILES = { landscape: './assets/battlefield-art.png', desert: './assets/desert-art.png', tundra: './assets/tundra-art.png', towers: './assets/towers-atlas.png', enemies: './assets/enemies-atlas.png' };
const SPRITES = ['bolt', 'mortar', 'frost', 'arc', 'alchemist', 'beacon'];
const ENEMY_RECTS = [[0,0,425,342],[430,0,425,342],[855,0,435,348],[0,343,425,388],[426,343,426,374],[852,343,438,375],[0,714,350,505],[350,731,430,488],[780,707,510,512]];
const CREATURES = ['raider', 'runner', 'armor', 'shield', 'brood', 'healer', 'sentinel', 'berserker', 'boss'];
const hash = (x, y, seed = 0) => { const n = Math.sin(x * 127.1 + y * 311.7 + seed * .01) * 43758.5453; return n - Math.floor(n); };
function rect(ctx,x,y,w,h,fill,r=0){ctx.fillStyle=fill;ctx.beginPath();ctx.roundRect(x,y,w,h,r);ctx.fill();}
function line(ctx,x,y,tx,ty,color,width=.03){ctx.strokeStyle=color;ctx.lineWidth=width;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(tx,ty);ctx.stroke();}
function circle(ctx,x,y,r,fill,stroke,width=.025){ctx.beginPath();ctx.arc(x,y,Math.max(0,r),0,Math.PI*2);if(fill){ctx.fillStyle=fill;ctx.fill();}if(stroke){ctx.strokeStyle=stroke;ctx.lineWidth=width;ctx.stroke();}}
function ellipse(ctx,x,y,rx,ry,color){ctx.beginPath();ctx.ellipse(x,y,rx,ry,0,0,Math.PI*2);ctx.fillStyle=color;ctx.fill();}
function polygon(ctx, points, fill, stroke){ctx.beginPath();points.forEach((p,i)=>i?ctx.lineTo(...p):ctx.moveTo(...p));ctx.closePath();ctx.fillStyle=fill;ctx.fill();if(stroke){ctx.strokeStyle=stroke;ctx.lineWidth=.025;ctx.stroke();}}

export class Renderer {
  constructor(canvas){
    this.canvas=canvas;this.ctx=canvas.getContext('2d');this.view={size:40,ox:0,oy:0};this.art={};
    for(const [key,url] of Object.entries(ART_FILES)){const img=new Image();img.src=url;this.art[key]=img;}
    this.resize();this.observer=new ResizeObserver(()=>this.resize());this.observer.observe(canvas);
  }
  resize(){
    const {width,height}=this.canvas.getBoundingClientRect(),dpr=Math.min(window.devicePixelRatio||1,2);
    this.width=width;this.height=height;this.dpr=dpr;
    if(this.canvas.width!==Math.round(width*dpr))this.canvas.width=Math.round(width*dpr);
    if(this.canvas.height!==Math.round(height*dpr))this.canvas.height=Math.round(height*dpr);
    const size=Math.max(.1,Math.min((width-24)/COLS,(height-26)/ROWS));
    this.view={size,ox:(width-size*COLS)/2,oy:(height-size*ROWS)/2};
  }
  point(event){const r=this.canvas.getBoundingClientRect(),{size,ox,oy}=this.view;return{x:Math.floor((event.clientX-r.left-ox)/size),y:Math.floor((event.clientY-r.top-oy)/size)};}
  ready(key){return this.art[key].complete && this.art[key].naturalWidth>0;}
  terrain(ctx,g,clock){
    const landscape = this.ready(g.biome === 'forest' ? 'landscape' : g.biome) ? this.art[g.biome === 'forest' ? 'landscape' : g.biome] : this.art.landscape;
    if(landscape.complete && landscape.naturalWidth){
      ctx.drawImage(landscape,0,0,COLS,ROWS);
    }else{rect(ctx,0,0,COLS,ROWS,g.biome==='tundra'?'#8bada1':g.biome==='desert'?'#a58b53':'#5d793b');}
    // Terrain is a continuous painted surface. Build grid only appears on demand.
    for(const c of g.cells){
      if(!c.unlocked)continue;
      const n=hash(c.x,c.y,g.seed);
      if(c.terrain==='bog'){
        rect(ctx,c.x,c.y,1.005,1.005,'#206a7245');
        if(!c.road && n>.65){ellipse(ctx,c.x+.5,c.y+.65,.38,.18,'#3d8b994d');for(let j=0;j<3;j++)line(ctx,c.x+.22+j*.15,c.y+.7,c.x+.18+j*.15,c.y+.3,'#d6d99c',.025);}
      }
      if(c.terrain==='mine'){
        rect(ctx,c.x,c.y,1.005,1.005,'#c4853730');
        if(!c.road && n>.78){polygon(ctx,[[c.x+.25,c.y+.6],[c.x+.35,c.y+.2],[c.x+.58,c.y+.3],[c.x+.7,c.y+.65]],'#bcb490','#6c6954');polygon(ctx,[[c.x+.35,c.y+.2],[c.x+.4,c.y+.57],[c.x+.58,c.y+.3]],'#edcc76');}
      }
      if(c.terrain==='gorge' && !c.buildable && n>.25 && c.y>1 && c.y<13){
        ellipse(ctx,c.x+.5,c.y+.76,.45,.14,'#1b30203a');
        const rock=ctx.createRadialGradient(c.x+.35,c.y+.3,.04,c.x+.5,c.y+.55,.55);
        rock.addColorStop(0,g.biome==='desert'?'#c5aa77':'#aeb2a0');rock.addColorStop(.6,g.biome==='desert'?'#938465':'#7d8d79');rock.addColorStop(1,'#4e6453');
        ctx.beginPath();ctx.moveTo(c.x+.07,c.y+.66);ctx.bezierCurveTo(c.x+.02,c.y+.4,c.x+.22,c.y+.13,c.x+.39,c.y+.21);ctx.bezierCurveTo(c.x+.7,c.y+.01,c.x+.95,c.y+.38,c.x+.86,c.y+.67);ctx.bezierCurveTo(c.x+.75,c.y+.86,c.x+.21,c.y+.85,c.x+.07,c.y+.66);ctx.fillStyle=rock;ctx.fill();
        line(ctx,c.x+.24,c.y+.33,c.x+.44,c.y+.5,'#e4ddbb66',.018);line(ctx,c.x+.44,c.y+.5,c.x+.42,c.y+.69,'#314b3d66',.018);
        for(let j=0;j<9;j++){const px=.15+hash(j,c.x+c.y)*.65,py=.3+hash(c.x,j+c.y)*.4;circle(ctx,c.x+px,c.y+py,.025,j%2?'#d4d3b94a':'#29493233');}

      }
    }
    // Feathered fog preserves atmosphere while making unexplored land legible.
    const fog=ctx.createLinearGradient(Math.max(0,g.frontier-2),0,g.frontier+.2,0);
    fog.addColorStop(0,'#0d273aca');fog.addColorStop(.7,'#193a3d9a');fog.addColorStop(1,'#193a3d00');
    rect(ctx,0,0,g.frontier+.2,ROWS,fog);
    if(g.stage<4){
      ctx.font='500 .3px sans-serif';ctx.textAlign='center';ctx.fillStyle='#ddd8b5bb';ctx.fillText('迷 雾 边 境',Math.max(2,g.frontier/2),7.3);
      ctx.font='.2px sans-serif';ctx.fillStyle='#bbd2c2aa';ctx.fillText('下一次扩张将揭开新的区域',Math.max(2,g.frontier/2),7.8);
    }
  }
  roads(ctx,g){
    const draw=(color,width)=>{ctx.strokeStyle=color;ctx.lineWidth=width;ctx.lineCap='round';ctx.lineJoin='round';for(const route of g.routes){ctx.beginPath();route.forEach((p,i)=>i?ctx.lineTo(p.x+.5,p.y+.5):ctx.moveTo(p.x+.5,p.y+.5));ctx.stroke();}};
    draw('#243a2144',1.15);draw('#66704c',1.04);draw('#b69c6a',.92);draw('#cfb881',.73);
    ctx.lineCap='butt';
    for(const c of g.cells.filter(c=>c.road)){
      const n=hash(c.x,c.y,g.seed);
      if(c.terrain==='bog'){ellipse(ctx,c.x+.5,c.y+.5,.42,.32,'#43878666');}
      if(n>.35){ellipse(ctx,c.x+.35,c.y+.7,.07,.035,'#8c79514f');ellipse(ctx,c.x+.7,c.y+.32,.09,.04,'#f1da9b70');}
      line(ctx,c.x+.25,c.y+.4,c.x+.37,c.y+.38,'#a08b6133',.02);
    }
  }
  citadel(ctx,clock){
    const x=21.2,y=7.5;
    ellipse(ctx,x,y+.35,1.2,.48,'#142b2555');
    if(this.ready('towers')){
      const im=this.art.towers,sw=im.naturalWidth/3,sh=im.naturalHeight/2;
      ctx.drawImage(im,sw*2,sh,sw,sh,x-1.3,y-2.15,2.6,2.6);
    }else{
      rect(ctx,x-.65,y-1.3,1.3,1.55,'#b1b99a',.1);
      polygon(ctx,[[x-.85,y-1.2],[x,y-2],[x+.85,y-1.2]],'#2f7560','#194a40');
    }
    const glow=ctx.createRadialGradient(x,y-1,0,x,y-1,.8);glow.addColorStop(0,'#ffe3a430');glow.addColorStop(1,'#ffe3a400');circle(ctx,x,y-1,.8,glow);
    ctx.font='600 .22px sans-serif';ctx.textAlign='center';ctx.fillStyle='#fff0c1';ctx.shadowColor='#152b20';ctx.shadowBlur=4;ctx.fillText('永 燃 工 坊',x,y+1);ctx.shadowBlur=0;
  }
  draw(g,ui,clock){
    const ctx=this.ctx,{size:s,ox,oy}=this.view;if(!s)return;
    if(ui.reducedMotion)clock=0;
    ctx.setTransform(this.dpr,0,0,this.dpr,0,0);ctx.clearRect(0,0,this.width,this.height);
    rect(ctx,0,0,this.width,this.height,'#1b302c');
    const surroundKey = g.biome === 'forest' ? 'landscape' : g.biome;
    if(this.ready(surroundKey)){ctx.save();ctx.globalAlpha=.45;ctx.drawImage(this.art[surroundKey],0,0,this.width,this.height);ctx.restore();}
    ctx.save();ctx.translate(ox,oy);ctx.scale(s,s);this.terrain(ctx,g,clock);this.roads(ctx,g);
    if(ui.tool||ui.moving){for(const c of g.cells){if(!c.unlocked||!c.buildable||c.road)continue;ctx.strokeStyle='#f7e6aa35';ctx.lineWidth=.018;ctx.strokeRect(c.x+.06,c.y+.06,.88,.88);}}
    for(const route of g.routes){
      const p=route[0];
      if(g.stage){
        ellipse(ctx,p.x+.5,p.y+.58,.42,.28,'#533c3455');
        for(const side of [-1,1]){line(ctx,p.x+.5+side*.4,p.y+.8,p.x+.5+side*.4,p.y-.1,'#5d5140',.07);polygon(ctx,[[p.x+.5+side*.4,p.y-.1],[p.x+.5+side*.4+.32,p.y],[p.x+.5+side*.4,p.y+.2]],'#b85b3d','#e6ad63');}
      }
      if(ui.paths){ctx.setLineDash([.06,.34]);ctx.lineDashOffset=-clock*.25;ctx.strokeStyle='#fff0c084';ctx.lineWidth=.035;ctx.beginPath();route.forEach((p,i)=>i?ctx.lineTo(p.x+.5,p.y+.5):ctx.moveTo(p.x+.5,p.y+.5));ctx.stroke();ctx.setLineDash([]);}
    }
    for(const zone of g.zones||[]){
      const color=zone.kind==='fire'||zone.type==='fire'?'#f4a566':zone.kind==='frost'||zone.type==='frost'?'#9be6ee':'#c8e3ac';
      circle(ctx,zone.x+.5,zone.y+.5,zone.radius||2,color+'20',color+'99',.04);
      for(let j=0;j<12;j++){const a=j*Math.PI/6+clock*.4;circle(ctx,zone.x+.5+Math.cos(a)*(zone.radius||2)*.85,zone.y+.5+Math.sin(a)*(zone.radius||2)*.85,.035,color);}
    }
    const selected=g.towers.find(t=>t.id===ui.selected);
    if(selected)this.range(ctx,selected.x+.5,selected.y+.5,towerStats(g,selected).range,TOWERS[selected.type].color);
    if(ui.hover&&(ui.tool||ui.moving)&&g.phase==='build'){
      const{x,y}=ui.hover,type=ui.tool||selected?.type;
      if(x>=0&&x<COLS&&y>=0&&y<ROWS&&type&&TOWERS[type]){
        const valid=canBuild(g,x,y);rect(ctx,x+.04,y+.04,.92,.92,valid?'#f2e2ad66':'#de674c66',.1);this.range(ctx,x+.5,y+.5,TOWERS[type].range,valid?'#f0d693':'#ed8c70');
        ctx.save();ctx.globalAlpha=.65;this.tower(ctx,{type,x,y,level:1,angle:-Math.PI/2,modules:[]},clock);ctx.restore();
      }
    }
    if((ui.skillTarget||ui.targeting||ui.skillMode)&&ui.hover){this.range(ctx,ui.hover.x+.5,ui.hover.y+.5,COMMANDERS[g.commander]?.radius||2.3,'#f4c97a');circle(ctx,ui.hover.x+.5,ui.hover.y+.5,.22,null,'#ffe4a4',.05);}
    const objects=[...g.towers.map(t=>({y:t.y,kind:'tower',value:t})),...g.enemies.map(e=>({y:e.y,kind:'enemy',value:e})),{y:7,kind:'core'}].sort((a,b)=>a.y-b.y);
    for(const o of objects){if(o.kind==='tower')this.tower(ctx,o.value,clock,o.value.id===ui.selected);else if(o.kind==='enemy')this.enemy(ctx,o.value,clock);else this.citadel(ctx,clock);}
    for(const fx of g.effects)this.effect(ctx,fx);
    if(g.bossWarning){const w=g.bossWarning;circle(ctx,w.x+.5,w.y+.5,.8+Math.sin(clock*15)*.07,'#ed583d45','#ffbd7f',.07);ctx.fillStyle='#fff0dc';ctx.font='bold .35px sans-serif';ctx.textAlign='center';ctx.fillText(w.remaining.toFixed(1),w.x+.5,w.y-.9);}
    // Atmospheric motes are deliberately sparse so projectiles stay readable.
    for(let i=0;i<22;i++){const x=hash(i,5,g.seed)*COLS,y=hash(i,9,g.seed)*ROWS;ctx.globalAlpha=(.5+Math.sin(clock*.8+i)*.5)*.65;circle(ctx,x+Math.sin(clock*.2+i)*.2,y,g.biome==='tundra'?.045:.024,g.biome==='tundra'?'#edf7f8':'#ffe7a8');}
    ctx.globalAlpha=1;
    const vignette=ctx.createRadialGradient(COLS/2,ROWS/2,ROWS*.32,COLS/2,ROWS/2,COLS*.65);vignette.addColorStop(0,'#092b2200');vignette.addColorStop(1,'#092b2255');rect(ctx,0,0,COLS,ROWS,vignette);
    ctx.restore();ctx.font='11px ui-monospace,monospace';ctx.fillStyle='#e5dbafaa';ctx.textAlign='left';ctx.fillText(`SECTOR ${String(g.stage).padStart(2,'0')}  /  ${String(g.seed).padStart(6,'0')}`,ox+7,oy+s*ROWS-9);
  }
  range(ctx,x,y,r,color){circle(ctx,x,y,r,color+'10',color+'b0',.022);ctx.setLineDash([.1,.16]);circle(ctx,x,y,r-.06,null,color+'70',.02);ctx.setLineDash([]);}
  tower(ctx,t,clock,selected=false){
    const x=t.x+.5,y=t.y+.5,color=TOWERS[t.type]?.color||'#dbcd90';
    if(t.type==='beacon')circle(ctx,x,y,1.05,'#f4d68012','#eed58b44',.025);
    ellipse(ctx,x+.05,y+.12,.5,.23,'#102b2545');
    if(selected)ellipse(ctx,x,y+.12,.57,.29,'#edd48a30');
    if(this.ready('towers')){
      const index=SPRITES.indexOf(t.type),im=this.art.towers,sw=im.naturalWidth/3,sh=im.naturalHeight/2;
      const h=1.72+(t.level-1)*.09,w=h*sw/sh;
      ctx.drawImage(im,index%3*sw,Math.floor(index/3)*sh,sw,sh,x-w/2,y-h+.4,w,h);
    }else{
      rect(ctx,x-.3,y-.65,.6,.8,'#a6ad8a',.06);polygon(ctx,[[x-.42,y-.6],[x,y-1.12],[x+.42,y-.6]],color,'#2a493c');circle(ctx,x,y-.35,.13,'#f7e6b6');
    }
    if(t.specialization){circle(ctx,x+.37,y-.92,.13,'#1c3931','#edd18b',.025);ctx.font='bold .15px serif';ctx.fillStyle='#ffedb5';ctx.textAlign='center';ctx.fillText('✦',x+.37,y-.87);}
    for(let i=0;i<t.level;i++)circle(ctx,x-(t.level-1)*.075+i*.15,y+.23,.037,'#ffdfa3','#57472e',.012);
    for(let i=0;i<t.modules.length;i++)circle(ctx,x-.38+i*.76,y-.03,.048,color,'#183c32',.02);
    if(t.disabled>0){circle(ctx,x,y-.35,.43,'#16382eaa','#f0a082',.035);line(ctx,x-.18,y-.53,x+.18,y-.17,'#ffb47c',.05);}
    if(selected){ctx.strokeStyle='#f4d58b';ctx.lineWidth=.025;ctx.strokeRect(t.x+.04,t.y+.04,.92,.92);}
  }
  enemy(ctx,e,clock){
    const d=ENEMIES[e.type],x=e.x+.5,y=e.y+.5,r=d.radius||.2;
    const boss=e.type==='boss',size=boss?2.0:['armor','brood','sentinel','berserker'].includes(e.type)?1.02:.85;
    const bob=Math.sin(clock*(e.slow>0?5:10)+e.id)*.025;
    ellipse(ctx,x,y+.1,size*.27,size*.13,'#152b264f');
    if(this.ready('enemies')){
      const im=this.art.enemies,index=CREATURES.indexOf(e.type);
      if(index>=0){const [sx,sy,sw,sh]=ENEMY_RECTS[index],w=size*sw/sh;ctx.save();if(e.hit>0)ctx.filter='brightness(1.6)';ctx.drawImage(im,sx,sy,sw,sh,x-w/2,y-size+.3+bob,w,size);ctx.restore();}
    }else{circle(ctx,x,y,r,d.color,'#293f2d',.035);}
    if(e.shield>0)ellipse(ctx,x,y-size*.3,size*.4,size*.5,'#8cdae025');
    if(e.slow>0)ellipse(ctx,x,y+.08,size*.35,size*.13,'#86e4ee66');
    if(e.stun>0||e.frozen>0)circle(ctx,x,y-size*.65,.16,'#b3edee88','#e7fffd',.03);
    if(e.burn>0){for(let i=0;i<3;i++)circle(ctx,x-.15+i*.14,y-.2-Math.sin(clock*12+i)*.08,.07,'#ffb367b0');}
    if(e.poison>0)circle(ctx,x+.18,y-.33,.05,'#b8e46a');
    if(e.hp<e.maxHp||boss){const w=boss?1.25:.6;rect(ctx,x-w/2,y-size+.22,w,.095,'#20332a',.025);rect(ctx,x-w/2+.015,y-size+.235,(w-.03)*Math.max(0,e.hp/e.maxHp),.065,boss?'#ed9e6d':'#d5dc8e',.02);}
  }
  effect(ctx,f){
    const a=Math.max(0,f.life/f.maxLife),x=f.x+.5,y=f.y+.5;ctx.save();ctx.globalAlpha=a;
    if(f.kind==='shot'){
      const tx=f.tx+.5,ty=f.ty+.5,progress=1-a;
      line(ctx,x,y,tx,ty,f.color+'45',.025);
      const px=x+(tx-x)*progress,py=y+(ty-y)*progress;
      line(ctx,px,py,px+(tx-x)*.12,py+(ty-y)*.12,f.color,.065);circle(ctx,px,py,.055,'#fff3c5');
    }else if(f.kind==='arc'){
      const tx=f.tx+.5,ty=f.ty+.5;ctx.shadowColor=f.color;ctx.shadowBlur=8;
      const mx=(x+tx)/2+.12,my=(y+ty)/2-.18;line(ctx,x,y,mx,my,f.color,.065);line(ctx,mx,my,tx,ty,f.color,.065);line(ctx,x,y,mx,my,'#e5eaff',.02);line(ctx,mx,my,tx,ty,'#e5eaff',.02);
    }else if(f.kind==='death'){
      for(let i=0;i<8;i++){const an=i*Math.PI/4;circle(ctx,x+Math.cos(an)*(1-a)*.6,y+Math.sin(an)*(1-a)*.45,.04*a,f.color);}
    }else{
      const radius=(1-a)*(f.kind==='overload'?12:f.kind==='blast'?1.15:f.radius||1.7);
      circle(ctx,x,y,radius,f.kind==='blast'?'#f2a96a35':null,f.color||'#e8d4a5',.07*a);
      if(f.kind==='blast'){const gr=ctx.createRadialGradient(x,y,0,x,y,Math.max(.01,radius));gr.addColorStop(0,'#fff2bf99');gr.addColorStop(1,'#f2a96a00');circle(ctx,x,y,radius,gr);}
    }
    ctx.restore();
  }
}
