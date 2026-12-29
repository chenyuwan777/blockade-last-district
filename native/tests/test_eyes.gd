extends SceneTree
## Same soldier, live simulation and geometry. No framebuffer or player archive.
const Night=preload("res://hold/night/watch.gd")
const STEP=1./60.
var app
var hero
var man
var reference
var failures=0
var checks=0

func _initialize():call_deferred("run")

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		printerr("EYES FAIL ",msg)

func key(code):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.pressed=true
	app._unhandled_input(ev)

func combat(sim):
	var m=sim.team[0]
	return [m.point,m.ammo,m.shots,m.cooldown,m.reload,m.target,m.attack_flash,sim.hostiles[0].hp]

func face():
	var o=hero.outfit
	return [o,o.seconds,o.blink,o.pupil,o.irises.get_shader_parameter("pupil"),o.eyes[0].rotation,
		o.eyes[1].rotation,o.take.pose[6],hero.magazine.global_transform,hero.look,
		o.face.get_blend_shape_value(1),o.face.get_blend_shape_value(2),o.skin.get_shader_parameter("heat")]

func step():
	reference.tick(STEP)
	app.sim.tick(STEP)
	app._sync(STEP)

func prepare(sim):
	var m=sim.spawn(1,112)
	Night.place(m,Vector3(2.93,0.,11.8))
	m.speed=0.
	m.hp=10000.
	m.thrown=true
	sim.team[0].ammo=1
	sim.team[0].cooldown=.5

func setup():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	hero=app.guards[0]
	man=app.sim.team[0]
	app.sim.schedule.clear()
	app.select(0)
	app.order(1)
	app.toggle()
	reference=Night.new()
	reference.schedule.clear()
	reference.assign(0,1)
	reference.toggle()
	for i in 270:
		reference.tick(STEP)
		app.sim.tick(STEP)
		if i%4==0:app._sync(STEP*4.)
	check(man.station==1 and man.slot==1 and man.point==Night.DEST[1][1],"陆骁 at open south window")
	prepare(app.sim)
	prepare(reference)
	check(app.sim.can_hit(man,app.sim.hostiles[0]),"clear line of sight")

func cut_and_pause():
	var before=face()
	var state=combat(app.sim)
	var time=app.sim.time
	check(not app.closeup,"start from wide shot")
	key(KEY_V)
	check(app.portrait and face()==before and app.guards[0]==hero,"wide to V preserves live head")
	check(app.camera.is_position_in_frustum(hero.eye_position()),"eyes inside V frame")
	app.toggle()
	var shot=app.camera.global_transform
	key(KEY_L)
	for j in 6:
		app._process(.2)
		app._sync(STEP)
	check(not app.weather.power and face()==before and app.camera.global_transform.is_equal_approx(shot),"no advance while unpowered and paused")
	for j in 3:
		key(KEY_V)
		check(not app.portrait and face()==before,"back to deployment without resetting")
		key(KEY_V)
		app.cycle_clarity()
		check(app.portrait and face()==before,"repeat portrait and quality changes")
	check(app.sim.time==time and combat(app.sim)==state,"paused combat frozen")
	app.toggle()

func lighting():
	var weather=app.weather
	var p=hero.eye_position()
	var lit=weather.illumination_at(p)
	var closest=null
	for lamp in weather.practicals:
		if lamp.global_position.y<Night.H:continue
		if closest==null or p.distance_to(lamp.global_position)<p.distance_to(closest.global_position):closest=lamp
	var power=closest.light_energy
	closest.light_energy=power*.2
	var dim=weather.illumination_at(p)
	closest.light_energy=power
	check(lit>dim and dim>0.,"dimming a single fixture with power on")
	var near=weather.illumination_at(closest.global_position+Vector3.DOWN*.85)
	check(near>lit,"near a bulb vs south sill")
	key(KEY_L)
	var escape=weather.permanent[0].find_children("*","OmniLight3D",true,false)[0]
	var landing=escape.global_position+Vector3.RIGHT*.7
	var emergency=weather.illumination_at(landing)
	escape.visible=false
	check(weather.illumination_at(landing)<emergency and weather.illumination_at(p)<dim,"emergency circuit stays local")
	escape.visible=true
	key(KEY_L)
	check(is_equal_approx(lit,weather.illumination_at(p)),"restored light sample")
	print("LIGHT field levels south / dim / near / emergency ",[lit,dim,near,emergency])

# Cast through the deformed scan itself. An eye being in the frustum
# alone cannot catch a pupil completely hidden behind the brow.
var base:PackedVector3Array
var shapes=[]
var triangles=PackedInt32Array()
var region=PackedInt32Array()
var receiver:PackedVector3Array
func load_lids(expected=4):
	receiver=hero.weapon.mesh.get_faces()
	var mesh=hero.outfit.face.mesh
	var surface=mesh.surface_get_arrays(0)
	base=surface[Mesh.ARRAY_VERTEX]
	for shape in mesh.surface_get_blend_shape_arrays(0):shapes.append(shape[Mesh.ARRAY_VERTEX])
	var ids=surface[Mesh.ARRAY_INDEX]
	for i in range(0,ids.size(),3):
		var a=base[ids[i]]
		if a.y>1.64 and a.y<1.81 and a.z>.025:
			for j in 3:triangles.append(ids[i+j])
	var used={}
	for id in triangles:used[id]=true
	region=PackedInt32Array(used.keys())
	check(shapes.size()==expected and triangles.size()>1000 and receiver.size()>0,"scan geometry available")

func deformed_mm():
	var o=hero.outfit
	var v=PackedVector3Array()
	v.resize(base.size())
	for id in region:v[id]=base[id]
	for j in shapes.size():
		var f=o.face.get_blend_shape_value(j)
		var shape:PackedVector3Array=shapes[j]
		for id in region:v[id]+=(shape[id]-base[id])*f
	# Submillimetre eyelid triangles fall below the segment test's
	# tolerance in metres. Transform both endpoints and vertices to mm.
	for id in region:v[id]*=1000.
	return v

func check_fit():
	# Same elliptical meridian and roll allowance as scripts/sentinel/helmet.py.
	var clearance=INF
	for p in base:
		var x=p.x/.104
		var z=(p.z+.022)/.133
		var a=atan2(x,z)
		var rim=1.722+.026*cos(a)+.014*pow(sin(a),2.)+.007*cos(2.*a)
		if p.y<rim-.002:continue
		var r=Vector3(x,(p.y-rim)/(1.842-rim),z).length()
		clearance=minf(clearance,104.*(1.-r))
	check(clearance>7.,"closed helmet clearance")
	print(hero.outfit.name," scalp to outer shell allowance mm ",clearance)

func closed_lids():
	# Rasterize the actual deformed skin over both entire ellipsoids at
	# half-millimetre intervals. A centre ray misses exposed outer corners.
	var v:PackedVector3Array=deformed_mm()
	for eye in hero.outfit.eyes:
		var orbit=eye.get_parent()
		var center=orbit.position*1000.
		var axis=orbit.scale*eye.mesh.radius*1000.
		var depth=PackedFloat32Array()
		depth.resize(72*64)
		for k in range(0,triangles.size(),3):
			var a=v[triangles[k]]-center
			if absf(a.x)>25. or absf(a.y)>24.:continue
			var b=v[triangles[k+1]]-center
			var c=v[triangles[k+2]]-center
			var low=a.min(b).min(c)
			var high=a.max(b).max(c)
			if high.z<=0.:continue
			for y in range(maxi(-32,ceili(low.y*2.)),mini(32,floori(high.y*2.)+1)):
				for x in range(maxi(-36,ceili(low.x*2.)),mini(36,floori(high.x*2.)+1)):
					var p=Vector3(x*.5,y*.5,0.)
					var hit=Geometry3D.segment_intersects_triangle(p+Vector3.BACK*80.,p,a,b,c)
					if hit!=null:
						var idx=(y+32)*72+x+36
						depth[idx]=maxf(depth[idx],hit.z)
		var gap=INF
		var missed=0
		for y in range(-32,32):
			for x in range(-36,36):
				var uv=Vector2(x*.5/axis.x,y*.5/axis.y)
				if uv.length_squared()>=1.:continue
				var cover=depth[(y+32)*72+x+36]-axis.z*sqrt(1.-uv.length_squared())
				gap=minf(gap,cover)
				if cover<=0.:missed+=1
		print(hero.outfit.name," eye x / closed minimum mm / exposed samples ",[center.x,gap,missed])
		check(missed==0 and gap>.25,"no exposed sclera in blink")

func pupil_rays():
	var head=hero._head_transform()
	var point=head.affine_inverse()*app.camera.global_position
	var o=hero.outfit
	var v:PackedVector3Array=deformed_mm()
	var open=0
	for eye in o.eyes:
		var center=eye.get_parent().transform*eye.transform*(Vector3.BACK*eye.mesh.radius)
		var covered=false
		for i in range(0,triangles.size(),3):
			if Geometry3D.segment_intersects_triangle(point*1000.,center*1000.,v[triangles[i]],v[triangles[i+1]],v[triangles[i+2]])!=null:
				covered=true
				break
		if not covered:
			open+=1
			var from=hero.weapon.to_local(app.camera.global_position)*1000.
			var to=hero.weapon.to_local(head*center)*1000.
			for i in range(0,receiver.size(),3):
				if Geometry3D.segment_intersects_triangle(from,to,receiver[i]*1000.,receiver[i+1]*1000.,receiver[i+2]*1000.)!=null:
					return -1
	return open

func reload_sequence():
	var o=hero.outfit
	load_lids()
	var frames=[]
	var pitch=[]
	var pupils=[]
	var matched=true
	var fitted=true
	var darkening=true
	var relighting=true
	var in_frame=true
	var anchors=[o.eyes[0].get_parent().transform,o.eyes[1].get_parent().transform]
	var natural_blink=0.
	for i in range(1,220):
		var prev=man.shots
		var barrel=hero.weapon.basis.x.normalized()
		var pupil=o.pupil
		step()
		if man.shots>prev:
			frames.append(i)
			check(barrel.angle_to(hero.weapon.basis.x)<.04,"no muzzle jump on shot "+str(i))
		matched=matched and combat(app.sim)==combat(reference)
		var left=o.eyes[0].rotation
		var right=o.eyes[1].rotation
		fitted=fitted and absf(left.x)<=.11801 and absf(left.y)<=.19001 and left.x==right.x and absf(right.y)<=.19001
		fitted=fitted and is_equal_approx(o.face.get_blend_shape_value(0),o.blink) and is_equal_approx(o.stubble.get_blend_shape_value(0),o.blink)
		fitted=fitted and is_equal_approx(o.skin.get_shader_parameter("blink"),o.blink) and is_equal_approx(o.pupil,o.irises.get_shader_parameter("pupil"))
		for j in 2:
			fitted=fitted and o.eyes[j].get_parent().transform==anchors[j] and o.eyes[j].scale.is_equal_approx(Vector3.ONE)
		if app.portrait:in_frame=in_frame and app.camera.is_position_in_frustum(hero.eye_position())
		natural_blink=maxf(natural_blink,o.blink)
		if i in [30,70,120,150]:pitch.append(left.x)
		if i==30:
			key(KEY_V)
			check(pupil_rays()==2,"both pupils clear before reload")
			key(KEY_V)
		if i in [68,86,96,104,120,140,160,212]:
			check(pupil_rays()==2,"both pupils clear of scan and weapon at step "+str(i))
		if i in [60,61,90,132,133,150,190]:pupils.append(o.pupil)
		if i in [50,70]:
			var delta=hero._head_transform().affine_inverse()*hero.magazine.to_global(Vector3(-.011,-.085,0.))-hero.eye_center
			check(delta.z>0. and delta.y<0. and delta.x*(left.y+right.y)>0.,"look tracks the moving magazine in head space")
			check(left.y-right.y>.09 and hero.look.y<-.12 and o.blink>=.14,"near focus and upper lid follow")
		if i==60:cut_and_pause()
		if i>60 and i<=132:darkening=darkening and o.pupil>pupil
		if i==92:
			var before=face()
			key(KEY_V)
			key(KEY_V)
			check(face()==before,"live camera cuts during pupil adaptation")
		if i==120:check(man.reload>0. and hero.mag_glance==0.,"eyes return before next shot")
		if i==132:
			var before=face()
			key(KEY_L)
			check(app.weather.power and face()==before,"power on does not snap pupil")
		if i>132 and i<=155:relighting=relighting and o.pupil<pupil
	check(matched and frames==[31,131,213] and man.ammo==16,"ammo, damage, reload, cooldown and shots vs simulation alone")
	check(pitch[1]-pitch[0]>.065 and absf(pitch[2]-pitch[0])<.004 and absf(pitch[3]-pitch[0])<.004,"glance and refocus")
	check(fitted and natural_blink>.99,"fixed eye seats, synchronized lids, lashes and uniforms")
	check(darkening and pupils[3]-pupils[0]>.012 and pupils[1]-pupils[0]<.002,"progressive dilation")
	check(relighting and pupils[3]-pupils[4]<.004 and absf(pupils[6]-pupils[0])<.003,"progressive constriction")
	check(in_frame,"V follows eyes while loading and firing")
	print("SOUTH shots ",frames," ammo ",man.ammo," pitch ",pitch," pupil ",pupils)

func impact():
	var o=hero.outfit
	var brow=o.face.get_blend_shape_value(1)
	app.sim.impact(Night.Pane.AIM,"near")
	for i in 4:step()
	check(pupil_rays()==0,"closed lids cover both pupils")
	check(man.flinch>0. and hero.field.flinch>.95 and o.blink>.95,"glass triggers a reflex blink")
	check(o.face.get_blend_shape_value(1)>brow+.12 and is_equal_approx(o.stubble.get_blend_shape_value(0),o.blink),"brows and lashes during flinch")
	for i in 30:step()
	check(hero.field.flinch==0. and o.blink<.15,"blink releases after fragments")
	app.sim.impact(Night.Pane.AIM,"open")
	for i in 30:step()
	app.sim.impact(Night.Pane.AIM,"miss")
	step()
	check(hero.field.flinch==0. and man.flinch==0.,"open air does not retrigger reflex")

func run():
	setup()
	await process_frame
	reload_sequence()
	lighting()
	impact()
	app.reset()
	check(app.guards[0]!=hero and app.guards[0].lighting==app.weather and app.guards[0].outfit.seconds==0.,"new round binds a fresh live rig")
	print("SOUTH EYES: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
