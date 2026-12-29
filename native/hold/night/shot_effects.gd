extends Node3D
## The building owns spent brass and contact marks. All clocks are fixed-step.
const Ground=preload("res://hold/night/ground.gd")
const Rain=preload("res://hold/night/window_rain.gd")
const Pane=preload("res://hold/night/pane.gd")
const LIMIT=168
var house
var sim
var mode=2
var last=-1
var fired=0
var settled=0
var bursts=0
var pieces=[]
var batches={}
var walls=[]
var dirty=true
var cut=false

func setup(building,world,level):
	house=building
	sim=world
	mode=level
	for barrier in house.barriers:
		walls.append(barrier[0].global_transform*barrier[1])
	for j in sim.STEPS:
		walls.append(AABB(Vector3(-.099,j*Ground.RISE,sim.LOWER-(j+1)*Ground.RUN),Vector3(1.718,Ground.RISE,Ground.RUN)))
	for kind in ["mist","brass","spot"]:
		var node=MultiMeshInstance3D.new()
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		if kind=="mist":
			var quad=QuadMesh.new()
			quad.size=Vector2.ONE
			batch.mesh=quad
			var soft=ShaderMaterial.new()
			soft.shader=preload("res://hold/night/shot_mist.gdshader")
			node.material_override=soft
		elif kind=="brass":
			var shell=CylinderMesh.new()
			shell.top_radius=.0048
			shell.bottom_radius=.0056
			shell.height=.039
			shell.radial_segments=9
			batch.mesh=shell
			mat.metallic=.79
			mat.roughness=.29
			node.material_override=mat
		else:
			var dot=SphereMesh.new()
			dot.radial_segments=9
			dot.rings=4
			batch.mesh=dot
			mat.roughness=.52
			node.material_override=mat
		batch.instance_count=LIMIT
		batch.visible_instance_count=0
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.multimesh=batch
		add_child(node)
		batches[kind]=batch

func append(bit):
	if pieces.size()>=LIMIT:
		var removable=pieces.find_custom(func(old):return old.kind=="spot" or (old.kind=="brass" and old.rest))
		pieces.remove_at(maxi(0,removable))
	bit.age=0.
	pieces.append(bit)
	dirty=true

func puff(p,v,color,life,size,red):
	append({"kind":"mist","p":p,"v":v,"color":color,"life":life,"size":size,"red":red})

func fire(shot,basis):
	if shot.serial<=last:return
	last=shot.serial
	fired+=1
	var v=basis*Vector3(-1.05-(last%4)*.11,1.36,-.21)
	append({"kind":"brass","p":shot.port,"v":v,"life":13.,"bounces":0,"rest":false,"spin":float(last%13),"red":false})
	var wind=Vector3(sim.rain.wind.x,0.,sim.rain.wind.y) if sim.pane.phase>=2 and absf(shot.muzzle.z-Pane.Z)<.85 else Vector3.ZERO
	puff(shot.muzzle,shot.direction*.47+Vector3.UP*.26+wind*.09,Color(.39,.4,.41,.22),.268,.145,false)

func impact(shot):
	bursts+=1
	var rng=RandomNumberGenerator.new()
	rng.seed=shot.serial*307+shot.target_id
	var count=[2,3,7][mode]
	var n=shot.get("normal",-shot.direction)
	for j in count:
		var spray=n*.29+shot.direction*.136+Vector3(rng.randf_range(-.45,.45),rng.randf_range(-.15,.48),rng.randf_range(-.39,.39))
		var red=mode!=0 and j>0
		var tint=Color(.129,.009,.008,.34 if shot.part=="torso" else .45) if red else Color(.21,.19,.155,.44)
		puff(shot.to+n*.009,spray,tint,rng.randf_range(.092,.211),rng.randf_range(.081,.161),red)

# Find the earliest hit on this step, independent of camera cutaways.
func trace(a:Vector3,b:Vector3):
	var delta=b-a
	var best=1.001
	var hit={}
	var solid=Rain.Dining.trace(a,b)
	if not solid.is_empty():
		best=a.distance_to(solid.p)/maxf(.000001,delta.length())
		hit=solid
		hit.surface="cloth" if hit.part=="linen" else hit.part
	if delta.y<0.:
		for receiver in [[Rain.SILL_TOP,Pane.SILL,"sill"],[Ground.WOOD_TOP,Rect2(-6,-6,12,12),"wood"],[.006,Rect2(-32,-32,64,64),"street"]]:
			var t=(receiver[0]-a.y)/delta.y
			if t<0. or t>1. or t>=best:continue
			var p=a+delta*t
			if not receiver[1].has_point(Vector2(p.x,p.z)):continue
			if receiver[2]=="wood" and Ground.on_flight(p):continue
			best=t
			var surface="tile" if receiver[2]=="street" and absf(p.x)<6. and p.z<sim.GATE and p.z>-6. else receiver[2]
			hit={"p":p,"normal":Vector3.UP,"surface":surface}
	if (a.z-Pane.Z)*(b.z-Pane.Z)<=0. and absf(delta.z)>.000001:
		var t=(Pane.Z-a.z)/delta.z
		var p=a+delta*t
		var material=sim.pane.material_at(Vector2(p.x,p.y-Pane.H))
		if t<best and material!="open":
			best=t
			hit={"p":p,"normal":Vector3.FORWARD*signf(delta.z),"surface":material}
	for box in walls:
		if box.has_point(a):continue
		var p=box.intersects_segment(a,b)
		if p==null:continue
		var t=a.distance_to(p)/maxf(.000001,delta.length())
		if t>=best:continue
		best=t
		var unit=(p-box.get_center())/box.size
		var axis=unit.abs().max_axis_index()
		var n=Vector3.ZERO
		n[axis]=signf(unit[axis])
		hit={"p":p,"normal":n,"surface":"step" if Ground.on_flight(p) else "wall"}
	return hit

func stain(hit):
	if mode==0:return
	settled+=1
	var glass=hit.surface=="glass"
	append({"kind":"spot","life":5.2 if hit.surface=="street" else 18.,"surface":hit.surface,
		"p":hit.p+hit.normal*.002,"normal":hit.normal,"spin":settled*2.39,"red":true,
		"v":Vector3.DOWN*.042 if glass else Vector3.ZERO})

func tick(dt):
	if pieces.is_empty():return
	dirty=true
	for j in range(pieces.size()-1,-1,-1):
		var item=pieces[j]
		item.age+=dt
		if item.age>=item.life or (mode==0 and item.red):
			pieces.remove_at(j)
			continue
		if item.kind=="brass":
			if item.rest:continue
			item.v.y-=9.81*dt
			var p=item.p+item.v*dt
			var hit=trace(item.p,p)
			item.spin+=23.*dt
			if hit.is_empty():item.p=p
			else:
				item.p=hit.p+hit.normal*.006
				item.v=item.v.bounce(hit.normal)*.23
				if hit.normal.y>.9:
					item.rest=item.bounces>0 or hit.surface=="cloth"
					item.bounces+=1
		else:
			item.p+=item.v*dt
			if item.kind=="spot" and item.surface=="glass":
				var q=Vector2(item.p.x,item.p.y-Pane.H)
				if sim.pane.material_at(q,false)!="glass":pieces.remove_at(j)

func sync(lower):
	if not dirty and cut==lower:return
	dirty=false
	cut=lower
	var counts={"mist":0,"brass":0,"spot":0}
	for item in pieces:
		if lower and item.p.y>Pane.H:continue
		var t=item.age/item.life
		var color=Color.WHITE
		var basis=Basis.IDENTITY
		if item.kind=="mist":
			color=item.color
			color.a*=1.-smoothstep(.09,1.,t)
			basis=Basis.from_scale(Vector3.ONE*item.size*(.32+.77*sqrt(t)))
		elif item.kind=="brass":
			color=Color(.47,.296,.094)
			basis=Basis(Vector3.UP,item.spin)*Basis(Vector3.RIGHT,PI*.5 if item.rest else item.spin*.72)
		else:
			var wet=item.surface=="street"
			var scale=(.028+.015*sin(item.spin))*(1.+(.7 if wet else .29)*smoothstep(0.,1.2,item.age))
			scale*=1.-smoothstep(.77,1.,t)
			color=Color(.108,.014,.011).lerp(Color(.039,.018,.012),minf(1.,item.age*.35))
			basis=Basis(Quaternion(Vector3.UP,item.normal))*Basis(Vector3.UP,item.spin)*Basis.from_scale(Vector3(scale,.002,scale*.72))
		var batch=batches[item.kind]
		var index=counts[item.kind]
		batch.set_instance_transform(index,Transform3D(basis,item.p))
		batch.set_instance_color(index,color)
		counts[item.kind]+=1
	for k in counts:batches[k].visible_instance_count=counts[k]
