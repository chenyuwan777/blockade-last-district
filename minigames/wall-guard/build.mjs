import {readFile,writeFile,mkdir,copyFile,stat} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import path from 'node:path';

const root=fileURLToPath(new URL('.',import.meta.url));
const out=path.resolve(root,'../../dist/wall-guard-v0.1.0');
const files=['battle','draw','app'];
const art=['units.png','field.jpg'];
const source=name=>readFile(path.join(root,'src',name+'.js'),'utf8');
const writeJson=(name,data)=>writeFile(name,JSON.stringify(data,null,2)+'\n');
await mkdir(out,{recursive:true});
for(const [platform,global,env] of [['wechat','wx','WX_APPID'],['douyin','tt','TT_APPID']]){
  const dir=path.join(out,platform),configPath=path.join(dir,'project.config.json');
  let previous={};
  try {previous=JSON.parse(await readFile(configPath,'utf8'));}catch(error){if(error.code!=='ENOENT')throw error;}
  const appid=process.env[env]||previous.appid||(platform==='wechat'?'touristappid':'');
  if(appid&&!(platform==='wechat'&&appid==='touristappid')&&!new RegExp('^'+global+'[0-9A-Za-z]+$').test(appid))throw Error('检查 '+env+' 的平台前缀和字符');
  await mkdir(path.join(dir,'lib'),{recursive:true});await mkdir(path.join(dir,'assets'),{recursive:true});
  for(const name of [...files,'mini'])await copyFile(path.join(root,'src',name+'.js'),path.join(dir,'lib',name+'.js'));
  for(const name of art)await copyFile(path.join(root,'assets',name),path.join(dir,'assets',name));
  const entry=platform==='douyin'?await source('douyin'):"require('./lib/mini.js')(wx);\n";
  await writeFile(path.join(dir,'game.js'),entry);
  await writeJson(path.join(dir,'game.json'),{deviceOrientation:'portrait'});
  await writeJson(configPath,{...previous,description:'城墙守卫队',projectname:'wall-guard',compileType:'game',appid,
    setting:{...previous.setting,es6:true}});
}
const modules=[];
for(const name of [...files,'browser'])modules.push(JSON.stringify('./'+name)+':function(require,module){\n'+await source(name)+'\n}');
const encoded={};
for(const name of art)encoded['assets/'+name]='data:image/'+(name.endsWith('.png')?'png':'jpeg')+';base64,'+(await readFile(path.join(root,'assets',name))).toString('base64');
const script='const modules={'+modules.join(',')+'}, cache={};\nfunction require(id){if(!cache[id]){const m={exports:{}};cache[id]=m;modules[id](require,m);}return cache[id].exports;}\nrequire("./browser")('+JSON.stringify(encoded)+');';
const html='<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover"><meta name="theme-color" content="#323b34"><title>城墙守卫队</title><style>*{box-sizing:border-box}html,body{width:100%;height:100%;margin:0;background:#323b34}body{padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)}canvas{display:block;width:100%;height:100%;touch-action:none;user-select:none}</style><canvas aria-label="城墙守卫队守城战场"></canvas><script>'+script+'</script></html>';
await writeFile(path.join(out,'试玩.html'),html);
await copyFile(path.resolve(root,'../../docs/minigame/wall-guard-upload.md'),path.join(out,'微信与抖音上传教程.md'));
console.log('输出 '+out+'，离线试玩 '+Math.ceil((await stat(path.join(out,'试玩.html'))).size/1024)+' KiB');
