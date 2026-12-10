extends RefCounted
# Site-specific clinic dressing; geometry is batched with the street props.
static func build(city):
	var scene=Node3D.new();scene.name="ClinicTriageStreet";city.add_child(scene)
	var steel=city.mat("triage_steel",Color("656b65"),0.65,0.35)
	var cloth=city.mat("triage_canvas",Color("686d59"),0.98)
	var rust=city.mat("triage_rust",Color("705b44"),0.97)
	var ink=city.mat("triage_ink",Color("292e2a"),0.9)
	var faded=city.mat("triage_warning",Color("b1a47d"),1.0)
	# Folding stretcher beside the clinic. The shared nav obstacle covers it.
	var p=Vector3(58.3,0,54.4)
	city.box(scene,p+Vector3(0,0.68,0),Vector3(0.64,0.045,1.95),cloth)
	for x in [-0.36,0.36]:
		city.box(scene,p+Vector3(x,0.68,0),Vector3(0.035,0.035,2.35),steel)
		for z in [-0.72,0.72]:
			var leg=city.box(scene,p+Vector3(x,0.39,z),Vector3(0.03,0.6,0.03),steel);leg.rotation.z=-x*0.8
	city.box(scene,p+Vector3(0,0.75,0.66),Vector3(0.47,0.11,0.28),city.mats.white)
	# Worn warning board on the wall: spatial signage, not a floating HUD panel.
	city.box(scene,Vector3(53.4,1.8,54.92),Vector3(2.35,1.05,0.04),faded)
	city.box(scene,Vector3(53.4,2.29,54.89),Vector3(2.35,0.06,0.03),rust)
	var label=city.text3d(scene,"检 疫 区\n伤员请等候接应",Vector3(53.4,1.83,54.87),Color("30352d"),0.0055)
	label.rotation.y=PI;label.outline_size=0
	# Wheel-scuffed, matte crossing connects the clinic forecourt to the junction.
	var paint=ShaderMaterial.new();paint.shader=preload("res://assets/city/worn_road_paint.gdshader")
	for i in range(9):
		city.box(scene,Vector3(48,0.008,40.5+i*0.9),Vector3(2.6,0.004,0.42),paint).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Small drain-side mud strips align with the kerb and do not cover the route.
	for i in range(7):
		city.box(scene,Vector3(44.2+i*0.46,0.01,50.84),Vector3(0.37,0.005,0.12+0.04*(i%3)),rust).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.batched_instances+=city.Batcher.batch(scene)
