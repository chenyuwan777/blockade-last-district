'use strict';
const {createApp}=require('./app');
module.exports=function launch(api,sidebar) {

  function arrival(options){
    if(!sidebar)return;
    const o=options||{};
    sidebar.fromSidebar=(o.launch_from==='homepage'&&o.location==='sidebar_card')||/^(02|10|18|26)1036$/.test(String(o.scene));
  }
  if(sidebar){
    if(api.getLaunchOptionsSync)arrival(api.getLaunchOptionsSync());
    sidebar.check();
  }
  const canvas=api.createCanvas();
  function size(){
    const info=api.getWindowInfo?api.getWindowInfo():api.getSystemInfoSync();
    const safe=info.safeArea||{};
    let top=safe.top||0;
    if(api.getMenuButtonBoundingClientRect){
      try {const menu=api.getMenuButtonBoundingClientRect();if(menu&&menu.bottom>0)top=Math.max(top,menu.bottom+2);}catch(_){}
    }
    return {width:info.windowWidth,height:info.windowHeight,ratio:info.pixelRatio||1,
      top,bottom:safe.bottom?Math.max(0,info.windowHeight-safe.bottom):0};
  }
  const app=createApp({canvas,size,sidebar,read:key=>api.getStorageSync(key),
    write:(key,value)=>api.setStorageSync(key,value),
    load:(path,done)=>{const img=api.createImage?api.createImage():canvas.createImage();img.onload=()=>done(img);img.src=path;}
  });
  let finger=null,visible=true,pending=false;
  function touches(kind,event){
    const list=event.changedTouches||event.touches||[];
    if(kind==='cancel'){finger=null;app.pointer('cancel',0,0);return;}
    for(let i=0;i<list.length;i++){
      const p=list[i],id=p.identifier==null?0:p.identifier;
      if(kind==='start'){if(finger!==null)continue;finger=id;}
      if(id!==finger)continue;
      app.pointer(kind,p.clientX==null?p.x:p.clientX,p.clientY==null?p.y:p.clientY);
      if(kind==='end')finger=null;
      return;
    }
  }
  api.onTouchStart(e=>touches('start',e));api.onTouchMove(e=>touches('move',e));api.onTouchEnd(e=>touches('end',e));
  if(api.onTouchCancel)api.onTouchCancel(e=>touches('cancel',e));
  if(api.onWindowResize)api.onWindowResize(app.resize);
  const raf=typeof requestAnimationFrame==='function'?requestAnimationFrame:cb=>setTimeout(()=>cb(Date.now()),33);
  function schedule(){if(visible&&!pending){pending=true;raf(step);}}
  function step(t){pending=false;if(visible){app.frame(Number.isFinite(t)?t:Date.now());schedule();}}
  api.onHide(()=>{visible=false;finger=null;app.hide();});api.onShow(options=>{arrival(options);visible=true;app.show();schedule();});
  schedule();
  return app;
};
