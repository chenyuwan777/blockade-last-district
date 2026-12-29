extends Node3D
## Shared by the motion viewer and the rifleman. Each provides one skeletal driver.
var take
var complexion=Color("edcfbb")
var gunner=false
var has_rest=false
var engineer=false
var medic=false
var aid_bag
var gear_target:Node3D
const Surface=preload("res://sentinel/surface.gd")
const Kit=preload("res://sentinel/kit.gd")
var face
var stubble
var crop
var hat
var eyes=[]
var treads=[null,null]
var irises=ShaderMaterial.new()
var skin=ShaderMaterial.new()
var gear=0
var light_mode=0
var blink=0.
var seconds=0.
var pupil=.14
var hinge=-2.56

# The studio leaves this unset. The live rig supplies angles in skull space
# and a light sample, never a camera index or a presentation lighting preset.
class FieldPose:
	var gaze=Vector2.ZERO
	var converge=.42
	var illumination=.3
	var attention=0.
	var flinch=0.
	var exertion=0.
	var hurt=0.
	var closed=false

	func pupil_target()->float:
		return .096+.094/(1.+pow(illumination/.10,1.65))

func shader(s:Shader):
	var m=ShaderMaterial.new()
	m.shader=s
	return m

func _build_head(skull,hair):
	skin.shader=preload("res://sentinel/skin.gdshader")
	skin.set_shader_parameter("pigment",preload("res://sentinel/lambertian.jpg"))
	skin.set_shader_parameter("elevation",preload("res://sentinel/Disp.jpg"))
	skin.set_shader_parameter("gloss",preload("res://sentinel/Map-SPEC.jpg"))
	face=Surface.put(skull,"Scan",Surface.mesh("head"),skin)
	stubble=Surface.put(skull,"BrowsLashesBeard",Surface.mesh("whiskers"),hair)
	crop=Surface.put(skull,"Hair",Surface.mesh("crop"),hair)
	var centers=[]
	for x in [-.703,.531]:
		centers.append(Vector3((x+.078)*.0514,1.609+1.702*.0514,-.029+1.497*.0514))
	_fit_eyes(skull,centers,.01465,Vector3(1.11,.934,.945))

func _fit_eyes(skull,centers,radius,axes):
	var globe=SphereMesh.new()
	globe.radius=radius
	globe.height=radius*2.
	globe.radial_segments=64
	globe.rings=42
	for center in centers:
		# Fit the orbit in skull space. Rotate a sphere inside that fixed
		# ellipsoid so looking sideways cannot push its rim through a lid.
		var orbit=Node3D.new()
		skull.add_child(orbit)
		orbit.position=center
		orbit.scale=axes
		var eye=Surface.put(orbit,"Eye",globe,irises)
		eyes.append(eye)

func _actor():
	var skull=take.socket(self,6,"Cranium")
	var hair=StandardMaterial3D.new()
	hair.vertex_color_use_as_albedo=true
	hair.cull_mode=BaseMaterial3D.CULL_DISABLED
	hair.roughness=.768
	irises.shader=preload("res://sentinel/iris.gdshader")
	_build_head(skull,hair)
	hat=Kit.new()
	hat.name="Helmet"
	skull.add_child(hat)
	var cover=shader(preload("res://sentinel/fabric.gdshader"))
	cover.set_shader_parameter("helmet",true)
	if gunner:cover.set_shader_parameter("pattern_offset",Vector2(.295,-.083))
	Surface.put(hat,"Shell",Surface.mesh("helmet"),cover)
	if engineer:cover.set_shader_parameter("pattern_offset",Vector2(-.218,.135))
	if medic:cover.set_shader_parameter("pattern_offset",Vector2(.154,.429))
	hat.headwear(gunner,engineer,medic)
	hat.finish()
	_equipment(1)
	var carrier=Kit.new()
	take.socket(self,4,"Chest").add_child(carrier)
	gear_target=carrier.plate(has_rest)
	carrier.finish()
	if gunner:
		var belt=Kit.new()
		take.socket(self,1,"Belt").add_child(belt)
		gear_target=belt.gunner_pouch()
		belt.finish()
	if engineer:
		var tools=Kit.new()
		take.socket(self,1,"Belt").add_child(tools)
		gear_target=tools.engineer_kit()
		tools.finish()
	if medic:
		aid_bag=preload("res://sentinel/aid_bag.gd").new()
		take.socket(self,1,"Belt").add_child(aid_bag)
		aid_bag.build()
		gear_target=aid_bag.body
	var fatigues=shader(preload("res://sentinel/fabric.gdshader"))
	if engineer:fatigues.set_shader_parameter("pattern_offset",Vector2(-.173,.83))
	if medic:fatigues.set_shader_parameter("pattern_offset",Vector2(.262,-.52))
	if gunner:fatigues.set_shader_parameter("pattern_offset",Vector2(.537,.215))
	take.bind(Surface.put(self,"Uniform",Surface.mesh("uniform"),fatigues))
	var hands=shader(preload("res://sentinel/hand_skin.gdshader"))
	hands.set_shader_parameter("skin_color",preload("res://assets/characters/realistic/Aksel_Skin_diffuse.png"))
	hands.set_shader_parameter("skin_specular",preload("res://assets/characters/realistic/Aksel_Skin_SPEC.png"))
	hands.set_shader_parameter("skin_normal",preload("res://assets/characters/realistic/Aksel_Skin_NRM.png"))
	hands.set_shader_parameter("complexion",complexion)
	take.bind(Surface.put(self,"LeftHand",preload("res://assets/characters/realistic/field_hand_L.res"),hands))
	take.bind(Surface.put(self,"RightHand",preload("res://assets/characters/realistic/field_hand_R.res"),hands))
	for side in [-1,1]:
		var boot=Kit.new()
		take.socket(self,57 if side==1 else 62,"Foot").add_child(boot)
		boot.boot(side)
		boot.finish()
		var lug=boot.get_node("bevel0")
		lug.material_override=lug.material_override.duplicate()
		lug.material_override.set_shader_parameter("sole_water",0.)
		treads[0 if side==1 else 1]=lug.material_override
		var pouch=Kit.new()
		take.socket(self,55 if side==1 else 60,"Thigh").add_child(pouch)
		pouch.pocket(side)
		pouch.finish()

func _equipment(id:int):
	gear=posmod(id,4)
	hat.visible=gear!=3
	hat.pivot.visible=gear==1 or gear==2
	if crop!=null:crop.visible=gear==3
	if gear==0 or gear==3:hinge=-2.56
	hat.pivot.rotation.x=hinge

func _animate(dt,field:FieldPose=null):
	seconds+=dt
	var t=seconds*1.043+.81 if gunner else seconds
	if engineer:t=seconds*.951+1.62
	if medic:t=seconds*1.071+2.98
	var pulse=.5+.5*sin(t*1.618+.098*sin(t*3.06))
	var brow=.22+.13*sin(t*1.27)+.124*sin(2.458*t)+.135*float(take.clip==2)
	var mouth=.106+pulse*.19+.095*sin(t*2.58)+.15*float(take.clip==3)
	blink=0.
	for beat in [1.79,5.48,5.79,9.54,12.48]:
		var k=fposmod(t,13.94)-beat
		blink=maxf(blink,smoothstep(-.068,.007,k)*(1.-smoothstep(.022,.152,k)))
	var saccade=.061*tanh(14.*sin(t*2.047))+.043*tanh(21.*sin(t*3.093+2.))
	var tilt=.033*tanh(24.*sin(t*1.46))+.015
	var offset=take.pose[6].basis.get_euler()
	var pitch=clampf(tilt-offset.x*.16,-.118,.116)
	var yaw=clampf(saccade-offset.y*.128,-.214,.214)
	var converge=.42
	var heat=.16+take.clip*.11
	if field!=null:
		var free=1.-field.attention
		pitch=clampf(-field.gaze.y+pitch*.34*free,-.118,.116)
		yaw=field.gaze.x+yaw*.42*free
		converge=field.converge
		# Lids follow the downward turn. The same closure drives the scan,
		# eyelashes and skin response, including full blinks on impact.
		var follow=.15*smoothstep(.028,.116,pitch)
		blink=1. if field.closed else maxf(lerpf(follow,1.,blink),field.flinch)
		brow=clampf(brow+.38*field.flinch+.19*field.hurt,0.,1.)
		mouth=clampf(mouth+.21*field.exertion*pulse+.12*field.flinch,0.,1.)
		heat=.16+.4*field.exertion+.09*field.hurt
		var goal=field.pupil_target()
		var speed=6.4 if goal<pupil else 2.55
		pupil=lerpf(pupil,goal,1.-exp(-speed*dt))
		irises.set_shader_parameter("pupil",pupil)
	else:
		pupil=lerpf(pupil,[.137,.106,.178][light_mode],1.-exp(-3.8*dt))
		irises.set_shader_parameter("pupil",pupil+.006*sin(t*3.145))
	for eye in eyes:
		var turn=yaw-eye.get_parent().position.x*converge
		eye.rotation=Vector3(pitch,clampf(turn,-.19,.19) if field!=null else turn,0.)
	skin.set_shader_parameter("throat",take.pose[6].affine_inverse()*take.pose[4])
	_deform(field,brow,mouth,pulse,heat)

func _deform(_field,brow,mouth,pulse,heat):
	for obj in [face,stubble]:
		obj.set_blend_shape_value(0,blink)
		obj.set_blend_shape_value(1,brow)
		obj.set_blend_shape_value(2,mouth)
		obj.set_blend_shape_value(3,pulse)
	skin.set_shader_parameter("heat",heat)
	skin.set_shader_parameter("blink",blink)
