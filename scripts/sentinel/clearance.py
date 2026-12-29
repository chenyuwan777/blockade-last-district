"""Head, collar and optical envelope diagnostics across every retargeted frame."""
from capture import OUT, rest, Rotation, trans, mv, np
from scipy.spatial import cKDTree

def vertices(key):
 with (OUT/(key+'.bin')).open('rb') as f:
  n=np.fromfile(f,'<u4',4)[0]
  return np.fromfile(f,'<f4',int(n)*3).reshape(-1,3)

def check():
 garment=vertices('uniform')
 collar=garment[(garment[:,1]>1.488)&(abs(garment[:,0])<.108)]
 tree=cKDTree(collar)
 # Sample the underside and front corners of the chin cup and lower edge
 # of the ear seals. Distances are vertex samples, not continuous collisions.
 probes=np.array([[x,y,z] for x in [-.024,0,.024] for y in [1.555,1.564] for z in [.038,.063]]+
     [[x,1.621,z] for x in [-.101,.101] for z in [-.064,.009]])
 with (OUT/'capture.bin').open('rb') as f:
  n,t=np.fromfile(f,'<u4',2)
  lengths=np.fromfile(f,'<u4',t)
  bind=np.fromfile(f,'<f4',n*3).reshape(-1,3)
  assert np.allclose(rest,bind)
  for count in lengths:
   data=np.fromfile(f,'<f4',count*n*7).reshape(count,n,7)
   assert np.isfinite(data).all()
   assert np.allclose(np.linalg.norm(data[:,:,3:],axis=-1),1.,atol=.00001)
   def basis(i):return Rotation.from_quat(data[:,i,3:]).as_matrix()
   world=mv(basis(6)[:,None],probes-rest[6])+data[:,6,None,:3]
   local=mv(trans(basis(4))[:,None],world-data[:,4,None,:3])+rest[4]
   distances=tree.query(local)[0]*1000.
   print(int(count),'frames. Nearest collar samples (mm): chin',round(distances[:,:12].min(),2),'ears',round(distances[:,12:].min(),2))
   print('Seam motion at loop (mm)',round(np.linalg.norm(data[-1,6,:3]-data[0,6,:3])*1000,2))
   assert distances[:,12:].min()>2.
   assert distances[:,:12].min()>2.
 # Bound the eyepieces by a rectangular section. With hinge angle in
 # [-2.56, 0], minimum z is at the nearest y corner and a z endpoint.
 p=vertices('head')
 upper=p[(abs(p[:,0])<.065)&(p[:,1]>1.651)]
 a=np.linspace(-2.56,0,181)
 tube=np.array([[.032,-.077+dy,dz] for dy in [-.024,.024] for dz in [-.047,.079]])
 sweep=mv(Rotation.from_euler('X',a).as_matrix()[:,None],tube)+[0.,1.773,.154]
 print('Optics back envelope z (mm)',round(sweep[:,:,2].min()*1000,2),'upper face front',round(upper[:,2].max()*1000,2))
 assert sweep[:,:,2].min()>upper[:,2].max()

if __name__=='__main__':check()
