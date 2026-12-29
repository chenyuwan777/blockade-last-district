"""Convert licensed CMU BVH to metre-scale absolute bone samples for the solo rig."""
import numpy as np, json
from pathlib import Path
from scipy.spatial.transform import Rotation
ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'tools/assets-downloads/portrait'
OUT=ROOT/'native/sentinel'
rig=json.loads(Path(__file__).with_name('rig.json').read_text())
rest=np.array([v['origin'] for v in rig])
parent=[v['parent'] for v in rig]
def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-10)
def mat(a,b,c):return np.stack([a,b,c],axis=-1)
def trans(a):return a.swapaxes(-1,-2)
def mv(a,v):return np.einsum('...ij,...j->...i',a,v)
def euler(angle,dim='y'):return Rotation.from_euler(dim,angle).as_matrix()

def bvh(name):
 raw=(SRC/(name+'.bvh')).read_text().splitlines()
 stack=[]; joint=[]; offset=[];parents=[]
 for i,line in enumerate(raw):
  tok=line.split()
  if not tok:continue
  if tok[0] in ['JOINT','ROOT','End']:
   parents.append(stack[-1] if stack else -1)
   joint.append(tok[1] if tok[0]!='End' else joint[-1]+'_tip')
   stack.append(len(joint)-1)
  if tok[0]=='OFFSET':offset.append(list(map(float,tok[1:])))
  if tok[0]=='}':stack.pop()
  if tok[0]=='MOTION':break
 values=np.loadtxt(raw[i+3:])
 fps=1./float(raw[i+2].split()[-1])
 p={};m={};chan=3
 for k,j in enumerate(joint):
  ancestor=joint[parents[k]]
  if not k:p[j]=values[:,:3]
  else:p[j]=p[ancestor]+mv(m[ancestor],offset[k])
  if j.endswith('_tip'):
   m[j]=m[ancestor];continue
  rot=Rotation.from_euler('ZYX',values[:,chan:chan+3],degrees=True).as_matrix()
  m[j]=m[ancestor]@rot if k else rot
  chan+=3
 assert chan==values.shape[1]
 # Unwind the take's starting compass direction, retain the performed turns.
 x=unit((p['LeftArm']-p['RightArm'])[1:21].mean(0))
 fix=euler(np.arctan2(x[2],x[0]))
 for j in joint:
  p[j][1:]=mv(fix,p[j][1:])
  m[j]=m[j]@m[j][0].T
  m[j][1:]=fix@m[j][1:]
 return p,m,fps

# The source has wrist markers but no independent DIP/PIP finger tracks.
# Corrections are applied after calibration in anatomical joint space.
def align(a,b):
 a=unit(a);b=unit(b)
 cross=np.cross(a,b)
 axis=unit(cross)
 angle=np.arctan2(np.linalg.norm(cross,axis=-1),np.sum(a*b,axis=-1))
 return Rotation.from_rotvec(axis*angle[...,None]).as_matrix()

def convert(name):
 p,m,fps=bvh(name)
 assert abs(fps-120.)<.1, 'Expected 120 Hz CMU capture'
 ids=np.arange(2,len(p['Head'])-2,2)
 n=len(ids)
 # Center each take at the pelvis. Preserve sway instead of copying root drift.
 track=(p['Hips'][ids]-np.median(p['Hips'][ids],axis=0))*.057
 track[:,[0,2]]*=.59
 pos=np.zeros((n,len(rest),3))
 rot=np.broadcast_to(np.eye(3),(n,len(rest),3,3)).copy()
 for i,j in [(1,'Hips'),(2,'LowerBack'),(3,'Spine'),(4,'Spine1'),(5,'Neck1'),(6,'Head')]:
  rot[:,i]=m[j][ids]
 # Compensate for the capture headband pitch. Limit excessive neck flexion
 # below the jawline of the scanned head, not the yaw of the recorded take.
 relative=trans(rot[:,4])@rot[:,6]
 angles=Rotation.from_matrix(relative).as_euler('YXZ')
 angles[:,1]-=np.median(angles[:,1])*.73
 angles[:,1]=np.clip(angles[:,1],-.31,.195)
 angles[:,2]=np.clip(angles[:,2],-.23,.23)
 angles[:,0]=np.clip(angles[:,0],-.94,.94)
 rot[:,5]=rot[:,4]@Rotation.from_euler('YXZ',angles*.39).as_matrix()
 rot[:,6]=rot[:,4]@Rotation.from_euler('YXZ',angles).as_matrix()
 pos[:,1]=rest[1]+track
 for i in [2,3,4,5,6]:
  par=parent[i]
  pos[:,i]=pos[:,par]+mv(rot[:,par],rest[i]-rest[par])
 for s,side in [(1,'Left'),(-1,'Right')]:
  thigh=55 if s==1 else 60
  shoulder=8 if s==1 else 32
  pos[:,thigh]=pos[:,1]+mv(rot[:,1],rest[thigh]-rest[1])
  for k,(joint,end) in enumerate([('UpLeg','Leg'),('Leg','Foot'),('Foot','ToeBase')]):
   i=thigh+k
   direction=(p[side+end]-p[side+joint])[ids]
   if k==2:
    basis=m[side+joint][ids]
    # Work boot has a flat sole and a much smaller heel than the BVH foot.
    ang=Rotation.from_matrix(basis).as_euler('YXZ')
    ang[:,1:]*=.24
    rot[:,i]=Rotation.from_euler('YXZ',ang).as_matrix()
   else:
    b=m[side+joint][ids]
    rot[:,i]=align(mv(b,rest[i+1]-rest[i]),direction)@b
   pos[:,i+1]=pos[:,i]+mv(rot[:,i],rest[i+1]-rest[i])
  rot[:,thigh+3:thigh+5]=rot[:,thigh+2,None]
  pos[:,thigh+4]=pos[:,thigh+3]+mv(rot[:,thigh+3],rest[thigh+4]-rest[thigh+3])
  clav=shoulder-1
  pos[:,clav]=pos[:,4]+mv(rot[:,4],rest[clav]-rest[4])
  rel=mv(trans(rot[:,4]),(p[side+'Arm']-p['Neck'])[ids])*.051
  rel-=rel.mean(0)
  pivot=np.array([s*.211,.155,-.022])+np.clip(rel,-.021,.021)
  pos[:,shoulder]=pos[:,4]+mv(rot[:,4],pivot)
  rot[:,clav]=rot[:,4]
  # Maintain enough clearance for the bulky sleeves and the plate carrier.
  for k,(start,end) in enumerate([('Arm','ForeArm'),('ForeArm','Hand')]):
   i=shoulder+k
   d=unit((p[side+end]-p[side+start])[ids])
   tentative=pos[:,i]+d*(.286 if k==0 else .256)
   local=mv(trans(rot[:,4]),tentative-pos[:,4])
   limit=np.clip((.26-local[:,2])/.138,0,1)*(.234 if k==0 else .223)
   local[:,0]=s*np.maximum(local[:,0]*s,limit)
   target=pos[:,4]+mv(rot[:,4],local)
   d=unit(target-pos[:,i])
   b=m[side+start][ids]
   rot[:,i]=align(mv(b,rest[i+1]-rest[i]),d)@b
   pos[:,i+1]=pos[:,i]+d*(.286 if k==0 else .256)
  palm=shoulder+2
  b=m[side+'Hand'][ids]
  rot[:,palm]=align(mv(m[side+'ForeArm'][ids],rest[palm]-rest[palm-1]),d)@b
  # Vary finger spread and curl with wrist motion. Thumb opposes the fingers.
  speed=np.linalg.norm(np.gradient(pos[:,palm],axis=0),axis=-1)*60
  t=np.arange(n)/60.
  grip=np.clip(.21+speed*.37+.08*np.sin(2.14*t+s)+(.21 if name=='77_03' else .0),.12,.71)
  if name=='77_05' and s<0:grip[:]=.89
  for i in range(palm+1,palm+21):
   par=parent[i];finger=(i-palm-1)//4;section=(i-palm-1)%4
   pos[:,i]=pos[:,par]+mv(rot[:,par],rest[i]-rest[par])
   bend=(grip+[.0,.07,.21,.145,.0][finger]+.035*np.sin(t*3.7+finger))*[.91,1.13,.68,0.][section]
   axis=np.array([0.,.0,-s])
   if finger==4:
    axis=unit(np.array([.11,-s,-s*.28]))
    bend=(.19+grip*.52)*[1.,.66,.62,0.][section]
   rot[:,i]=rot[:,par]@Rotation.from_rotvec(bend[:,None]*axis).as_matrix()
 # Ground the stance after retargeting. Blend the short loop overlap with
 # normalized quaternions so there is no T pose, discontinuity or foot pop.
 floor=np.minimum(pos[:,57,1],pos[:,62,1])
 pos[:,1:,1]+=(.088-floor)[:,None]
 q=Rotation.from_matrix(rot.reshape(-1,3,3)).as_quat().reshape(n,-1,4)
 w=36
 k=np.arange(w)/float(w)
 k=(k*k*(3-2*k))[:,None,None]
 a=q[-w:];b=q[:w]
 a*=np.where(np.sum(a*b,axis=-1,keepdims=True)<0,-1,1)
 q[-w:]=unit(a*(1-k)+b*k)
 pos[-w:]=pos[-w:]*(1-k)+pos[:w]*k
 result=np.concatenate((pos[w:],q[w:]),axis=2)
 print(name,len(result),'wrist limits',pos[:,34].min(0).round(3),pos[:,34].max(0).round(3),'neck elevation',pos[:,6,1].min().round(3))
 return result

def generate():
 motions=[convert(j) for j in ['standing','77_02','77_03','77_05']]
 with open(OUT/'capture.bin','wb') as f:
  np.array([len(rest),len(motions),*[len(m) for m in motions]],'<i4').tofile(f)
  rest.astype('<f4').tofile(f)
  for motion in motions:motion.astype('<f4').tofile(f)

if __name__=='__main__':generate()
