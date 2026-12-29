"""Single continuous skinned combat uniform. Lofts, seam allowances and compression folds in metres."""
from scan import *
pieces=[]
def loft(p,bones,shares,kind,reverse=False):
 # p: level x circumference x XYZ. UV is cumulative length (weave follows cloth).
 rows,cols=p.shape[:2]
 j,i=np.mgrid[0:rows-1,0:cols]
 a=(j*cols+i).ravel();b=(j*cols+(i+1)%cols).ravel()
 t=np.stack([np.column_stack([a,b,a+cols]),np.column_stack([a+cols,b,b+cols])]).reshape(-1,3)
 if reverse:t=t[:,::-1]
 uv=np.zeros((rows,cols,2))
 uv[:,1:,0]=np.cumsum(np.linalg.norm(p[:,1:]-p[:,:-1],axis=-1).mean(0))
 uv[1:,:,1]=np.cumsum(np.linalg.norm(p[1:]-p[:-1],axis=-1).mean(1))[:,None]
 col=np.zeros((rows,cols,4))
 col[:,:,0]=kind/10.
 col[:,:,1]=np.arange(cols)/cols
 col[:,:,2]=np.arange(rows)[:,None]/(rows-1)
 col[:,:,3]=1.
 bind=np.zeros((rows,cols,4),int);weight=np.zeros((rows,cols,4))
 for k,bi in enumerate(bones):
  bind[:,:,k]=bi
  weight[:,:,k]=np.broadcast_to(np.reshape(shares[k],(-1,1)),(rows,cols))
 pieces.append((p.reshape(-1,3),t,uv.reshape(-1,2),col.reshape(-1,4),bind.reshape(-1,4),weight.reshape(-1,4)))

def roundp(x,e=.77):return np.sign(x)*np.abs(x)**e
def grid(h,c):return np.linspace(0.,1.,h)[:,None],np.arange(c)[None,:]*2*np.pi/c
def torso():
 t,a=grid(132,104)
 a=a+np.pi
 y=.878+t*.657
 heights=[.878,.894,.964,1.02,1.097,1.25,1.38,1.465,1.49,1.512,1.535]
 width=np.interp(y,heights,[.177,.184,.176,.16,.161,.182,.211,.216,.198,.13,.048])
 deep=np.interp(y,heights,[.148,.149,.14,.125,.129,.131,.144,.132,.114,.082,.048])
 crease=.0044*np.sin(y*84.+3*np.sin(a*3.)+.92*np.sin(7*a))+.0023*np.sin(y*173.+2*np.cos(a*7.))
 crease*=.32+.72*np.exp(-((y-1.07)/.137)**2)
 p=np.stack(((width+crease)*roundp(np.sin(a)),y+.004*np.sin(3*a)-.026*smooth(1.468,1.535,y),-.018+(deep+crease)*roundp(np.cos(a))),-1)
 lower=smooth(1.129,.98,y);upper=smooth(1.066,1.25,y)
 loft(p,[1,2,4],[lower,1-lower-upper,upper],0)
 # High, curved stand collar with a turned-in edge, neck gasket and rolled base.
 for inside in [False,True]:
  t,a=grid(42,106)
  extent=.036 if inside else .038
  r=(.108 if inside else .142)-(.033 if inside else .048)*smooth(0.,.7,t)
  r=r+.0028*np.sin(5*a+15*t)+.0018*np.sin(17*a+11*t)
  r-=smooth(.884,1.,t)*(.026 if inside else .012)
  y=1.463+extent*t+.004*np.sin(2*a)-.006*np.cos(a)-.009*smooth(.91,1.,np.cos(a))
  p=np.stack((r*np.sin(a),y,-.046+r*np.cos(a)*1.03),-1)
  loft(p,[4],[1.],1 if inside else 0)
 # Turned fabric around the throat, rolled down to clear the chin strap.
 t,a=grid(45,144)
 r=.122-.039*t+.0039*np.sin(21*t+3.24*np.sin(a*2))+.0017*np.sin(40*t+4*a)+.002*np.sin(11*a)
 r-=.024*smooth(.872,1,t)
 y=1.471+.08*t+.004*np.sin(3*a+1.24)-.006*np.cos(a)-.0175*t*smooth(-.12,.4,np.cos(a))
 p=np.stack((r*np.sin(a),y,-.035+r*np.cos(a)*1.094),-1)
 loft(p,[4],[1.],1)
 # A soft throat insert, behind the collar. Closes the underside at all elevations.
 t,a=grid(12,76)
 r=.114-.099*t
 loft(np.stack((r*np.sin(a),1.484+.028*t+0*a,-.047+r*np.cos(a)),axis=-1),[4],[1.],1)
def arms(side):
 upper=8 if side==1 else 32
 elbow=upper+1;wrist=upper+2
 t,a=grid(147,74)
 x=.132+t*.574
 z=np.interp(x,[.192,.443,.683],[-.065,-.073,-.065])
 radius=np.interp(x,[.132,.156,.185,.213,.264,.359,.39,.438,.466,.51,.598,.651,.674,.705],[.00001,.073,.096,.098,.09,.081,.077,.071,.073,.075,.062,.055,.049,.042])
 bends=smooth(.252,.4,x)*smooth(.687,.63,x)
 height=.0054*np.sin(117*x+3*np.sin(3*a+12*x))+.0036*np.sin(176*x+1.7*np.sin(6*a-18*x))
 fold=np.sin(268*x+3*np.sin(a*2.7)+1.8*np.cos(7*a))
 r=radius+bends*(.61*height+.0021*fold)+.006*np.exp(-((x-.471)/.07)**2)*np.cos(8*a+48*x)
 r+=.0022*np.cos(9*a-7*x)*smooth(.14,.204,x)
 r+=.00235*np.exp(-((x-.66)/.005)**2)
 p=np.stack((side*(x+.003*bends*np.sin(8*a)),1.455+r*np.cos(a),z+r*np.sin(a)*.952),-1)
 u=1.-smooth(.388,.495,x);end=.47*smooth(.64,.698,x)
 joint=1.-smooth(.133,.192,x)
 loft(p,[upper,elbow,wrist,4],[u-joint,1.-u-end,end,joint],0,side<0)
 for c,lo,hi,R in [(1,.656,.701,.055),(2,.696,.717,.043)]:
  t,a=grid(18,68)
  x=lo+t*(hi-lo)
  r=R-.009*t-.006*smooth(.837,1,t)+.0013*np.cos(42*a)*c*.5
  p=np.stack((side*(x+0*a),1.455-.003*t+r*np.cos(a),-.065+r*np.sin(a)*1.08),-1)
  w=smooth(.637,.717,x)*.77
  loft(p,[elbow,wrist],[1-w,w],c,side<0)
def pants(side):
 thigh=55 if side==1 else 60
 t,a=grid(157,84); y=.086+t*.931
 width=np.interp(y,[.086,.121,.194,.233,.379,.46,.545,.65,.719,.89,.995,1.017],[.06,.065,.071,.075,.078,.074,.078,.089,.096,.106,.092,.058])
 crease=.0057*np.sin(y*81.+2.6*np.sin(a*3+13*y))+.0026*np.sin(y*162.+np.cos(a*6.-22*y)*2.)
 strength=.5+.5*np.cos(13*y+.1)
 r=width+crease*(.34+.66*strength)+.0029*np.sin(9*a+24*y)
 p=np.stack((.091*side+r*roundp(np.sin(a)),y+.004*np.sin(3*a),-.039+r*1.16*roundp(np.cos(a))),-1)
 upper=smooth(.474,.599,y);boot=smooth(.224,.112,y)
 loft(p,[thigh,thigh+1,thigh+2],[upper,1-upper-boot,boot],0)
 for material in [3,4]:
  t,a=grid(42,72)
  if material==3:
   sy=np.array([.027,.052,.077,.095,.121,.162,.209,.234,.242])
   y=.027+t*.215
   front=np.interp(y,sy,[.153,.155,.15,.132,.041,.003,-.012,-.016,-.084])
   back=np.interp(y,sy,[-.165,-.162,-.155,-.152,-.147,-.143,-.14,-.144,-.08])
   rx=np.interp(y,sy,[.066,.064,.062,.06,.06,.066,.068,.073,.006])
  else:
   y=.005+t*.039
   front=.166-.008*np.abs(2*t-1)**4;back=-.166+.004*np.abs(2*t-1)**4
   rx=.07-.006*np.abs(2*t-1)**4
  z=(front+back)*.5+(front-back)*.5*roundp(np.cos(a),.68)
  p=np.stack((.091*side+rx*roundp(np.sin(a),.81),y+.007*smooth(.1,.16,z),z),-1)
  loft(p,[thigh+2],[1.],material)
def generate():
 torso()
 for side in [1,-1]:
  arms(side);pants(side)
 p,t,uv,c,b,w=zip(*pieces)
 tri=np.concatenate([q+offset for q,offset in zip(t,np.cumsum([0]+[len(x) for x in p]))])
 pts=np.vstack(p)
 assert np.allclose(np.vstack(w).sum(1),1.)
 print('Tailored clothing',len(pts),len(tri))
 with (OUT/'uniform.bin').open('wb') as f:save_surface(f,pts,tri,norm(pts,tri),np.vstack(uv),np.vstack(c),weights=(np.vstack(b),np.vstack(w)))
if __name__=='__main__':generate()
