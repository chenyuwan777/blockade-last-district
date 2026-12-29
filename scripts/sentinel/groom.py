"""Generate actual swept stubble, brows, eyelashes and cropped scalp fibres."""
from scan import *
rng=np.random.default_rng(38)
def build_part(s,scalp):
 p=s['p'];normals=s['normal'];tri=s['tri'];coords=s['coords']
 a,b,c=p[:,0][tri].transpose(1,0,2)
 area=np.linalg.norm(np.cross(b-a,c-a),axis=1)
 count=195000
 ids=rng.choice(len(tri),count,p=area/area.sum())
 t=tri[ids]
 w=rng.exponential(size=(count,3))
 w/=w.sum(1)[:,None]
 x,y,z=np.einsum('ij,ijk->ik',w,coords[t]).T
 x=x+.078
 dx=np.abs(x)
 direction=np.sign(x)
 rv=rng.random(len(x))
 if scalp:
  mask=(y>2.965-.75*smooth(.61,1.185,dx)-1.12*smooth(1.47,-.77,z)-.096*np.cos(5*x)+.09*rv)&(dx<1.65)&(y>1.26)
  mask|=(z<-.675)&(y>1.14+.14*np.sin(4.*x)+.08*rv)
  mask&=rv<.69
  mask&=(y>1.9)|(z<-.41)
  broad=np.zeros(count,bool);lashes=broad;lip=broad
 else:
  browcurve=2.049-.24*(dx-.67)**2-.12*smooth(.77,1.2,dx)
  broad=(np.abs(y-browcurve)<(.087-.036*rv)*smooth(.14,.32,dx)*smooth(1.245,.965,dx))&(z>1.53)
  lip=(dx<.486)&(y>.528-.052*dx)&(y<.743-.19*dx)&(z>2.1)
  beard=(y<.045+.88*dx**2+.078*rv)&(y>-.77)&(z>1.036)&(dx<1.36)&((dx>.553)|(y<.114))&(rv<.72)
  lashes=(abs(dx-.618)<.229)&(y>1.718)&(y<1.842)&(z>1.777)&(z<1.957)&(normals[t[:,0],0,1]<-.44)
  mask=beard|lip|broad|lashes
  mask&=(z>1.083)
 t=t[mask];w=w[mask];x=x[mask];y=y[mask];z=z[mask];d=direction[mask]
 broad=broad[mask];lashes=lashes[mask];lip=lip[mask]
 total=len(t)
 print('Cropped scalp' if scalp else 'Brow / lashes / stubble',total,broad.sum(),lashes.sum())
 axis=np.column_stack([.22*d,-np.ones(total),np.zeros(total)])
 axis[broad,0]=d[broad];axis[broad,1]=.49-.86*np.abs(x[broad])
 axis[lashes]=[0.,.22,1.]
 if scalp:axis=np.column_stack([.29*d,.45*np.ones(total),-np.ones(total)])
 axis+=rng.normal(0,.18,(total,3))
 length=np.where(broad,.0044,np.where(lashes,.00365,np.where(lip,.00134,.00107)))
 if scalp:length=.0036+.0044*smooth(2.65,3.59,y)
 length*=rng.uniform(.52,1.34,total)
 width=rng.uniform(.000042,.000081,(total,1))
 palette=rng.random(total)
 color=np.outer(.43+.92*palette,[.045,.021,.011,1.])
 color[palette<.042]=[.137,.114,.09,1.]
 color[:,3]=1.
 colors=np.repeat(color,5,axis=0)
 faces=np.array([[0,2,1],[1,2,3],[2,4,3]])[None]+np.arange(total)[:,None,None]*5
 def comb(frame):
  root=np.einsum('ij,ijk->ik',w,p[:,frame][t])
  n=unit(np.einsum('ij,ijk->ik',w,normals[:,frame][t]))
  cross=unit(np.cross(n,axis))
  tan=unit(np.cross(cross,n))
  lift=np.where(broad,.21,np.where(lashes,.67,.94))
  if scalp:lift=np.full(total,.64)
  offset=length[:,None]*unit(tan+lift[:,None]*n)
  mid=root+.52*offset+.123*length[:,None]*n
  tip=root+offset
  delta=width*cross
  points=np.stack([root-delta,root+delta,mid-.79*delta,mid+.79*delta,tip],axis=1)
  return points.reshape(-1,3),np.repeat(n,5,axis=0)
 xyz,no=comb(0)
 with (OUT/('crop.bin' if scalp else 'whiskers.bin')).open('wb') as f:
  save_surface(f,xyz,faces.reshape(-1,3),no,np.zeros((len(xyz),2)),colors,[] if scalp else [comb(i) for i in range(1,5)])
if __name__=='__main__':
 s=dict(np.load(SRC/'surface.npz'))
 for scalp in [False,True]:build_part(s,scalp)
