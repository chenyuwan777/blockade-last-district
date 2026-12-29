"""Courtyard 17 | Original villa. Blender 5.2, Cycles CPU. Entirely generated 3D."""
import bpy, math, random, sys
from pathlib import Path
from math import cos,sin,pi,sqrt
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
root=Path(__file__).resolve().parents[2]
dst=root/'design/blockade/villa'
dst.mkdir(exist_ok=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.device='CPU'
scene.cycles.use_denoising=True
scene.cycles.use_adaptive_sampling=True
scene.cycles.adaptive_threshold=.026
scene.cycles.max_bounces=9
scene.cycles.diffuse_bounces=3
scene.cycles.glossy_bounces=4
scene.cycles.transmission_bounces=8
scene.cycles.sample_clamp_indirect=5.
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.view_settings.exposure=.17
scene.render.film_transparent=False
scene.render.use_persistent_data=False
bpy.context.preferences.filepaths.save_version=0
def layer(n):
 global col
 col=bpy.data.collections.new(n)
 scene.collection.children.link(col)
def put(n,mesh,pos):
 obj=bpy.data.objects.new(n,mesh)
 col.objects.link(obj)
 obj.location=pos
 return obj
layer('01    /    Atmosphere')
origin=put('Material coordinates',None,(0,0,0))
def rgb(c):
 return tuple(((int(c[k:k+2],16)/255.+.055)/1.055)**2.4 for k in (0,2,4))+(1.,)
def mat(name,c,r):
 m=bpy.data.materials.new(name)
 m.use_nodes=True
 b=m.node_tree.nodes.get('Principled BSDF')
 m.diffuse_color=rgb(c)
 b.inputs['Base Color'].default_value=rgb(c)
 b.inputs['Roughness'].default_value=r
 return m,b
def surface(name,c,r,metal=0,em=0,tr=0):
 m,b=mat(name,c,r)
 b.inputs['Metallic'].default_value=metal
 b.inputs['Transmission Weight'].default_value=tr
 if em:
  b.inputs['Emission Color'].default_value=rgb(c)
  b.inputs['Emission Strength'].default_value=em
 M[name]=m
 return m,b
M={}
def shell(n,p,v,f,material):
 mesh=bpy.data.meshes.new(n)
 mesh.from_pydata(v,[],f)
 mesh.materials.append(M[material])
 return put(n,mesh,p)
def box(n,p,d,m,bevel=.012):
 a,b,c=[i/2 for i in d]
 v=[(x*a,y*b,z*c) for z in [-1,1] for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]]
 faces=[(3,2,1,0),(4,5,6,7)]+[(j,(j+1)%4,(j+1)%4+4,j+4) for j in range(4)]
 o=shell(n,p,v,faces,m)
 if bevel:
  mod=o.modifiers.new('Soft arris','BEVEL')
  mod.width=min(min(d)*.29,bevel)
  mod.segments=3
  mod.harden_normals=True
 return o
def aim(o,target):
 o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def light(p,target,power,size,c=(1.,.59,.286)):
 data=bpy.data.lights.new('Luminaire','AREA')
 data.energy=power
 data.shape='DISK'
 data.size=size
 data.color=c
 o=put('Luminaire',data,p)
 aim(o,target)
 return o
def camera(n,pos,target,mm):
 c=put(n,bpy.data.cameras.new(n),pos)
 c.data.lens=mm
 c.data.clip_end=400.
 aim(c,target)
 return c
def node(tree,t,x,y):
 n=tree.nodes.new('ShaderNode'+t)
 n.location=x,y
 return n
def sky():
 w=bpy.data.worlds.new('Twilight  /  after rain')
 scene.world=w
 w.use_nodes=True
 t=w.node_tree
 coord=node(t,'TexCoord',-950,0)
 sep=node(t,'SeparateXYZ',-745,0)
 t.links.new(coord.outputs['Normal'],sep.inputs[0])
 mapper=node(t,'MapRange',-540,0)
 mapper.inputs[1].default_value=-.58
 mapper.inputs[2].default_value=.08
 t.links.new(sep.outputs['Z'],mapper.inputs[0])
 ramp=node(t,'ValToRGB',-300,0)
 stops=ramp.color_ramp.elements
 stops[0].color=(.105,.228,.485,1.)
 stops[1].color=(.71,.85,1.15,1.)
 stops.new(.67).color=(.22,.38,.71,1.)
 t.links.new(mapper.outputs[0],ramp.inputs[0])
 bg=t.nodes['Background']
 bg.inputs[1].default_value=1.02
 t.links.new(ramp.outputs[0],bg.inputs[0])
 light((-5,-6,12),(0,4,1),1250,10,(.66,.801,1.))
sky()

def textured(key,a,b,r,scale,ratio,depth,rough=None):
 m,bs=surface(key,a,r)
 t=m.node_tree
 tc=node(t,'TexCoord',-1230,200)
 tc.object=origin
 vec=node(t,'VectorMath',-1020,180)
 vec.operation='MULTIPLY'
 vec.inputs[1].default_value=ratio
 t.links.new(tc.outputs['Object'],vec.inputs[0])
 def noise(k,y,src,detail=5):
  n=node(t,'TexNoise',-798,y)
  n.inputs['Scale'].default_value=k
  n.inputs['Detail'].default_value=detail
  n.inputs['Roughness'].default_value=.641
  t.links.new(src,n.inputs[0])
  return n.outputs['Fac']
 n=noise(scale,406,vec.outputs[0])
 cr=node(t,'ValToRGB',-504,452)
 cr.color_ramp.elements[0].position=.278
 cr.color_ramp.elements[1].position=.712
 cr.color_ramp.elements[0].color=rgb(a)
 cr.color_ramp.elements[1].color=rgb(b)
 t.links.new(n,cr.inputs[0])
 t.links.new(cr.outputs[0],bs.inputs['Base Color'])
 grain=noise(scale*9,-35,vec.outputs[0],3.)
 bump=node(t,'Bump',-237,-240)
 t.links.new(grain,bump.inputs['Height'])
 bump.inputs['Strength'].default_value=.64
 bump.inputs['Distance'].default_value=depth
 t.links.new(bump.outputs[0],bs.inputs['Normal'])
 wet=rough is not None
 fac=noise(.45,-442,tc.outputs['Object'],6.) if wet else grain
 rm=node(t,'MapRange',-470,4)
 for i,v in enumerate([.39 if wet else .16,.57 if wet else .84,rough if wet else r-.1,r+.082],1):
  rm.inputs[i].default_value=v
 t.links.new(fac,rm.inputs[0])
 t.links.new(rm.outputs[0],bs.inputs['Roughness'])
 if wet:bs.inputs['Coat Weight'].default_value=.34
 return m,bs
textured('slate','303337','6b696a',.316,4.,(1,1.4,1),.0014,.048)
textured('stone','685f54','c4b6a1',.63,4.,(1,1,8),.0032)
textured('wood','39211a','c58254',.42,7.,(8,8,.395),.0016)
textured('walnut','2a1812','975f38',.42,6.,(.28,9,9),.0009)
textured('oak','633924','d19968',.43,6.,(7,.22,6),.001)
textured('concrete','68645e','b9b7af',.67,5.,(1,1,1.3),.003)
textured('plaster','c4c0b7','faf7f1',.62,8.,(1,1,1),.0012)
textured('marble','343434','a19e90',.23,1.5,(1,1,5),.0006)
textured('bark','281b13','796552',.7,7.,(3.,3.,.4),.006)
textured('soil','161711','52412d',.9,4.,(1,1,1),.03)
textured('water','12464f','195560',.078,.72,(1,2.5,1),.029)
water=M['water'].node_tree.nodes.get('Principled BSDF')
water.inputs['IOR'].default_value=1.333
water.inputs['Transmission Weight'].default_value=.72
water.inputs['Coat Weight'].default_value=.28
for n,c,r in [('metal','282a2a',.31),('brass','bf8d56',.325),('linen','e9d7bb',.95),('sofa','b3a491',.87),('dark','15181a',.41),('book','6b4838',.75),('pool','4d9497',.3),('cushion','686c60',.7),('clay','b56746',.75)]:
 surface(n,c,r,.74 if n in ('metal','brass') else 0)
surface('glow','ffbb75',.28,em=7.)
surface('aqua','93ecff',.26,em=6.)
g,b=surface('glass','d5ecf2',.035,tr=1)
# Thin panes keep the rooms lit, with grazing Fresnel reflections.
t=g.node_tree
tr=node(t,'BsdfTransparent',-265,276)
mx=node(t,'MixShader',356,262)
# Sheets have two interfaces. Give both the same incidence curve, even
# at oblique angles where the exit interface would otherwise turn black.
angle=node(t,'LayerWeight',-460,472)
angle.inputs['Blend'].default_value=.5
fr=node(t,'ValToRGB',-239,474)
stops=fr.color_ramp.elements
stops[0].color=(.049,.049,.049,1)
stops[1].color=(.83,.83,.83,1)
stops.new(.48).color=(.113,.113,.113,1)
stops.new(.75).color=(.348,.348,.348,1)
t.links.new(angle.outputs['Facing'],fr.inputs[0])
t.links.new(fr.outputs[0],mx.inputs[0])
t.links.new(tr.outputs[0],mx.inputs[1])
b.inputs['Transmission Weight'].default_value=0
b.inputs['Metallic'].default_value=1
t.links.new(b.outputs[0],mx.inputs[2])
t.links.new(mx.outputs[0],t.nodes.get('Material Output').inputs['Surface'])

rng=random.Random(27)
def sphere(n,center,d,m):
 a,b,c=d
 v=[];f=[]
 for j in range(13):
  u=j*pi/12
  for i in range(24):
   h=i*pi/12
   v.append((a*sin(u)*cos(h),b*sin(u)*sin(h),c*cos(u)))
   k=j*24+i;l=k+1 if i<23 else j*24
   if j:f.append((k-24,k,l,l-24))
 o=shell(n,center,v,f,m)
 for poly in o.data.polygons:poly.use_smooth=True
 return o

def glazing(x,y,z,length,n,side=False):
 h=3.15
 def panel(title,u,v,d,mat,bev=.002):
  p=(x+v,y+u,z+h*.5) if side else (x+u,y+v,z+h*.5)
  return box(title,p,(d[1],d[0],d[2]) if side else d,mat,bev)
 panel('Low-iron glazing',0,0,(length,.012,h-.09),'glass',0)
 for j in range(n+1):
  u=(j/n-.5)*length
  panel('Thermal mullion',u,0,(.052,.13,h-.003),'metal')
  panel('Pressure plate',u,.071 if side else -.071,(.039,.018,h-.003),'dark')
 for k in [.041,h-.041,h-.46]:
  p=panel('Track',0,0,(length,.105,.056 if k!=h-.46 else .029),'metal')
  p.location.z=z+k
def cladding(x,y,z,l,height,rows,cols):
 box('Stone backing',(x,y+.228,z+height*.5),(l,.4,height),'dark')
 for i in range(rows):
  for j in range(cols):
   s=height/rows
   box('Honed limestone',(x+((j+.5)/cols-.5)*l,y,z+s*(i+.5)),(l/cols-.008,.09+rng.uniform(0,.011),s-.008),'stone',.003)
def curtain(x,y,z,w):
 v=[];f=[]
 for j in range(16):
  for i in range(101):
   u=i/100.;h=j/15.;phi=(w*6.5*u+.037*sin(4*h+u*3))*2*pi
   v.append((w*(u-.5)*(1.08-.12*h),(.065*cos(phi)+.019*sin(2*phi))*(1.-.38*h),h*3.03+.017*cos(phi)*((1.-h)**9)))
   k=j*101+i
   if i*j:f.append((k-102,k-101,k,k-1))
 obj=shell('Folded linen',(x,y,z+.045),v,f,'linen')
 for p in obj.data.polygons:p.use_smooth=True
def fixture(x,y,z,watts=47):
 box('Recess',(x,y,z-.01),(.142,.142,.022),'dark')
 box('Lamp',(x,y,z-.023),(.099,.099,.007),'glow')
 light((x,y,z-.06),(x,y,z-3),watts,.22)
def architecture():
 layer('02    /    House · stone spine')
 box('Foundation',(0,4,.12),(18,8,.36),'concrete')
 # Hand-set double-height pier and narrow reveal to a recessed entry.
 cladding(-2.91,-1.84,.0,2.52,7.91,15,2)
 for s in [-1,1]:box('Pier return',(-2.91+s*1.22,-.39,3.955),(.09,2.86,7.91),'stone')
 box('Pier cap',(-2.91,-.434,7.932),(2.58,2.94,.044),'metal')
 for x in [-3.8,-2.02]:
  light((x,-2.07,.42),(x,-1.72,2.72),58,.27)
 text=bpy.data.curves.new('House number','FONT')
 text.body='17';text.extrude=.024;text.bevel_depth=.003;text.size=.6;text.materials.append(M['brass'])
 put('Address',text,(-3.24,-1.904,1.72)).rotation_euler.x=pi/2
 box('Door',(-.72,.14,1.875),(1.86,.18,3.15),'wood')
 for i in range(14):box('Fluting',(-1.56+i*.123,.04,1.875),(.011,.017,3.14),'dark')
 box('Pull',(-.107,-.018,1.55),(.033,.067,1.57),'brass')
 for i in range(2):
  z=.3+i*3.5
  edge=-1.42 if i==0 else -1.96
  left=-9.46 if i==0 else -1.59
  right=9.67 if i==0 else 10.47
  center=(left+right)*.5;w=right-left
  y=(8.45+edge)*.5;depth=8.45-edge
  box('Cantilever',(center,y,z+3.325),(w,depth,.35),'plaster')
  box('Drip reveal',(center,y,z+3.503),(w+.04,depth+.04,.064),'metal')
  box('Timber soffit',(center,y,z+3.118),(w-.23,depth-.23,.064),'walnut')
  for j in range(12):
   box('Soffit slat',(center,edge+.15+.117*j,z+3.081),(w-.285,.018,.016),'dark',.002)
  box('Recessed line',(center,edge+.36,z+3.067),(w-.31,.021,.018),'glow',.002)
  box('Side reveal',(right-.19,y,z+3.076),(.019,depth-.3,.024),'glow')
  box('Rear',(0,8,z+1.575),(18,.18,3.15),'plaster')
  box('Linen wall',(-8.93,4,z+1.575),(.15,8,3.15),'concrete')
  box('Gallery',(0,5.5,z+1.575),(.16,5,3.15),'stone')
  box('Floor finish',(0,4,z+.026),(18,7.96,.05),'oak')
  glazing(4.55,.02 if i==0 else .47,z,8.8,6)
  glazing(8.94,4.16,z,7.5,5,True)
  for x in [.75,4.15,7.82]:
   curtain(x,.59+i*.32,z,1.2 if x<7 else 1.83)
   fixture(x,2.3,z+3.082,56)
   light((x,5.65,z+2.89),(x,7.81,z+1.25),79,2.)
  for x in [1.05,4.32,7.45]:fixture(x,edge+.72,z+3.078,43)
  light((3.7,3.1,z+2.92),(3.7,2.62,z),165,2.8)
 glazing(-6.54,.03,.3,4.72,3)
 curtain(-8.1,.44,.3,1.48)
 box('Wing soffit',(-6.82,3.1,6.864),(5.56,9.01,.27),'concrete')
 box('Left wing',(-6.5,.05,5.32),(4.8,.16,3.122),'wood')
 glazing(-.72,.51,3.8,1.7,1)
 for x in [-8.21,-6.,-4.78]:
  fixture(x,-.86,3.37)
  light((x,.9,3.2),(x,3,.8),119,1.1)
 for k in range(36):
  x=-9.15+.14*k
  box('Brise soleil',(x,-.91,5.315),(.054,.29,3.035),'wood',.004).rotation_euler.z=-.392
 for k in range(19):
  box('Solar fin',(6.96+.171*k,-1.28,5.34),(.056,.356,3.03),'wood',.006).rotation_euler.z=-.58
 for k in range(15):
  box('Return fin',(9.91,-1.24+.204*k,5.34),(.26,.062,3.04),'wood').rotation_euler.z=-.32
 for x in [-8.43,9.]:box('Box column',(x,-.62,1.87),(.148,.148,3.14),'metal')
 for x in [-7.46,-5.43]: light((x,-1.18,3.91),(x,-.88,5.52),38,.28)
 # Frameless glass balcony.
 for j in range(7):box('Balustrade',(-.91+1.18*j,-1.273,4.36),(1.169,.017,1.07),'glass',.001)
 for z in [3.859,4.901]:box('Bronze edge',(2.629,-1.273,z),(8.27,.046,.035),'metal',.003)
 box('End wall',(10.22,3.424,5.354),(.45,10.742,3.122),'plaster')
 box('Side fascia',(9.85,3.81,3.633),(1.25,9.9,.366),'plaster')
 layer('03    /    Interior')
 for x in [1.34,2.44,3.54,4.64]:
  box('Low sectional',(x,1.975,.615),(1.087,1.16,.459),'sofa',.109)
  box('Loose back',(x,2.434,1.027),(1.08,.307,.64),'linen',.137).rotation_euler.x=-.13
  if x!=2.44:box('Linen cushion',(x+.14,2.113,1.07),(.53,.24,.554),'cushion',.125).rotation_euler.y=x*.54
 box('Coffee table',(3.14,.759,.666),(2.056,.588,.108),'marble')
 for x in [2.49,3.78]:box('Plinth',(x,.76,.49),(.16,.42,.33),'metal')
 for x in [5.76,6.32,6.88]:
  box('Cord',(x,1.39,2.93),(.012,.012,.961),'dark')
  sphere('Opal',(x,1.39,2.31),(.137,.137,.141),'glow')
 box('Marble island',(6.465,1.571,.842),(2.639,1.11,.992),'marble')
 box('Counter',(6.465,1.571,1.37),(2.774,1.241,.067),'stone')
 for x in [-6.68,3.23]:
  z=.31 if x<0 else 3.86
  box('Timber wall',(x,3.78,z+1.5),(4.45,.139,3.039),'walnut')
  for i in range(5):
   h=z+.373+i*.53
   box('Book shelf',(x,3.528,h),(4.45,.42,.035),'oak')
   box('Shelf light',(x,3.68,h+.03),(4.28,.021,.015),'glow')
   for j in range(12):
    height=rng.uniform(.205,.411)
    box('Book',(x-1.93+j*.109+i*.314,3.51,h+.02+height*.5),(.088,.19,height),rng.choice(['book','linen','cushion','clay']))
  light((x,2.87,z+2.87),(x,3.72,z+1.2),41,1.2)
architecture()

layer('04    /    Pool terrace')
box('Earth',(0,0,-1.37),(239,269,1.64),'soil')
box('Pool basin',(-.22,-6.461,-.517),(10.733,5.318,.127),'pool')
box('Infinity water',(-.22,-6.46,-.173),(10.71,5.298,.527),'water',.003)
for x in (-5.61,5.17):box('Pool wall',(x,-6.46,-.236),(.1,5.33,.687),'pool')
for y in (-9.15,-3.77):box('Pool wall',(-.22,y,-.236),(10.92,.1,.687),'pool')
for x in (-4.28,-.22,3.83):
 box('Underwater LED',(x,-3.843,-.064),(.33,.05,.05),'aqua')
 light((x,-3.926,-.091),(x,-5.94,-.33),125,.38,(.19,.741,1.))
for i in range(2):
 x=[-5.781,5.345][i]
 box('Limestone coping',(x,-6.465,.088),(.43,5.352,.083),'stone')
 y=[-9.337,-3.599][i]
 box('Limestone coping',(-.218,y,.088),(11.57,.426,.083),'stone')
def paving(x1,x2,y1,y2,z,n,m,material='slate'):
 a=(x2-x1)/n;b=(y2-y1)/m
 box('Grout',((x1+x2)*.5,(y1+y2)*.5,z-.25),(x2-x1,y2-y1,.402),'dark')
 for i in range(n):
  for j in range(m):
   box('Paving',(x1+(i+.5)*a,y1+(j+.5)*b,z-.029+rng.uniform(-.001,.001)),(a-.008,b-.008,.058),material,.004)
paving(-10,10,-2.081,.0,.304,16,3)
paving(-10,10,-3.389,-2.09,.126,16,2)
paving(-10,-6.,-9.55,-3.393,.126,4,7)
paving(5.565,10,-9.55,-3.393,.126,4,7)
paving(-13,13,-21,-9.55,.124,23,14)
box('Step',(.0,-2.144,.266),(20,.26,.082),'stone')
box('Floating step LED',(.0,-2.113,.223),(19.93,.024,.012),'glow')
for x in [-7.17,-8.78]:
 box('Chaise',(x,-5.2,.317),(.874,2.34,.132),'walnut')
 box('Canvas',(x,-5.562,.451),(.873,1.582,.173),'linen',.059)
 box('Upright',(x,-4.396,.638),(.874,.858,.177),'linen',.061).rotation_euler.x=.496
 for y in [-4.47,-6.1]:box('Leg',(x,y,.212),(.778,.083,.169),'dark')
for x in [-10.64,10.74]:
 box('Garden wall',(x,-4.,.316),(1.4,17,1.113),'concrete')
 box('Planter',(x,-4.,.891),(1.24,16.874,.071),'soil')
 for y in [-2.,-5.4,-8.62]:
  s=1. if x>0 else -1.
  box('Garden light',(x-.712*s,y,.53),(.04,.42,.133),'metal')
  box('Louver',(x-.741*s,y,.498),(.024,.368,.043),'glow')
  light((x-.84*s,y,.473),(x-1.37*s,y,.104),13,.243)
layer('05    /    Garden')
for i,c in enumerate(['293323','4f6338','657843','73854f','334126']):surface('leaf'+str(i),c,.446)
def branch(v,f,p,q,a,b,sides=7):
 p=Vector(p);q=Vector(q)
 d=(q-p).normalized()
 u=d.orthogonal().normalized();w=d.cross(u)
 j=len(v)
 for h in range(sides):
  t=h*2*pi/sides
  r=u*cos(t)+w*sin(t)
  v.extend([p+r*a,q+r*b])
  k=j+h*2;l=j+(h+1)%sides*2
  f.append((k,l,l+1,k+1))
def leaves(parts,p,yaw,length,w,sag,rise):
 v,f=rng.choice(parts)
 d=Vector((cos(yaw),sin(yaw),0));u=Vector((-d.y,d.x,0))
 h=Vector((0,0,1))
 p=Vector(p)
 idx=len(v)
 for j in range(5):
  t=j*.25
  q=p+d*(length*t)+h*length*(rise*t-sag*t*t)
  width=w*(.006+sin(t*pi)**.67)
  v.extend([q-u*width,q+h*(width*.351),q+u*width])
  k=idx+j*3
  if j:f.extend([(k-3,k,k+1,k-2),(k-2,k+1,k+2,k-1)])
def foliage(parts):
 for i,(v,f) in enumerate(parts):
  if v:shell('Foliage',(0,0,0),v,f,'leaf'+str(i))
def tree(x,y,z,H,density=1):
 v=[];f=[];parts=[([],[]) for i in range(5)]
 def limb(p,d,r,j):
  q=p+d
  mid=(p+q)*.5+Vector((sin(q.x*13.),cos(q.y*11.),sin(q.z*5.)))*d.length*.095
  branch(v,f,p,mid,r,r*.843)
  branch(v,f,mid,q,r*.843,r*.635)
  if j>0:
   for i in range(3):
    a=(i+rng.uniform(-.379,.379))*2.094+j
    b=Vector((cos(a),sin(a),rng.uniform(.09,.91)))
    limb(q,(d.normalized()*.68+b).normalized()*d.length*rng.uniform(.59,.795),r*.604,j-1)
  else:
   for k in range(density):
    a=rng.uniform(0,2*pi);l=.069*H*rng.random()**.67
    p=q+Vector((cos(a)*l,sin(a)*l,rng.uniform(-.027,.039)*H))
    branch(v,f,q,p,.0007*H,.00023*H,3)
    leaves(parts,p,a,.032*H,.008*H,rng.uniform(.07,.48),rng.uniform(-.11,.89))
 for j in range(3):
  a=2.094*j+.61
  limb(Vector((x,y,z)),Vector((.055*cos(a),.055*sin(a),.35))*H,.021*H,4)
 shell('Forked trunk',(0,0,0),v,f,'bark')
 foliage(parts)
for x,y,h in [(-10.6,-2.37,7.6),(10.91,-2.55,5.63),(-10.5,-9.461,6.3),(11.1,-8.7,7.71)]:
 tree(x,y,.891,h,24)
 light((x-.42,y-.3,1.14),(x,y,4.),109,.49)
for i in range(15):
 tree(-24+3.5*i,rng.uniform(9,16),-.54,rng.uniform(9,14),13)
for x in [-10.58,10.71]:
 parts=[([],[]) for i in range(5)]
 for j in range(212):
  p=(x+rng.uniform(-.6,.6),rng.uniform(-12,3),.93)
  for k in range(20):
   a=k*2.399
   leaves(parts,p,a,rng.uniform(.221,.564),rng.uniform(.022,.057),.921,rng.uniform(.88,2.197))
 foliage(parts)
# A lower, human-scale foreground, without composited cards.
for x,y in [(7.58,-8.62),(-5.02,-1.46),(8.38,-.68),(-8.91,-2.59)]:
 parts=[([],[]) for i in range(5)]
 z=.306 if y>-2.1 else .13
 sphere('Planter',(x,y,z+.349),(.48,.48,.413),'concrete')
 for i in range(73):
  leaves(parts,(x,y,z+.61),i*2.399,rng.uniform(.301,.766),.065,.74,rng.uniform(.824,1.92))
 foliage(parts)

# Sloping wooded ridges close the horizon at different atmospheric depths.
for i,(R,H,c) in enumerate([(94,17,'6b7d98'),(69,8,'445978'),(42,5,'23384c')]):
 m,b=surface('Ridge'+str(i),c,.96,em=.23 if i<2 else .04)
 v=[];f=[]
 for j in range(4097):
  a=j*2*pi/4096
  z=H*(1.+.29*sin(a*4.1+i*23)+.18*cos(a*7.82+i)+.113*cos(a*17+i*3)+.038*sin(a*52+i*6))+rng.uniform(-.12,.12)
  v.extend([(R*cos(a),R*sin(a),-2.),(R*cos(a),R*sin(a),z)])
  if j:f.append((2*j-2,2*j-1,2*j+1,2*j))
 shell('Ridge',(0,0,0),v,f,'Ridge'+str(i))
for i in range(5):
 tree(-15+i*.4,1.8+i*2.81,-.51,rng.uniform(4,9),18)
 tree(13+i*.78,1.8+i*2.81,-.51,rng.uniform(4,8),16)
for i in range(128):
 x=rng.choice([rng.uniform(5.6,9.8),rng.uniform(-9.8,-6.01)])
 y=rng.uniform(-11,-2.31)
 o=sphere('Fallen leaf',(x,y,.134),(.063,.023,.004),rng.choice(['wood','leaf2','leaf4']))
 o.rotation_euler.z=rng.uniform(-pi,pi)
# Upper garden strip with individual arching leaves.
box('Trough',(1.09,-.83,4.101),(4.68,.467,.495),'concrete')
parts=[([],[]) for i in range(5)]
for i in range(55):
 x=rng.uniform(-1.19,3.37)
 for j in range(13):leaves(parts,(x,-.836,4.34),j*2.399,rng.uniform(.15,.49),.028,1.34,rng.uniform(.6,1.9))
foliage(parts)
for x in (-8.7,8.77):
 parts=[([],[]) for i in range(5)]
 for k in range(34):
  for j in range(12):
   leaves(parts,(x+rng.uniform(-.6,.6),rng.uniform(-7.9,-7.14),.156),j*2.399,rng.uniform(.17,.53),.021,1.269,rng.uniform(1.1,2.33))
 foliage(parts)
 box('Garden bed',(x,-7.54,.19),(1.636,.878,.17),'concrete')
layer('07    /    Details')
box('Gallery partition',(4.456,4.745,1.876),(5.638,.152,3.14),'stone')
box('Frame',(4.316,4.639,2.06),(2.426,.056,1.562),'metal')
box('Canvas',(4.316,4.602,2.065),(2.35,.027,1.48),'linen')
for i,(x,w,h,c) in enumerate([(3.58,.66,1.28,'clay'),(4.18,.39,.786,'wood'),(4.88,.933,.956,'cushion')]):
 box('Block print',(x,4.579,1.415+h/2),(w,.006,h),c)
light((4.39,3.74,3.13),(4.3,4.6,2.13),38,.57)
for i in range(3):
 sphere('Vessel',(6.837+i*.281,1.589,1.552-i*.039),(.099,.099,.15-i*.039),['clay','linen','marble'][i])
box('Balcony ceiling',(-6.8,-1.325,6.883),(5.47,.063,.058),'metal')
for i in range(4):
 box('Limestone joint',(-2.91,-1.902,.955+1.578*i),(2.505,.006,.005),'dark',0)

layer('06    /    Lenses')
scene.camera=camera('Courtyard',(10.34,-25.34,2.39),(0,1.71,3.53),41)
camera('Threshold',(-5.3,-10.2,1.81),(-1.2,0,1.89),45)
camera('Poolside',(-6.64,-10.1,1.47),(4.93,1.44,2.12),38)
def render(name,width,samples,path):
 scene.render.resolution_x=width
 scene.render.resolution_y=width*9//16
 scene.cycles.samples=samples
 scene.render.filepath=str(path/(name+'.png'))
 bpy.ops.render.render(write_still=True)
if '--' in sys.argv:
 args=sys.argv[sys.argv.index('--')+1:]
 scene.camera=bpy.data.objects['Poolside']
 render('Study',800,5,Path(args[0]))
else:
 scene.render.resolution_x=2560
 scene.render.resolution_y=1440
 scene.cycles.samples=28
 scene.render.filepath='//Courtyard-17.png'
 bpy.ops.wm.save_as_mainfile(filepath=str(dst/'Courtyard-17.blend'),compress=True)
 render('Courtyard-17',2560,28,dst)
 scene.camera=bpy.data.objects['Poolside']
 render('Poolside',1920,24,dst)
