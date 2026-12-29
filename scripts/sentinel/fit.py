"""Numeric cut-clearance checks on the deformed surface; no rendering."""
from capture import *
def depth(v,tri,x,y):
 p=v[tri]
 cut=(p[:,:,0].min(1)<x)&(p[:,:,0].max(1)>x)&(p[:,:,1].min(1)<y)&(p[:,:,1].max(1)>y)
 a,b,c=p[cut].transpose(1,0,2)
 d=np.stack((b[:,:2]-a[:,:2],c[:,:2]-a[:,:2]),-1)
 l=np.linalg.det(d)
 sel=abs(l)>1.e-15
 coord=np.linalg.solve(d[sel],(np.array([x,y])-a[sel,:2])[...,None])[:,:,0]
 keep=(coord.min(1)>=-1e-6)&(coord.sum(1)<=1.000001)
 w=np.column_stack((1.-coord.sum(1),coord))
 z=np.sum(p[cut][sel,:,2]*w,1)[keep]
 return max(z,default=-5.)
if __name__=='__main__':
 s=np.load(SRC/'surface.npz');allp=s['p'];tri=s['tri']
 for cx in (-.703,.531):
  v=(allp-np.array([.078*.0514,1.609,-.029]))/.0514
  good=(abs(v[:,0,0]-cx)<.46)&(abs(v[:,0,1]-1.7)<.41)&(v[:,0,2]>1.1)
  t=tri[good[tri].any(axis=1)]
  print(cx,'rays: topmost facial surface in pupil band')
  for dx in [-.19,-.10,.0,.10,.19]:
   print(dx,np.array([depth(v[:,0],t,cx+dx,y) for y in [1.58,1.62,1.645,1.68,1.71,1.74,1.77,1.81,1.86]]).round(3))
  print('blink', [round(depth(v[:,1],t,cx,y),3) for y in [1.615,1.64,1.697,1.742,1.81]])
