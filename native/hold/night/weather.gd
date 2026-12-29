extends Node3D
const Solids=preload("res://hold/solids.gd")
const House=preload("res://hold/defense.gd")
const Ground=preload("res://hold/night/ground.gd")
const MAPS={1:"wood_floor_worn",2:"floor_tiles_06",4:"asphalt_02",7:"plastered_wall_02",12:"concrete_pavement"}
var finishes={}
var joinery={}
var walls:Array[AABB]=[]
var screens={}
const WOOD={"LivingRoom":1,"Bedroom":2,"Kitchen":3,"DiningRoom":4,"StairFlight":5,"HallDetails":1,"Bathroom":3}
func furniture(batch):
	var parent=batch.get_parent()
	while parent!=scene.scenery and parent!=null:
		var finish=WOOD.get(str(parent.name),0)
		if finish:
			var profiled=batch.name in [&"bevel1",&"box1"]
			if profiled:batch.multimesh.mesh=Solids.shape("bevel")
			var key=finish*2+int(profiled)
			if not joinery.has(key):
				var m=ShaderMaterial.new()
				m.shader=preload("res://hold/night/joinery.gdshader")
				m.set_shader_parameter("coating",finish)
				m.set_shader_parameter("moulding",profiled)
				joinery[key]=m
			batch.material_override=joinery[key]
			return true
		parent=parent.get_parent()
	return false

# Broad phase computed once in building space. Never depend on which walls
# were temporarily hidden to make the commanded floor visible.
func cache_partitions():
	var inv=scene.global_transform.affine_inverse()
	for pair in scene.barriers+scene.light_headers:
		walls.append((inv*pair[0].global_transform)*pair[1])
	for bulb in eye_lights:
		var source=scene.to_local(bulb.global_position)
		var nearby:Array[AABB]=[]
		for slab in walls:
			if source.distance_squared_to(source.clamp(slab.position,slab.end))<bulb.omni_range*bulb.omni_range:
				nearby.append(slab)
		screens[bulb]=nearby
		if source.y>=House.H and nearby.size()>0 and not bulb.shadow_enabled:
			bulb.shadow_enabled=true
			bulb.shadow_bias=.014
			bulb.shadow_normal_bias=.078
			# Keep the additional shadow maps single-sample (no PCSS).
			bulb.light_size=0.

func obstructed(p,q,blocks):
	for slab in blocks:
		if slab.intersects_segment(p,q)!=null and not slab.has_point(q) and not slab.has_point(p):return true
	return false

var practicals=[]
var eye_lights:Array[OmniLight3D]=[]
var shades=[]
var permanent=[]
var shadows=[]
var power=true
var scene
var entry
var water=ShaderMaterial.new()
var water_revision=-1
var water_time=-1.
var pane
const Dining=preload("res://hold/night/dining_surface.gd")
var stair_light
var stair_battery
var work_strip
var exit_strip
var table_lamp=OmniLight3D.new()
var pulses=[]
var window_fill=OmniLight3D.new()
var pane_revision=-1
var street=preload("res://hold/night/street_rain.gd").new()
var ingress=preload("res://hold/night/rain_view.gd").new()

func setup(house):
	scene=house
	# The street-side bulb must not shine through the closed steel curtain.
	house.gate_light.shadow_enabled=true
	house.gate_light.light_size=.065
	# Thin warm reveal behind the real gaps. The shutter and boards occlude
	# the source. Power cuts extinguish it independently of the stair circuit.
	var reveal=Solids.new()
	house.gate.add_child(reveal)
	for j in range(2,21):
		reveal.box(.0,.111*j+.0005,-.054,1.812,.004,.003,"b98960",5)
	reveal.finish()
	shades.append(reveal)
	# Cutaway and physical shadow geometry have independent visibility.
	for group in [house.ceiling,house.upstairs.get_node("Slabs"),house.crosswall,house.interior,house.lintel]+house.facades:
		for piece in group.find_children("*","MultiMeshInstance3D",true,false):
			if piece.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:continue
			var proxy=MultiMeshInstance3D.new()
			proxy.multimesh=piece.multimesh
			add_child(proxy)
			proxy.global_transform=piece.global_transform
			proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shadows.append(proxy)
	for light in house.scenery.find_children("*","OmniLight3D",true,false):
		if light.global_position.length()>10.2:continue
		light.reparent(self,true)
		practicals.append(light)
		eye_lights.append(light)
	for old in house.scenery.find_children("*","MultiMeshInstance3D",true,false):
		if not old.material_override is ShaderMaterial or old.material_override.shader!=Solids.FINISH:continue
		var finish=old.material_override.get_shader_parameter("finish")
		if finish==5 and (house.upstairs.is_ancestor_of(old) or house.lintel.is_ancestor_of(old) or "GroundFloor" in str(old.get_path())):
			shades.append(old)
		if finish==1 and furniture(old):continue
		if not MAPS.has(finish):continue
		if not finishes.has(finish):
			var m=ShaderMaterial.new()
			m.shader=preload("res://hold/night/rain.gdshader")
			var prefix="res://assets/surfaces/"+MAPS[finish]
			for key in {"pigment":"Diffuse","relief":"nor_gl","wear":"Rough"}:
				var suffix={"pigment":"Diffuse","relief":"nor_gl","wear":"Rough"}[key]
				m.set_shader_parameter(key,load(prefix+"_"+suffix+".jpg"))
			m.set_shader_parameter("kind",finish)
			finishes[finish]=m
		old.material_override=finishes[finish]
	add_child(street)
	street.setup()
	add_child(ingress)
	ingress.setup(house)
	house.key_light.light_color=Color("b4d3f6")
	house.key_light.light_energy=.96
	house.light_rig.ambient_light_energy=.485
	house.light_rig.tonemap_exposure=1.13
	# Soft sky bounce just inside the right sash. This light is separate
	# from the switchable fixtures and follows the physical opening.
	add_child(table_lamp)
	table_lamp.name="TablePendant"
	table_lamp.position=Vector3(3.96,House.H+2.586,2.38)
	table_lamp.omni_range=4.52
	table_lamp.omni_attenuation=1.64
	table_lamp.light_energy=1.32
	table_lamp.light_color=Color("ffdeb0")
	table_lamp.light_size=.069
	table_lamp.shadow_enabled=true
	table_lamp.shadow_bias=.017
	table_lamp.shadow_normal_bias=.17
	practicals.append(table_lamp)
	eye_lights.append(table_lamp)
	add_child(window_fill)
	window_fill.shadow_enabled=true
	window_fill.shadow_normal_bias=.12
	window_fill.shadow_bias=.015
	window_fill.name="SouthWindowFill"
	window_fill.position=Vector3(4.345,House.H+1.596,5.849)
	window_fill.light_color=house.key_light.light_color
	window_fill.omni_range=1.43
	window_fill.omni_attenuation=.84
	window_fill.light_specular=.53
	window_fill.light_energy=0.
	eye_lights.append(window_fill)
	# A narrow practical at the landing is on the emergency circuit.
	var escape=Solids.new()
	add_child(escape)
	escape.trim(-1.51,5.27,-2.07,.147,.235,.58,"586263",3)
	escape.trim(-1.426,5.27,-2.07,.03,.149,.49,"c5e7da",5)
	escape.light(Vector3(-1.2,5.29,-2.07),"b8e0d4",.584,2.73)
	escape.cable(Vector3(-1.532,5.38,-2.19),Vector3(-1.532,5.93,-1.18),.169,.021,"817864")
	escape.finish()
	permanent.append(escape)
	for lamp in escape.find_children("*","OmniLight3D",true,false):eye_lights.append(lamp)
	_stair_fixture()
	cache_partitions()
	var ground=Solids.new()
	add_child(ground)
	entry=ground
	var mat=Ground.MAT
	ground.soft(0,.012,mat.get_center().y,mat.size.x,.024,mat.size.y,"454234")
	var pool=Ground.POOL
	var sheen=MeshInstance3D.new()
	sheen.name="WetThreshold"
	var film=PlaneMesh.new()
	film.size=pool.size
	film.subdivide_width=76
	film.subdivide_depth=42
	sheen.mesh=film
	sheen.position=Vector3(pool.get_center().x,Ground.WATER_TOP,pool.get_center().y)
	water.shader=preload("res://hold/night/threshold.gdshader")
	sheen.material_override=water
	sheen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(sheen)
	for j in 31:ground.trim(-.873+j*.058,.025,6.238,.024,.005,.739,"63584a",6)
	for sign in [-1,1]:
		ground.trim(sign*.97,1.21,7.59,.093,2.42,.141,"424c49",3)
		ground.trim(sign*.908,1.21,7.57,.024,2.42,.039,"89918b",3)
		for j in 9:ground.ball(sign*.94,.217+.242*j,7.504,.022,.022,.017,"aea897",3)
	for j in 18:
		var y=(j+1)*Ground.RISE
		for k in 2:
			ground.trim(.762,y+Ground.GRIP-.0015,House.LOWER-Ground.RUN*j-.044-k*.028,1.641,.003,.012,"827f70",3)
	ground.finish()
	var grip=Solids.new()
	house.gate.add_child(grip)
	grip.trim(0,.072,0,1.924,.118,.142,"3d4846",3)
	for s in [-1,1]:
		grip.trim(s*.13,.939,-.095,.038,.052,.116,"68675f",3)
	grip.rod(Vector3(-.136,.939,-.146),Vector3(.136,.939,-.146),.029,"a7a193",3)
	grip.finish()

func _stair_fixture():
	# Surface-mounted box and an unlatched inspection leaf, held by two
	# barrel hinges at its right edge. The exposed lens lives with Evidence.
	var f=Solids.new()
	f.name="FlightServiceBox"
	add_child(f)
	var plate=preload("res://hold/night/stair_glass.gd")
	var x=plate.FACE.end.x
	var y=plate.FACE.get_center().y
	var z=plate.Z
	var metal="445858"
	f.trim(1.574,y,z-.174,.106,.314,.428,metal,3)
	f.trim(1.515,y,z-.174,.034,.261,.377,"aca99b",3)
	f.trim(1.494,y,z-.174,.011,.211,.338,"343b37",3)
	# Two physical straps to the newel, plus a protected supply bend.
	for side in [-1,1]:
		f.trim(1.629,y+.108*side,z+.069,.068,.047,.095,"647071",3)
		f.rod(Vector3(1.63,y+.108*side,z+.069),Vector3(1.63,y+.108*side,-1.52),.034,metal,3)
		f.cyl(x,y+.088*side,z,.019,.053,"bbab71",3)
		f.trim(x+.016,y+.088*side,z,.034,.043,.012,"727c75",3)
		for offset in [-.347,.001]:
			f.rod(Vector3(1.492,y+.118*side,z+offset),Vector3(1.482,y+.118*side,z+offset),.014,"d7c59a",3)
	f.cable(Vector3(1.61,y-.14,z-.33),Vector3(1.63,y-.201,z-.203),.035,.014,"222e2c")
	f.trim(1.487,y,z-.36,.022,.046,.026,"ba9f65",3)
	for i in 6:
		f.trim(1.478,y,z-.041-.052*i,.012,.188,.004,"8e9997",3)
	work_strip=f.group("Mains")
	exit_strip=f.group("Battery")
	for i in 2:
		work_strip.trim(1.484,y+.008+.044*i,z-.19,.008,.034,.284,"ffdc94",5)
	exit_strip.trim(1.484,y-.063,z-.19,.008,.026,.284,"6ccfbd",5)
	# A stamped arrow on the lower rail is readable with either circuit.
	for side in [-1,1]:
		f.rod(Vector3(1.48,y-.12,z-.22),Vector3(1.48,y-.12+side*.012,z-.185),.006,"efedd2")
	f.finish()
	stair_light=f.light(Vector3(1.345,y,z-.18),"ffd8a6",.47,2.57,true)
	stair_battery=f.light(Vector3(1.36,y-.059,z-.18),"82cbbf",.132,1.92,true)
	stair_battery.visible=false
	exit_strip.visible=false
	practicals.append(stair_light)
	eye_lights.append_array([stair_light,stair_battery])

func sync_water(tracks):
	# Keep waves on the fixed clock. Shader TIME would continue advancing
	# while the player pauses and inspects a particular footprint.
	if tracks.current==water_time and tracks.revision==water_revision:return
	water_time=tracks.current
	if tracks.rain!=null:street.sync(water_time,tracks.rain.wind)
	street.step_water(tracks)
	for kind in [4,12]:
		if finishes.has(kind):finishes[kind].set_shader_parameter("street_time",water_time)
	water.set_shader_parameter("clock_seconds",water_time)
	if tracks.revision==water_revision and water_time>0.:return
	water_revision=tracks.revision
	var count=0
	for i in range(tracks.prints.size()-1,-1,-1):
		var mark=tracks.prints[i]
		if water_time-mark.time>.86:break
		if not mark.soaked:continue
		for row in mark.rows:
			if row[3]!="water":continue
			var at=Vector2(row[5].x,row[5].z)-Ground.POOL.get_center()
			var amplitude=1. if mark.kind=="rush" else .61
			water.set_shader_parameter("strike"+str(count),Vector4(at.x,at.y,mark.time,amplitude))
			count+=1
			break
		if count>=4:break
	for i in range(count,4):water.set_shader_parameter("strike"+str(i),Vector4.ZERO)

func bind_pane(source):
	pulses.clear()
	pane=source
	pane_revision=-1
	sync_pane()

func sync_pane():
	if pane==null or pane.revision==pane_revision:return
	# Integrate the actual fracture polygon once per revision. The rain
	# glass scatters about a fifth of the light, timber blocks it.
	pane_revision=pane.revision
	var flux=0.
	const SAMPLES=16
	for row in SAMPLES:
		for col in SAMPLES:
			var uv=(Vector2(col,row)+Vector2.ONE*.5)/SAMPLES
			match pane.material_at(pane.CLEAR.position+uv*pane.CLEAR.size):
				"glass":flux+=.79
				"open":flux+=1.
	window_fill.light_energy=.068*scene.key_light.light_energy*flux/(SAMPLES*SAMPLES)

func set_power(enabled):
	street.sheet.set_shader_parameter("shop_light",1. if enabled else 0.)
	if power==enabled:return
	power=enabled
	stair_battery.visible=not enabled
	work_strip.visible=enabled
	exit_strip.visible=not enabled
	for child in practicals:child.visible=enabled
	for child in shades:child.visible=enabled

# Relative light at the eyes, independent of the camera, exposure and cutaway.
# Approximate the sky through the two guard windows and the shop entrance.
# No screen readback or per-frame allocation of a scene-wide light list.
func pulse(at:Vector3):
	if pulses.size()>=2:pulses.pop_front()
	pulses.append([at,0.])

func decay(dt):
	for j in range(pulses.size()-1,-1,-1):
		pulses[j][1]+=dt
		if pulses[j][1]>=.048:pulses.remove_at(j)

func transmission(p:Vector3,q:Vector3,bulb=null):
	if obstructed(p,q,screens.get(bulb,walls)):return 0.
	var flux=1.
	if maxf(p.y,q.y)<House.H:return 1.
	if (p.y<House.H)!=(q.y<House.H):
		var at=p.lerp(q,(House.H-p.y)/(q.y-p.y))
		if at.x<-.1 or at.x>1.62 or at.z<House.UPPER or at.z>House.LOWER:return 0.
	if pane!=null and (p.z-pane.Z)*(q.z-pane.Z)<0.:
		var hit=p.lerp(q,(pane.Z-p.z)/(q.z-p.z))
		if hit.y>=House.H:
			if hit.x<House.SOUTH_OPEN.x or hit.x>House.SOUTH_OPEN.y or hit.y<House.H+.84 or hit.y>House.H+2.40:return 0.
			var material=pane.ray(p,q)
			if material=="frame" or material=="board":return 0.
			if material=="glass":flux=.79
	if minf(p.y,q.y)<House.H+1.33 and maxf(p.x,q.x)>1.84:
		if not Dining.trace(p,q).is_empty():return 0.
	return flux

# Pupil adaptation follows sustained light. A sub-50 ms muzzle pulse
# contributes to the instantaneous room sample and shadowed scene lighting.
func illumination_at(world:Vector3,instant=false)->float:
	var p=scene.to_local(world)
	var ambient=scene.light_rig
	# Night sky spill is weak compared with the direct warm bulbs.
	var level=.10*ambient.ambient_light_energy*ambient.ambient_light_color.get_luminance()
	var sun=scene.key_light
	if sun.visible:
		var aperture=0.
		if p.y>=House.H:
			var south=clampf(p.x,House.SOUTH_OPEN.x,House.SOUTH_OPEN.y)
			var west=clampf(p.z,House.WEST_OPEN.x,House.WEST_OPEN.y)
			aperture=minf(Vector2(p.x-south,p.z-House.SOUTH).length(),Vector2(p.x-House.WEST,p.z-west).length())
		elif scene.gate.visible and p.z<scene.gate.position.z:
			aperture=INF
		else:
			aperture=Vector2(maxf(0.,absf(p.x)-.94),p.z-House.GATE).length()
		level+=.047*sun.light_energy*sun.light_color.get_luminance()*(1.-smoothstep(0.,2.8,aperture))
	for lamp in eye_lights:
		if not lamp.visible or lamp.light_energy<=0.:continue
		var d=world.distance_to(lamp.global_position)
		if d>=lamp.omni_range:continue
		# The upper slab blocks downstairs lights except in the stairwell.
		var q=scene.to_local(lamp.global_position)
		if lamp==scene.gate_light and scene.gate.visible and p.z<scene.gate.position.z:
			var cross_point=p.lerp(q,(scene.gate.position.z-p.z)/(q.z-p.z))
			if absf(cross_point.x)<.979 and cross_point.y<2.442:continue
		var edge=1.-pow(d/lamp.omni_range,4.)
		var pass_through=transmission(p,q,lamp)
		if pass_through==0.:continue
		level+=pass_through*2.*lamp.light_energy*lamp.light_color.get_luminance()*edge*edge/pow(maxf(d,.72),lamp.omni_attenuation)
	if not instant:return level
	for burst in pulses:
		var d=world.distance_to(burst[0])
		if d>=1.65:continue
		level+=transmission(p,scene.to_local(burst[0]))*.85*(1.-smoothstep(.005,.048,burst[1]))*pow(1.-pow(d/1.65,4.),2.)/maxf(.29,d*d)
	return level
