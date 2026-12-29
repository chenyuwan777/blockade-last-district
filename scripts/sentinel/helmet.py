"""Fit a high-cut shell and binding directly to the neutral measured head."""
from scan import *
CENTER=np.array([0.,1.725,-.022])
def rim(a):
 return 1.722+.026*np.cos(a)+.014*np.sin(a)**2+.007*np.cos(2*a)
def shell(t,a,dr=0.):
 v=t*np.pi/2
 x=.104*np.sin(a)*np.cos(v)
 y=rim(a)+(1.842-rim(a))*np.sin(v)
 z=.133*np.cos(a)*np.cos(v)
 return np.stack([x*(1.+dr/.104),y+dr*np.sin(v),z*(1.+dr/.133)+CENTER[2]],-1)
def build():
 pieces=[]
 def sheet(p,cloth,inside=False):
  r,c=p.shape[:2];k,i=np.mgrid[:r-1,:c]
  a=(k*c+i).ravel();b=(k*c+(i+1)%c).ravel()
  t=np.concatenate([np.stack((a,b,a+c),1),np.stack((b,b+c,a+c),1)])
  if inside:t=t[:,::-1]
  point=p.reshape(-1,3)
  col=np.zeros((len(point),4));col[:,0]=cloth/10.;col[:,3]=1.
  col[:,1]=np.tile(np.arange(c)/c,r)
  col[:,2]=np.repeat(np.arange(r)/r,c)
  pieces.append((point,t,col[:,1:3]*np.array([.717,.236]),col))
 u=np.linspace(0,.99998,77)[:,None];a=np.linspace(-np.pi,np.pi,184,endpoint=False)[None]
 p=shell(u,a,.00069*np.sin(13*a)*np.cos(u*1.57)+.00033*np.sin(24*a+u*12))
 sheet(p,0);sheet(shell(u,a,-.0065),4,True)
 # Edge roll, with a continuous rubber gasket around the entire rim.
 v=np.linspace(0,2*np.pi,21)[:,None]
 lip=shell(0.*v,a,.0059*np.cos(v)-.002)
 lip[:,:,1]+=.0051*np.sin(v)
 sheet(lip,4)
 # Intersect a sample of the scanned scalp with a meridional section.
 head=np.load(SRC/'surface.npz')['p'][:,0]
 x,y,z=(head-CENTER).T
 theta=np.arctan2(x/.104,z/.133)
 y0=rim(theta)
 above=head[:,1]>y0-.002
 d=np.sqrt((x/.104)**2+(z/.133)**2+((head[:,1]-y0)/(1.842-y0))**2)
 clearance=(1.-d[above].max())*.104
 print('minimum scalp shell allowance (mm)',round(1000*clearance,2))
 assert clearance>.007
 points,tri,uv,col=zip(*pieces)
 t=np.concatenate([q+off for off,q in zip(np.cumsum([0]+[len(i) for i in points]),tri)])
 p=np.vstack(points)
 with (OUT/'helmet.bin').open('wb') as f:save_surface(f,p,t,norm(p,t),np.vstack(uv),np.vstack(col))
if __name__=='__main__':build()
