'use strict';
const {createApp}=require('./app');
module.exports=function browser(assets){
  const canvas=document.querySelector('canvas');
  const app=createApp({
    canvas,size:()=>({width:canvas.clientWidth,height:canvas.clientHeight,ratio:window.devicePixelRatio||1}),
    read:key=>localStorage.getItem(key),write:(key,value)=>localStorage.setItem(key,value),
    load:(name,ready)=>{const image=new Image();image.onload=()=>ready(image);image.src=assets[name];},
    status:phase=>{if(canvas.dataset.phase!==phase)canvas.dataset.phase=phase;}
  });
  let finger=null;
  function pointer(e,kind) {
    if(kind==='start'){if(finger!==null)return;finger=e.pointerId;canvas.setPointerCapture(finger);}
    if(e.pointerId!==finger)return;
    const box=canvas.getBoundingClientRect();
    app.pointer(kind,e.clientX-box.left,e.clientY-box.top);
    if(kind==='end'||kind==='cancel')finger=null;
    e.preventDefault();
  }
  for(const [name,kind] of [['pointerdown','start'],['pointermove','move'],['pointerup','end'],['pointercancel','cancel'],['lostpointercapture','cancel']]){
    canvas.addEventListener(name,e=>pointer(e,kind));
  }
  window.addEventListener('resize',app.resize);
  window.addEventListener('pagehide',()=>{finger=null;app.hide();});
  window.addEventListener('pageshow',app.show);
  document.addEventListener('visibilitychange',()=>{if(document.hidden){finger=null;app.hide();}else app.show();});
  function step(t){app.frame(t);requestAnimationFrame(step);}
  requestAnimationFrame(step);
};
