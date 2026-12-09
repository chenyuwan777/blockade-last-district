"""Assemble licensed adult character parts and compatible in-place animations.
Original archives stay in tools/assets-downloads/v05; no binary editor required.
"""
from pathlib import Path
from zipfile import ZipFile
import json, struct, base64, copy, hashlib
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'tools/assets-downloads/v05'; OUT=ROOT/'native/assets/characters/adult'
OUT.mkdir(parents=True,exist_ok=True)
ALIASES={'Head':'Head_2','spine_03':'Torso','pelvis':'Hips','upperarm_l':'UpperArm.L','upperarm_r':'UpperArm.R','lowerarm_l':'LowerArm.L','lowerarm_r':'LowerArm.R','hand_l':'Index1.L','hand_r':'Index1.R'}
def read_gltf(archive, suffix):
 z=ZipFile(SRC/(archive+'.zip')); p=next(x for x in z.namelist() if x.endswith(suffix)); raw=z.read(p)
 if p.endswith('.glb'):
  size=struct.unpack_from('<I',raw,12)[0];d=json.loads(raw[20:20+size]);blob=raw[28+size:];d['buffers'][0]['uri']='data:application/octet-stream;base64,'+base64.b64encode(blob).decode()
 else:d=json.loads(raw)
 for b in d['buffers']:
  if not b.get('uri','').startswith('data:'):
   raw=z.read(str(Path(p).parent/b['uri'])); b['uri']='data:application/octet-stream;base64,'+base64.b64encode(raw).decode()
 for im in d.get('images',[]):
  if 'uri'in im:
   uri=im['uri']; source=str(Path(p).parent/uri)
   if source not in z.namelist(): source=source.replace('_png.png','.png')
   target=archive+'_'+uri;(OUT/target).write_bytes(z.read(source));im['uri']=target
 return d

def data_array(d,index):
 a=d['accessors'][index];v=d['bufferViews'][a['bufferView']];b=base64.b64decode(d['buffers'][v['buffer']]['uri'].split(',')[1]);fmt={5126:'f',5125:'I',5123:'H',5121:'B'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];stride=v.get('byteStride',struct.calcsize(fmt)*n);off=v.get('byteOffset',0)+a.get('byteOffset',0)
 return [struct.unpack_from('<'+fmt*n,b,off+i*stride) for i in range(a['count'])]
def crop_head(d):
 mesh=d['meshes'][2]
 for p in mesh['primitives']:
  verts=data_array(d,p['attributes']['POSITION']); ids=[x[0] for x in data_array(d,p['indices'])];keep=[]
  for i in range(0,len(ids),3):
   tri=ids[i:i+3]
   if all(verts[j][1]>1.49 for j in tri):keep+=tri
  blob=struct.pack('<'+'I'*len(keep),*keep); bi=len(d['buffers']);d['buffers'].append({'byteLength':len(blob),'uri':'data:application/octet-stream;base64,'+base64.b64encode(blob).decode()});vi=len(d['bufferViews']);d['bufferViews'].append({'buffer':bi,'byteLength':len(blob)});ai=len(d['accessors']);d['accessors'].append({'bufferView':vi,'componentType':5125,'count':len(keep),'type':'SCALAR'});p['indices']=ai
 mesh['name']='Adult_Head'
 return d

def merge(dst,src,meshes=True,animations=False):
 src=copy.deepcopy(src); offsets={key:len(dst.get(key,[])) for key in ['buffers','bufferViews','accessors','images','samplers','textures','materials','meshes','skins']}
 for v in src.get('bufferViews',[]):v['buffer']+=offsets['buffers']
 for a in src.get('accessors',[]):
  if 'bufferView'in a:a['bufferView']+=offsets['bufferViews']
 for im in src.get('images',[]):
  if 'bufferView'in im:im['bufferView']+=offsets['bufferViews']
 for t in src.get('textures',[]):
  if 'source'in t:t['source']+=offsets['images']
  if 'sampler'in t:t['sampler']+=offsets['samplers']
 def texture_indices(value):
  if isinstance(value,dict):
   for key,v in value.items():
    if key.endswith('Texture') and isinstance(v,dict) and 'index'in v:v['index']+=offsets['textures']
    else:texture_indices(v)
  elif isinstance(value,list):
   for v in value:texture_indices(v)
 for mat in src.get('materials',[]):texture_indices(mat)
 names={n.get('name'):i for i,n in enumerate(dst['nodes'])}
 mapping={i:names[n['name']] for i,n in enumerate(src['nodes']) if n.get('name')in names and 'mesh'not in n}
 for mesh in src.get('meshes',[]):
  for p in mesh['primitives']:
   p['attributes']={k:v+offsets['accessors'] for k,v in p['attributes'].items()}
   if 'indices'in p:p['indices']+=offsets['accessors']
   if 'material'in p:p['material']+=offsets['materials']
 for s in src.get('skins',[]):
  s['joints']=[mapping[j] for j in s['joints']]
  if 'skeleton'in s:s['skeleton']=mapping[s['skeleton']]
  s['inverseBindMatrices']+=offsets['accessors']
 if meshes:
  root=dst['scenes'][0]['nodes'][0]
  for i,n in enumerate(src['nodes']):
   if 'mesh' in n:
    n['mesh']+=offsets['meshes'];n['skin']+=offsets['skins'];n.pop('children',None);dst['nodes'][root].setdefault('children',[]).append(len(dst['nodes']));dst['nodes'].append(n)
 if animations:
  for a in src.get('animations',[]):
   for s in a['samplers']:s['input']+=offsets['accessors'];s['output']+=offsets['accessors']
   a['channels']=[c for c in a['channels'] if c['target']['node']in mapping]
   for c in a['channels']:c['target']['node']=mapping[c['target']['node']]
   dst.setdefault('animations',[]).append(a)
 for key in offsets:
  if not meshes and key in ['meshes','skins']:continue
  dst.setdefault(key,[]).extend(src.get(key,[]))

anim=read_gltf('anim','/UAL1_Standard.glb')
for gender in ['Male','Female']:
 d=read_gltf('outfits','/Outfits/'+gender+'_Peasant.gltf')
 head=crop_head(read_gltf('base','Superhero_'+gender+'_FullBody.gltf'))
 merge(d,head)
 hair=read_gltf('base','Rigged to Head Bone/glTF (Godot -Unreal)/Hair_'+('Buzzed' if gender=='Male' else 'BuzzedFemale')+'.gltf')
 merge(d,hair)
 merge(d,anim,False,True)
 for n in d['nodes']:n['name']=ALIASES.get(n.get('name'),n.get('name','Node'))
 (OUT/('Adult_'+gender+'.gltf')).write_text(json.dumps(d,separators=(',',':')))
 print(gender,len(d['nodes']),len(d['animations']))
z=ZipFile(SRC/'zombies.zip')
for name in ['rotten_suit','cop','runner','chef','brute']:
 (OUT/('zombie_'+name+'.glb')).write_bytes(z.read('3D Zombies Pack/rigged/zombie_'+name+'.glb'))
licenses=ROOT/'native/assets/licenses'
for archive,label in [('base','Adult-Base'),('outfits','Adult-Outfits'),('anim','Adult-Animations'),('zombies','Adult-Zombies')]:
 z=ZipFile(SRC/(archive+'.zip')); name=next(x for x in z.namelist() if 'license'in x.lower() and x.endswith('.txt'));(licenses/(label+'-License.txt')).write_bytes(z.read(name))
sources='Adult character sources, downloaded 2026-12-08\n\n'
for name,url in [('base','https://quaternius.itch.io/universal-base-characters'),('outfits','https://quaternius.itch.io/modular-character-outfits-fantasy'),('anim','https://quaternius.itch.io/universal-animation-library'),('zombies','https://polyyai.itch.io/3d-zombies-pack')]:
 sources+=f'{name}: {url}\nArchive SHA256: {hashlib.sha256((SRC/(name+".zip")).read_bytes()).hexdigest()}\n'
sources+='\nQuaternius adult heads, rigged garments and UAL in-place animations combined by scripts/prepare-characters.py. Garments recolored and fitted with original tactical equipment in engine; not an original downloaded military-uniform model.\nPolyy.AI zombie pack is labelled AI Assisted by its publisher. Embedded PBR materials and authored pack animations retained; runtime adds hit/death/locomotion transitions. Commercial game use permitted by included CC0 dedication.\n'
(licenses/'Adult-Sources.txt').write_text(sources)
