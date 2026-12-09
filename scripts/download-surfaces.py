import json,urllib.request,hashlib,concurrent.futures,subprocess
from pathlib import Path
root=Path(__file__).resolve().parent.parent;cache=root/'tools/assets-downloads/v06';out=root/'native/assets/surfaces';manifest=[]
cache.mkdir(parents=True,exist_ok=True);out.mkdir(parents=True,exist_ok=True)
for asset in ['asphalt_02','brick_wall_001','concrete_pavement','plastered_wall_02','wood_floor_worn','floor_tiles_06','bark_platanus','bark_willow','bark_brown_02']:
 path=cache/(asset+'.json')
 if not path.exists():subprocess.run(['curl','-sSL','--fail','--max-time','45','https://api.polyhaven.com/files/'+asset,'-o',str(path)],check=True)
 d=json.loads(path.read_text())
 for channel in ['Diffuse','nor_gl','Rough','AO']:
  if channel not in d:continue
  entry=d[channel]['2k']['jpg'];manifest.append((asset,channel,entry['url'],out/(asset+'_'+channel+'.jpg')))
def get(record):
 asset,channel,url,path=record
 if not path.exists():subprocess.run(['curl','-sSL','--fail','--retry','2','--max-time','60',url,'-o',str(path)],check=True)
 return {'asset':asset,'map':channel,'source':url,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:records=list(pool.map(get,manifest))
(cache/'surface-manifest.json').write_text(json.dumps(records,indent=2))
(root/'native/assets/licenses/Scanned-Surfaces-Sources.txt').write_text('Poly Haven scanned surface maps, downloaded 2026-12-08.\nLicense: CC0 1.0 https://creativecommons.org/publicdomain/zero/1.0/\nPublisher license: https://polyhaven.com/license\nMaps retained as authored, with in-engine scale/roughness calibration.\n\n'+json.dumps(records,indent=2)+'\n')
print('Downloaded',len(records),'2K maps;',sum(p.stat().st_size for p in out.glob('*.jpg')),'bytes')
