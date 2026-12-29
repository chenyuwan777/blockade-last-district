"""Offline Cycles bust from Godot's exact meshes, bones and equipment transforms."""
import bpy, numpy as np, json, sys
from pathlib import Path
from mathutils import Matrix, Vector
root=Path(__file__).resolve().parents[2]
base=root/'native/sentinel'
dst=root/'design/blockade/sentinel'
dst.mkdir(exist_ok=True)
src=root/'tools/assets-downloads/portrait'
data=json.loads((src/'pose.json').read_text())
pose=np.array(data['pose']).reshape(-1,3,4)
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES';s.cycles.device='CPU'
s.render.resolution_percentage=100
s.cycles.use_denoising=True;s.cycles.max_bounces=6;s.cycles.adaptive_threshold=.029
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.world=bpy.data.worlds.new('Studio')
s.world.color=(.083,.109,.137)
M={}
def mat(key,c,r=.5,metal=0):
 if key in M:return M[key]
 m=bpy.data.materials.new(key);m.use_nodes=True
 b=m.node_tree.nodes.get('Principled BSDF')
 b.inputs['Base Color'].default_value=(*c,1.)
 b.inputs['Roughness'].default_value=r
 b.inputs['Metallic'].default_value=metal
 M[key]=m
 return m
def node(m,k):
 return m.node_tree.nodes.new('ShaderNode'+k)
def link(m,out,inp):
 m.node_tree.links.new(out,inp)
def image(m,what,linear=False):
 n=node(m,'TexImage')
 n.image=bpy.data.images.load(str(base/what),check_existing=True)
 if linear:n.image.colorspace_settings.name='Non-Color'
 return n.outputs[0]
def bump(m,fac,depth,strength):
 n=node(m,'Bump');n.inputs['Strength'].default_value=strength;n.inputs['Distance'].default_value=depth
 link(m,fac,n.inputs['Height'])
 link(m,n.outputs[0],m.node_tree.nodes['Principled BSDF'].inputs['Normal'])
def noise(m,scale,w=2,mode='Object'):
 t=node(m,'TexCoord')
 n=node(m,'TexNoise');n.inputs['Scale'].default_value=scale;n.inputs['Detail'].default_value=w
 link(m,t.outputs[mode],n.inputs[0])
 return n.outputs[0]
def ramp(m,src,steps):
 n=node(m,'ValToRGB');c=n.color_ramp
 for i,(t,rgb) in enumerate(steps):
  el=c.elements[i] if i<2 else c.elements.new(t)
  el.position=t
  el.color=(*rgb,1.)
 link(m,src,n.inputs[0])
 return n.outputs[0]
face=mat('Infinite • CC BY Lee Perry-Smith',(.41,.215,.108))
b=face.node_tree.nodes['Principled BSDF']
dye=node(face,'MixRGB');dye.blend_type='MULTIPLY';dye.inputs[0].default_value=1.
dye.inputs[2].default_value=(.85,.763,.704,1.)
link(face,image(face,'lambertian.jpg'),dye.inputs[1])
link(face,dye.outputs[0],b.inputs['Base Color'])
link(face,ramp(face,image(face,'Map-SPEC.jpg',True),[(0,(.627,)*3),(1,(.285,)*3)]),b.inputs['Roughness'])
b.inputs['Subsurface Weight'].default_value=.15
b.inputs['Subsurface Scale'].default_value=.0023
bump(face,image(face,'Disp.jpg',True),.0011,.796)
hair=mat('Stubble',(.045,.018,.008),.674)
attr=node(hair,'Attribute');attr.attribute_name='Fibres'
link(hair,attr.outputs[0],hair.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
cloth=mat('Field twill',(.157,.144,.061),.876)
b=cloth.node_tree.nodes['Principled BSDF']
b.inputs['Sheen Weight'].default_value=.128
layers=[(.27,(.25,.226,.151)),(.38,(.262,.219,.133)),(.39,(.127,.141,.071)),(.48,(.084,.089,.049)),(.49,(.174,.141,.082)),(.56,(.16,.143,.077)),(.575,(.106,.063,.033)),(.628,(.084,.052,.027)),(.64,(.026,.028,.021)),(.702,(.03,.028,.019)),(.721,(.26,.25,.153))]
macro=noise(cloth,14.,4,'UV')
mid=noise(cloth,56.,2,'UV')
mix=node(cloth,'MixRGB');mix.inputs[0].default_value=.253
link(cloth,macro,mix.inputs[1]);link(cloth,mid,mix.inputs[2])
tone=ramp(cloth,mix.outputs[0],layers)
grain=node(cloth,'MixRGB');grain.blend_type='MULTIPLY';grain.inputs[0].default_value=.367
link(cloth,tone,grain.inputs[1]);link(cloth,noise(cloth,472,2,'UV'),grain.inputs[2])
link(cloth,grain.outputs[0],b.inputs['Base Color'])
bump(cloth,noise(cloth,1197.,2,'UV'),.00043,.76)
plain=mat('Seal',(.031,.034,.024),.81)
bump(plain,noise(plain,1031.,2,'UV'),.00045,.78)
plain.node_tree.nodes['Principled BSDF'].inputs['Sheen Weight'].default_value=.095
def objmesh(n,verts,inds,m,uv=None,c=None):
 mesh=bpy.data.meshes.new(n)
 mesh.from_pydata(verts.tolist(),[],inds.tolist())
 obj=bpy.data.objects.new(n,mesh);s.collection.objects.link(obj)
 mesh.materials.append(m)
 mesh.polygons.foreach_set('use_smooth',np.ones(len(inds),dtype=bool))
 if uv is not None:
  u=mesh.uv_layers.new()
  u.data.foreach_set('uv',np.asarray(uv[inds.ravel()],dtype='f').ravel())
 if c is not None:
  layer=mesh.color_attributes.new(name='Fibres',type='FLOAT_COLOR',domain='POINT')
  layer.data.foreach_set('color',c.ravel())
 return obj
def apply(p,t):return np.einsum('...ij,...j->...i',t[...,:3],p)+t[...,3]
def emit(key,m):
 with (base/(key+'.bin')).open('rb') as f:
  n,l,q,w=np.fromfile(f,'<u4',4)
  def get(k):return np.fromfile(f,'<f4',int(n)*k).reshape(-1,k)
  v=get(3);no=get(3);uv=get(2);c=get(4)
  tri=np.fromfile(f,'<i4',l).reshape(-1,3)[:,::-1]
  if w:
   bones=np.fromfile(f,'<i4',int(n)*4).reshape(-1,4);weights=get(4)
   xyz=(apply(v[:,None,:],pose[bones])*weights[:,:,None]).sum(1)
  else:
   initial=v.copy()
   for k in range(q):
    v+=(get(3)-initial)*[0.,.22,.23,.51][k];get(3)
   xyz=apply(v,pose[6])
   if key=='head':
    t=np.clip((1.583-v[:,1])/.083,0,1)[:,None];t=t*t*(3-2*t)
    xyz=xyz*(1-t)+apply(v,pose[4])*t
    uv[:,1]=1.-uv[:,1]
  o=objmesh(key,xyz,tri,m,uv,c if m==hair else None)
  if m==cloth:
   o.data.materials.append(plain)
   o.data.polygons.foreach_set('material_index',np.int32(c[tri[:,0],0]>.05))
emit('head',face)
emit('whiskers',hair)
emit('helmet',cloth)
emit('uniform',cloth)
def homogeneous(t):
 return Matrix(np.vstack([t,[0.,0.,0.,1.]]))
def put(name,mesh,m,T):
 obj=bpy.data.objects.new(name,mesh)
 s.collection.objects.link(obj)
 obj.matrix_world=homogeneous(T)
 obj.material_slots[0].link='OBJECT'
 obj.material_slots[0].material=m
 return obj
def prototype(kind):
 if kind in forms:return forms[kind]
 if kind=='pole':bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=.5,depth=1,rotation=(1.5707963,0,0))
 elif kind=='ring':bpy.ops.mesh.primitive_torus_add(major_radius=.46,minor_radius=.04,rotation=(1.5707963,0,0))
 elif kind=='orb':bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=.5)
 else:bpy.ops.mesh.primitive_cube_add(size=1.)
 ob=bpy.context.object
 ob.data.transform(ob.matrix_world)
 ob.data.materials.append(plain)
 if kind in ('round','bevel'):
  b=ob.modifiers.new('Rounds','BEVEL');b.width=.12 if kind=='round' else .034;b.segments=4
  bpy.ops.object.modifier_apply(modifier=b.name)
 if kind in ('orb','ring'):
  for p in ob.data.polygons:p.use_smooth=True
 forms[kind]=ob.data
 bpy.data.objects.remove(ob,do_unlink=True)
 return forms[kind]
forms={}
for kind,finish,c,t in data['items']:
 key=str((finish,c))
 if key not in M:
  m=mat(key,c,{6:.808,8:.067,3:.332}.get(finish,.601),{3:.64,8:.41}.get(finish,0))
  if finish in [0,6]:bump(m,noise(m,78),.00045,.647)
 put(kind,prototype(kind),M[key],np.array(t).reshape(3,4))
# Spherical limbus and uneven radial iris filaments on the deformed eyeballs.
for x in [-.703,.531]:
 a=np.linspace(0,np.pi,181)[:,None]
 t=np.arange(216)[None,:]*2*np.pi/216
 r=np.sin(a)
 p=np.stack([r*np.cos(t),r*np.sin(t),np.cos(a)+0*t],2)
 xyz=p*[.01625,.01368,.013837]+[(x+.078)*.0514,1.609+1.702*.0514,-.029+1.497*.0514]
 k=np.arange(180*216).reshape(180,216);j=np.roll(k,-1,1)
 tri=np.concatenate([np.stack([k,k+216,j],2),np.stack([j,k+216,j+216],2)]).reshape(-1,3)
 eye=mat('Eye',(.131,.115,.074),.083)
 if not eye.node_tree.nodes.get('Attribute'):
  attr=node(eye,'Attribute');attr.attribute_name='Fibres'
  link(eye,attr.outputs[0],eye.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
 rad=np.linalg.norm(p[:,:,:2]*[1.13,.955],axis=2)
 col=np.ones((*rad.shape,4),'f')
 iris=(.84+.257*np.sin(t*62+rad*11)+.18*np.sin(t*115+rad*8)+.134*np.sin(t*139+rad*35))
 col[:,:,:3]=iris[:,:,None]*[.082,.073,.036]
 col[rad<.143,:3]=.002
 col[rad>.34,:3]*=.29
 col[rad>.392,:3]=[.557,.512,.46]
 col[:,:,:3]*=np.clip(1.-p[:,:,1:2],.46,1.)
 objmesh('Iris',apply(xyz.reshape(-1,3),pose[6]),tri,eye,c=col)
target=Vector(apply([0,1.686,.057],pose[6]))
def light(p,E,c,size):
 d=bpy.data.lights.new('Strip','AREA');d.energy=E;d.color=c;d.shape='RECTANGLE';d.size=size;d.size_y=size*1.48
 ob=bpy.data.objects.new('Strip',d);s.collection.objects.link(ob)
 ob.location=target+Vector(p);ob.rotation_euler=(target-ob.location).to_track_quat('-Z','Y').to_euler()
light((.61,.512,.57),9.38,(1.,.833,.675),.536)
light((-.46,.151,.46),1.68,(.579,.792,1.),.48)
light((-.427,.417,-.303),20.8,(.493,.732,1.),.31)
light((-.268,-.249,.663),1.07,(.43,.735,1.),.083)
light((.038,.124,.531),.55,(.96,.97,1.),.064)
light((.263,-.323,.51),1.13,(1.,.76,.61),.336)
cam=bpy.data.objects.new('Portrait',bpy.data.cameras.new('Portrait'))
s.collection.objects.link(cam);s.camera=cam
cam.data.lens=64.
cam.data.clip_start=.01
cam.location=target+Vector((.382,.041,.847))
axis=(cam.location-target).normalized()
right=Vector((0,1,0)).cross(axis).normalized()
cam.rotation_euler=Matrix([right,axis.cross(right),axis]).transposed().to_euler()
bpy.ops.mesh.primitive_cube_add(size=1,location=(0.,1.66,-1.1),scale=(4.,4.,.025))
bpy.context.object.data.materials.append(mat('Slate',(.024,.046,.063),.86))
draft='--' in sys.argv
s.render.resolution_x=834 if draft else 1800
s.render.resolution_y=s.render.resolution_x
s.cycles.samples=5 if draft else 36
s.render.filepath=str(src/'bust.png' if draft else dst/'Portrait.png')
bpy.ops.render.render(write_still=True)
