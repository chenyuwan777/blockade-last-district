"""Fit CC0 MakeHuman head/hands to the game's existing adult rig.
Only head/neck and hands are emitted; body surfaces and helper geometry are omitted.
"""
from pathlib import Path
import json, numpy as np
R=Path(__file__).resolve().parents[1];S=R/'tools/assets-downloads/v07';O=R/'native/assets/characters/realistic'
verts=[];uv=[];faces=[];group=''
for line in (S/'base.obj').read_text().splitlines():
 p=line.split()
 if not p:continue
 if p[0]=='v':verts.append(list(map(float,p[1:4])))
 elif p[0]=='vt':uv.append([float(p[1]),1-float(p[2])])
 elif p[0]=='g':group=p[1]
 elif p[0]=='f' and group=='body':faces.append([(int(x.split('/')[0])-1,int(x.split('/')[1])-1) for x in p[1:]])
v=np.array(verts);uv=np.array(uv)
def target(name):
 d=np.zeros_like(v)
 for line in (S/(name+'.target')).read_text().splitlines():
  if line.strip() and not line.startswith('#'):
   p=line.split();d[int(p[0])]=list(map(float,p[1:4]))
 return d
v+=target('caucasian-male-young')+target('universal-male-young-averagemuscle-averageweight')
rig=json.loads((S/'target-rig.json').read_text());indices={x['name']:i for i,x in enumerate(rig)}
sk=json.loads((S/'default.mhskel').read_text());weights=json.loads((S/'default_weights.mhw').read_text())['weights']
def joint(bone,end):return v[sk['joints'][sk['bones'][bone][end]]].mean(0)
def dst(name):return np.array(rig[indices[name]]['origin'])
def fit_points(points,src,dest):
 src=np.array(src);dest=np.array(dest);center=src.mean(0);src=(src-center)*.1;points=(points-center)*.1
 P=np.c_[np.ones(len(src)),src];D=np.linalg.norm(src[:,None]-src[None,:],axis=2)
 A=np.block([[D+np.eye(len(src))*1e-7,P],[P.T,np.zeros((4,4))]])
 coeff=np.linalg.lstsq(A,np.r_[dest,np.zeros((4,3))],rcond=1e-9)[0]
 return np.linalg.norm(points[:,None]-src[None,:],axis=2)@coeff[:-4]+np.c_[np.ones(len(points)),points]@coeff[-4:]

def subdiv(values,polys,tex):
 # Catmull-Clark subdivision; weights and expression deltas use the same stencil.
 n=len(values);centers=np.array([values[p].mean(0) for p in polys]);edges={};around=[[]for _ in range(n)];links=[set()for _ in range(n)]
 for fi,p in enumerate(polys):
  for a,b in zip(p,p[1:]+p[:1]):edges.setdefault(tuple(sorted((a,b))),[]).append(fi);links[a].add(b);links[b].add(a)
  for a in p:around[a].append(fi)
 new=values.copy()
 for a in range(n):
  boundary=[b for b in links[a] if len(edges[tuple(sorted((a,b)))])==1]
  if len(boundary)==2:new[a]=values[a]*.75+(values[boundary[0]]+values[boundary[1]])*.125
  elif around[a]:
   count=len(around[a]);F=centers[around[a]].mean(0);E=np.array([(values[a]+values[b])*.5 for b in links[a]]).mean(0);new[a]=(F+E*2+values[a]*(count-3))/count
 arr=list(new);edge_ids={}
 for (a,b),fs in edges.items():
  edge_ids[(a,b)]=len(arr);arr.append((values[a]+values[b]+sum((centers[f] for f in fs),start=np.zeros(values.shape[1])))/(2+len(fs)))
 center_start=len(arr);arr.extend(centers);out=[];outuv=[]
 for fi,p in enumerate(polys):
  t=tex[fi];tc=t.mean(0)
  for j,a in enumerate(p):
   b=p[(j+1)%len(p)];prev=p[(j-1)%len(p)]
   out.append([a,edge_ids[tuple(sorted((a,b)))],center_start+fi,edge_ids[tuple(sorted((prev,a)))]])
   outuv.append(np.array([t[j],(t[j]+t[(j+1)%len(p)])*.5,tc,(t[(j-1)%len(p)]+t[j])*.5]))
 return np.array(arr),out,outuv

def export(name,chosen,pos,W,shapes):
 ids=sorted({a for face in chosen for a,b in face});remap={a:i for i,a in enumerate(ids)}
 polys=[[remap[a] for a,b in f]for f in chosen];tex=[np.array([uv[b] for a,b in f])for f in chosen]
 values=np.c_[pos[ids],W[ids],*[d[ids] for d in shapes.values()]]
 if not name.endswith("_low"):values,polys,tex=subdiv(values,polys,tex)
 position=values[:,:3];norm=np.zeros_like(position)
 for p in polys:
  n=np.cross(position[p[1]]-position[p[0]],position[p[2]]-position[p[0]])
  for a in p:norm[a]+=n
 norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-9)
 mapping={};out={'vertices':[],'normals':[],'uv':[],'bones':[],'weights':[],'indices':[],'shapes':{k:[] for k in shapes}}
 for p,t in zip(polys,tex):
  face=[]
  for a,tc in zip(p,t):
   key=(a,*np.round(tc,6))
   if key not in mapping:
    mapping[key]=len(out['vertices']);out['vertices'].append(position[a].tolist());out['normals'].append(norm[a].tolist());out['uv'].append(tc.tolist())
    w=np.maximum(0,values[a,3:3+len(rig)]);bones=np.argsort(w)[-4:];w=w[bones];w/=max(w.sum(),1e-9)
    out['bones'].extend(bones.tolist());out['weights'].extend(w.tolist())
    for j,key2 in enumerate(shapes):out['shapes'][key2].append(values[a,3+len(rig)+j*3:6+len(rig)+j*3].tolist())
   face.append(mapping[key])
  for j in range(1,len(face)-1):out['indices'] += [face[0],face[j+1],face[j]]
 (S/(name+'.json')).write_text(json.dumps(out,separators=(',',':')))
 print(name,len(out['vertices']),'vertices',len(out['indices'])//3,'triangles')

pos=v*.1+np.array([0,1.815-v[:13380,1].max()*.1,-.06])
neck=np.clip((1.575-pos[:,1])/.045,0,1);pos[:,0]*=1.-neck*.25;pos[:,2]=-.035+(pos[:,2]+.035)*(1.-neck*.25);pos[:,1]-=neck*.115
W=np.zeros((len(v),len(rig)));blend=np.clip((pos[:,1]-1.545)/.065,0,1);W[:,indices['Head_2']]=blend;W[:,indices['neck_01']]=1-blend
shapes={'blink_left':target('eye-left-closure')*.1,'blink_right':target('eye-right-closure')*.1,'focus':(target('eye-left-slit')+target('eye-right-slit'))*.055+(target('eyebrows-left-down')+target('eyebrows-right-down'))*.035+target('mouth-compression')*.02,'pain':target('mouth-open')*.025+(target('eyebrows-left-down')+target('eyebrows-right-down'))*.055}
for suffix in ['', '_low']:export('field_head'+suffix,[f for f in faces if all(v[a,1]>6.45 for a,b in f)],pos,W,shapes)
eyes={side:(joint('eye.'+side,'head')*.1+np.array([0,1.815-v[:13380,1].max()*.1,-.06])).tolist() for side in ['L','R']}
(O/'eye-centers.json').write_text(json.dumps(eyes))
for side in ['L','R']:
 mapping={'wrist.'+side:'Index1.'+side}
 for k in range(1,5):mapping['metacarpal'+str(k)+'.'+side]='Index1.'+side
 src=[joint('wrist.'+side,'head')];dest=[dst('Index1.'+side)]
 for number,finger in enumerate(['thumb','index','middle','ring','pinky'],1):
  for segment in range(1,4):
   bone='finger%d-%d.%s'%(number,segment,side);target_bone='%s_%02d_%s'%(finger,segment,side.lower());mapping[bone]=target_bone
   src.append(joint(bone,'head'));dest.append(dst(target_bone))
  src.append(joint('finger%d-3.%s'%(number,side),'tail'));dest.append(dst('%s_04_leaf_%s'%(finger,side.lower())))
 W=np.zeros((len(v),len(rig)))
 for old,new in mapping.items():
  for idx,value in weights.get(old,[]):W[idx,indices[new]]+=value
 total=W.sum(axis=1);W/=np.maximum(total[:,None],1e-9)
 chosen=[f for f in faces if all(total[a]>.80 for a,b in f)]
 pos=fit_points(v,src,dest)
 for suffix in ['', '_low']:export('field_hand_'+side+suffix,chosen,pos,W,{})
