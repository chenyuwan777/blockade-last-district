// Package only the browser game. No platform config or developer IDs.
import {readFile,writeFile,mkdir,copyFile} from 'node:fs/promises';
const src=new URL('../minigames/wall-guard/',import.meta.url);
const out=new URL('../dist/iphone-sites/guard/dist/',import.meta.url);
await mkdir(out,{recursive:true});
for(const art of ['units.png','field.jpg'])await copyFile(new URL('assets/'+art,src),new URL(art,out));
const modules=[];
for(const key of ['battle','draw','app','browser']){
  const body=await readFile(new URL('src/'+key+'.js',src),'utf8');
  modules.push(JSON.stringify('./'+key)+':function(require,module){\n'+body+'\n}');
}
await writeFile(new URL('guard.js',out),`'use strict';
const modules={${modules.join(',\n')}},cache={};
function require(id){if(!cache[id]){const m={exports:{}};cache[id]=m;modules[id](require,m);}return cache[id].exports;}
require('./browser')({'assets/units.png':'units.png','assets/field.jpg':'field.jpg'});
`);
await writeFile(new URL('index.html',out),`<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="apple-mobile-web-app-capable" content="yes"><meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="城墙守卫队"><meta name="theme-color" content="#323b34">
<link rel="preload" href="field.jpg" as="image"><link rel="preload" href="units.png" as="image">
<title>城墙守卫队</title><style>
*{box-sizing:border-box}html,body{width:100%;height:100%;height:100dvh;margin:0;overflow:hidden;overscroll-behavior:none;background:#323b34}
body{padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)}
canvas{display:block;width:100%;height:100%;touch-action:none;user-select:none;-webkit-user-select:none;-webkit-touch-callout:none}
</style></head><body><canvas aria-label="城墙守卫队，点击空位招募士兵，拖动换位，点敌人集火"></canvas><script src="guard.js"></script></body></html>`);
