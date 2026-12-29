extends RefCounted
static var cached_mesh:ArrayMesh
static var bare_receiver:ArrayMesh
static func make_mesh(detachable=false) -> ArrayMesh:
	if detachable and bare_receiver!=null:return bare_receiver
	if not detachable and cached_mesh!=null:return cached_mesh
	var kit=preload("res://scripts/equipment_visual.gd").new()
	var parent="rifle"
	var steel=StandardMaterial3D.new();steel.albedo_color=Color("333936");steel.metallic=.75;steel.roughness=.64
	var polymer=StandardMaterial3D.new();polymer.albedo_color=Color("292e29");polymer.roughness=.9
	var worn=StandardMaterial3D.new();worn.albedo_color=Color("63665b");worn.metallic=.6;worn.roughness=.72
	# Metre-scale carbine, pointing along +X. Hollow rails, barrel, stock,
	# trigger guard and separate magazine preserve a readable close silhouette.
	kit.box(parent,Vector3(-.07,.01,0),Vector3(.24,.075,.052),steel)
	kit.box(parent,Vector3(.13,.018,0),Vector3(.23,.065,.056),polymer)
	kit.rod(parent,Vector3(.22,.016,0),Vector3(.43,.016,0),.008,steel)
	kit.rod(parent,Vector3(.425,.016,0),Vector3(.46,.016,0),.013,steel)
	kit.rod(parent,Vector3(.04,.055,0),Vector3(.34,.055,0),.004,steel)
	kit.box(parent,Vector3(.27,.035,0),Vector3(.015,.065,.024),steel)
	kit.rod(parent,Vector3(-.18,.02,0),Vector3(-.34,.02,0),.015,steel)
	kit.box(parent,Vector3(-.31,-.015,0),Vector3(.13,.065,.036),polymer)
	kit.box(parent,Vector3(-.385,-.018,0),Vector3(.022,.125,.048),polymer)
	kit.box(parent,Vector3(-.31,.04,0),Vector3(.15,.025,.040),polymer)
	var grip=BoxMesh.new();grip.size=Vector3(.035,.09,.035)
	kit.part(parent,grip,Transform3D(Basis(Vector3.FORWARD,-.27),Vector3(-.105,-.07,0)),polymer)
	for i in range(0 if detachable else 4):
		var magazine=BoxMesh.new();magazine.size=Vector3(.052,.033,.026)
		kit.part(parent,magazine,Transform3D(Basis(Vector3.FORWARD,i*.055),Vector3(-.005-i*i*.0018,-.045-i*.027,0)),worn)
	kit.rod(parent,Vector3(-.075,-.035,-.006),Vector3(-.075,-.07,-.006),.003,steel)
	kit.rod(parent,Vector3(-.075,-.07,-.006),Vector3(-.028,-.07,-.006),.003,steel)
	kit.rod(parent,Vector3(-.028,-.07,-.006),Vector3(-.028,-.035,-.006),.003,steel)
	kit.box(parent,Vector3(-.06,-.045,-.005),Vector3(.006,.02,.012),steel)
	for i in range(17):kit.box(parent,Vector3(-.17+i*.023,.056,0),Vector3(.011,.009,.062),steel)
	for side in [-1,1]:
		for i in range(6):kit.box(parent,Vector3(.04+i*.029,.025,side*.031),Vector3(.016,.016,.006),steel)
		for i in range(3):kit.box(parent,Vector3(-.12+i*.058,0,side*.028),Vector3(.008,.008,.005),worn)
	kit.box(parent,Vector3(-.04,.012,.029),Vector3(.07,.019,.005),polymer)
	kit.box(parent,Vector3(-.05,.02,.033),Vector3(.052,.003,.003),worn)
	kit.box(parent,Vector3(-.13,.08,0),Vector3(.025,.048,.026),steel)
	kit.box(parent,Vector3(.19,.079,0),Vector3(.014,.041,.012),steel)
	var result=ArrayMesh.new()
	for mat in kit.groups[parent]:
		var s=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in kit.groups[parent][mat]:s.append_from(part.mesh,0,part.transform)
		s.set_material(mat);s.index();s.commit(result)
	if detachable:bare_receiver=result
	else:cached_mesh=result
	return result
