extends "res://sentinel/wardrobe.gd"
## Individually fitted MakeHuman heads. Keep all eight channels, including
## asymmetric lid timing and the independent lip, jaw and nostril controls.
const CHANNELS=["blink_left","blink_right","focus","pain","JawRelease","BrowLift","LipTension","NostrilFlare"]
var channels=PackedInt32Array()

const PROFILES={
	"gunner":["Chen","d8b69a",.63,.87,48.,Vector3(.71,.65,.60),preload("res://sentinel/chen_face.res"),preload("res://sentinel/chen_whiskers.res")],
	"engineer":["Lin","edccb5",.93,.66,77.,Vector3(.89,.95,.91),preload("res://sentinel/lin_face.res"),preload("res://sentinel/lin_whiskers.res")],
	"medic":["Zhou","fff1e2",.19,.11,106.,Vector3(1.08,.79,.58),preload("res://sentinel/zhou_face.res"),preload("res://sentinel/zhou_whiskers.res")]
}
var profile

func _init(role="gunner"):
	assert(PROFILES.has(role))
	profile=PROFILES[role]
	gunner=role=="gunner"
	engineer=role=="engineer"
	medic=role=="medic"
	complexion=Color(profile[1])

func _build_head(skull,hair):
	skin.shader=preload("res://hold/dermis.gdshader")
	skin.set_shader_parameter("skin_color",preload("res://assets/characters/realistic/Aksel_Skin_diffuse.png"))
	skin.set_shader_parameter("skin_specular",preload("res://assets/characters/realistic/Aksel_Skin_SPEC.png"))
	skin.set_shader_parameter("skin_normal",preload("res://assets/characters/realistic/Aksel_Skin_NRM.png"))
	skin.set_shader_parameter("complexion",complexion)
	skin.set_shader_parameter("age",profile[2])
	skin.set_shader_parameter("beard",profile[3])
	skin.set_shader_parameter("seed",profile[4])
	skin.set_shader_parameter("skull_socket",true)
	face=Surface.put(skull,profile[0],profile[6],skin)
	stubble=Surface.put(skull,"BrowsLashesBeard",profile[7],hair)
	for label in CHANNELS:
		var idx=face.find_blend_shape_by_name(label)
		assert(idx>=0 and idx==stubble.find_blend_shape_by_name(label))
		channels.append(idx)
	irises.set_shader_parameter("iris_tint",profile[5])
	# Measured on the open and closed lids, in the fitted helmet frame.
	_fit_eyes(skull,[Vector3(-.02905,1.6991,.0518),Vector3(.02905,1.6991,.0518)],.0159,Vector3(16.4,13.96,13.5)/15.9)

func _drive(channel,value):
	var idx=channels[channel]
	face.set_blend_shape_value(idx,value)
	stubble.set_blend_shape_value(idx,value)

func _deform(field,brow,mouth,pulse,_heat):
	var stress=clampf(.7*field.attention+.62*field.hurt+.26*field.flinch,0.,1.)
	_drive(0,blink)
	_drive(1,pow(blink,1.12))
	_drive(2,(.14+.38*stress+.15*brow)*(1.-blink))
	_drive(3,field.flinch*.48)
	_drive(4,mouth+.24*field.exertion*pulse)
	_drive(5,.07*pulse+.29*absf(field.gaze.x)*(1.-field.attention))
	_drive(6,.87*stress)
	_drive(7,pulse*(.25+.64*field.exertion))
	skin.set_shader_parameter("tension",stress)
	skin.set_shader_parameter("exertion",field.exertion)
	skin.set_shader_parameter("blink",blink)
