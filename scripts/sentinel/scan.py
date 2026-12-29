"""Rebuild a fitted anatomical head and live eyelids from the CC BY LPS scan.
Input assets stay in tools/assets-downloads/portrait. No flat facial proxies.
"""
from capture import *
from scipy.sparse import coo_matrix
from scipy.ndimage import map_coordinates
from PIL import Image
from shutil import copyfile

def smooth(lo,hi,v):
 t=np.clip((v-lo)/(hi-lo),0,1)
 return t*t*(3-2*t)
def norm(p,t):
 a,b,c=p[t].transpose(1,0,2)
 w=np.cross(b-a,c-a)
 sums=np.stack([np.bincount(t.ravel(),np.repeat(w[:,j],3),minlength=len(p)) for j in range(3)],1)
 return unit(sums)
def cc(x,f,uv):
 # Catmull-Clark stencils shared by the anatomical mesh and the lid/brow poses.
 n=len(x);m=len(f)
 F=x[f].mean(1)
 edge=np.stack([f,np.roll(f,-1,1)],-1).reshape(-1,2)
 e,idx=np.unique(np.sort(edge,axis=1),axis=0,return_inverse=True)
 idx=idx.reshape(-1)
 adj=coo_matrix((np.ones(4*m),(idx,np.repeat(np.arange(m),4))),shape=(len(e),m)).tocsr()
 E=(x[e[:,0]]+x[e[:,1]]+adj@F)*.25
 link=coo_matrix((np.ones(2*len(e)),(e.ravel(),np.repeat(np.arange(len(e)),2))),shape=(n,len(e))).tocsr()
 A=coo_matrix((np.ones(4*m),(f.ravel(),np.repeat(np.arange(m),4))),shape=(n,m)).tocsr()
 deg=np.maximum(1,np.asarray(link.sum(1)))
 V=(A@F+link@(x[e[:,0]]+x[e[:,1]]))/deg**2+x*(1.-3./deg)
 edgeidx=idx.reshape(-1,4)+n
 faces=np.stack([f,edgeidx,np.repeat((n+len(E)+np.arange(m))[:,None],4,axis=1),np.roll(edgeidx,1,1)],-1).reshape(-1,4)
 uvE=(uv+np.roll(uv,-1,axis=1))*.5
 out=np.stack([uv,uvE,np.repeat(uv.mean(1)[:,None],4,axis=1),np.roll(uvE,1,axis=1)],2)
 return np.vstack([V,E,F]),faces,out.reshape(-1,4,2)

def save_surface(file,p,t,n,uv,col,poses=(),weights=None):
 np.array([len(p),t.size,len(poses),int(weights is not None)],'<i4').tofile(file)
 for data in (p,n,uv,col):np.asarray(data,'<f4').tofile(file)
 np.asarray(t[:,::-1],'<i4').tofile(file)
 if weights is not None:
  np.asarray(weights[0],'<i4').tofile(file)
  np.asarray(weights[1],'<f4').tofile(file)
 for xyz,direction in poses:
  np.asarray(xyz,'<f4').tofile(file)
  np.asarray(direction,'<f4').tofile(file)
def build():
 lines=(SRC/'head.OBJ').read_text().splitlines()
 p=np.array([l.split()[1:] for l in lines if l.startswith('v ')],float)
 u=np.array([l.split()[1:3] for l in lines if l.startswith('vt ')],float)
 q=np.array([[a.split('/')[:2] for a in l.split()[1:]] for l in lines if l.startswith('f ')],int)-1
 f=q[:,:,0];uv=u[q[:,:,1]]
 assert np.bincount(f.ravel()).min()>=2
 # Work in the scan's centered space, where the neutral pupil separation is 1.23 units.
 p=(p-(p.max(0)+p.min(0))*.5)*(8.552642/np.ptp(p[:,0]))
 x,y,z=p.T
 print('Nose:',p[np.argmax(z)])
 # Pick each vertex's skin UV rather than a seam on the internal mouth/eye lining.
 v=np.full(len(p),-1.)
 np.maximum.at(v,f.ravel(),np.where(abs(uv[:,:,0]-.5)<.213,uv[:,:,1],-1.).ravel())
 # Retract the upper eyelids along their own loop. Leave the lower lash line at rest.
 opened=p.copy()
 for eye in (-.703,.531):
  d=(x-eye)/.293
  width=np.maximum(0.,1.-d*d)**.78
  border=np.exp(-((v-.7101)/.0128)**2)
  mask=width*border*smooth(1.64,1.82,z)*smooth(1.42,1.58,y)*(1.-smooth(1.87,2.01,y))*(v>.7041)
  opened[:,1]+=.181*mask
  opened[:,2]+=.009*mask
 # Independent brow raise, cheek contraction and jaw release.
 front=smooth(.7,1.57,z)
 dx=abs(x+.08)
 brow=opened.copy()
 brow[:,1]+=front*.061*np.exp(-((dx-.65)/.52)**2-((y-2.074)/.238)**2)
 brow[:,2]+=front*.014*np.exp(-((y-2.32)/.24)**2)
 jaw=opened.copy()
 jaw[:,1]-=.065*front*smooth(.39,.12,y)*smooth(-.97,-.49,y)
 jaw[:,2]-=.014*front*np.exp(-((y+.08)/.39)**2)
 jaw[:,0]+=.026*front*np.sign(x+.08)*np.exp(-((y-.385)/.18)**2-((dx-.405)/.18)**2)
 flare=opened.copy()
 flare[:,0]+=.021*np.sign(x+.08)*front*np.exp(-((dx-.28)/.142)**2-((y-.85)/.18)**2)
 flare[:,1]+=.025*front*np.exp(-((dx-.834)/.29)**2-((y-1.29)/.27)**2)
 poses=np.column_stack((opened,p,brow,jaw,flare))
 for level in range(2):poses,f,uv=cc(poses,f,uv)
 # Cut the scan beneath the actual mandible, and roll the lower neck into the collar.
 use=poses[f,1].max(1)>-1.79
 f=f[use];uv=uv[use]
 useful,inverse=np.unique(f.ravel(),return_inverse=True)
 poses=poses[useful].reshape(-1,5,3)
 f=inverse.reshape(-1,4)
 triangles=np.concatenate((f[:,[0,1,2]],f[:,[0,2,3]]))
 x,y,z=poses[:,0].copy().T
 for j in range(5):
  s=poses[:,j]
  shrink=smooth(-.60,-1.30,y)
  base=np.array([-.076,0.,-.417])
  r=np.linalg.norm((s-base)[:,[0,2]],axis=1)
  factor=1.-shrink*np.maximum(0,1.-1.01/np.maximum(.01,r))
  s[:,0]=(.078+s[:,0])*factor*.0514
  s[:,1]=1.609+s[:,1]*.0514-.053*shrink
  s[:,2]=-.029+((s[:,2]+.417)*factor-.417)*.0514+.012*shrink
 # Weld across UV seams for normal generation but keep the corner UVs for rendering.
 key=np.column_stack([f.ravel(),np.round(uv.reshape(-1,2),7)])
 vert,index=np.unique(key,axis=0,return_inverse=True)
 index=index.reshape(-1,4)
 tri=np.concatenate((index[:,[0,1,2]],index[:,[0,2,3]]))
 vi=vert[:,0].astype(int)
 tex=vert[:,1:].copy()
 tex[:,1]=1.-tex[:,1]
 normals=norm(poses[:,0],triangles)
 if normals[np.argmax(poses[:,0,2]),2]<0:
  tri=tri[:,::-1];triangles=triangles[:,::-1];normals=-normals
 # The measured displacement is sampled onto geometry too, with the lash margins protected.
 field=SRC/'bump.png' if (SRC/'bump.png').exists() else SRC/'Disp.jpg'
 pixels=np.asarray(Image.open(field))
 h=map_coordinates(pixels,(tex[:,1]*(pixels.shape[0]-1),tex[:,0]*(pixels.shape[1]-1)),order=1).astype(float)
 h=h/float(np.iinfo(pixels.dtype).max)
 h=np.bincount(vi,h-.5)/np.maximum(1,np.bincount(vi))
 h=np.clip(h*.0023,-.00083,.00083)*smooth(.03,.19,abs(y-1.72))
 poses+=normals[:,None]*h[:,None,None]
 normal=np.stack([norm(poses[:,i],triangles) for i in range(5)],1)
 col=np.column_stack([np.clip((x+.08)*.225+.5,0,1),np.clip((y+1.8)/5.81,0,1),np.clip((z+2.62)/5.28,0,1),np.ones(len(y))])
 with (OUT/'head.bin').open('wb') as out:
  save_surface(out,poses[vi,0],tri,normal[vi,0],tex,col[vi],[(poses[vi,i],normal[vi,i]) for i in range(1,5)])
 print('Head',len(vi),len(tri),field.name,'height',poses[:,0,1].min(),poses[:,0,1].max())
 np.savez(SRC/'surface.npz',p=poses,normal=normal,tri=triangles,coords=np.stack([x,y,z],axis=1))
 return poses,normal,triangles,np.stack([x,y,z],axis=1)

if __name__=='__main__':build()
