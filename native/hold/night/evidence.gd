extends Node3D
## This view consumes snapshots. It cannot move actors, spend kits or advance physics.
const Solids=preload("res://hold/solids.gd")
const Pane=preload("res://hold/night/pane.gd")
const Tracks=preload("res://hold/night/tracks.gd")
const H=3.24
const SASH_LAYER=11
const GATE_LAYER=12
const RAIL_LAYER=13
var root
var field
var sash
var signs
var board
var panel_view
var shard_nodes=[]
var lens
var stair_nodes=[]
var footprints={}
var stones=[]
var revision=-1
var glass
var shards
var sole
var view
var wear
var simulation
var lower=false
var last_count=-1
var last_tick=-1
var braces

func add_part(parent,label):
	var item=Solids.new()
	parent.add_child(item)
	item.name=label
	return item

func material(free):
	var m=ShaderMaterial.new()
	m.shader=preload("res://hold/night/glass.gdshader")
	m.set_shader_parameter("loose",free)
	return m

func setup(scene,sim):
	simulation=sim
	root=Node3D.new()
	add_child(root)
	root.position.y=H
	field=Node3D.new()
	add_child(field)
	# Replace only the south right-hand swung leaf. The other sashes stay open.
	var south=scene.upstairs.get_node("South")
	for child in south.get_children():
		if child is Node3D and child.position.x>5.3 and absf(child.position.y-.82)<.001:child.hide()
	glass=material(false)
	shards=material(true)
	sash=add_part(root,"SouthSash")
	for x in [3.673,5.327]:
		sash.trim(x,1.62,5.97,.055,1.657,.086,"4e635d",3)
		sash.trim(x+.018*signf(4.5-x),1.62,5.922,.014,1.59,.014,"212927",0)
	for y in [.814,2.426]:
		sash.trim(4.5,y,5.97,1.684,.052,.081,"586964",3)
		sash.trim(4.5,y+.021*signf(1.62-y),5.941,1.61,.012,.013,"2b3834",0)
	sash.rod(Vector3(3.666,1.442,5.876),Vector3(3.666,1.604,5.876),.022,"b7a079",3)
	for y in [1.442,1.604]:
		sash.trim(3.666,y,5.914,.035,.028,.084,"807758",3)
	preload("res://hold/rooms.gd").rails(sash)
	# The inner glazing bead has stepped putty and exposed undercoat.
	for side in [-1,1]:
		var x=4.5+side*.799
		for j in 22:
			var z=5.937+.0007*sin(j*2.817)
			sash.trim(x+side*.002,.875+j*.071,z,.009+.0019*cos(j*1.34),.0715,.012,"49473e")
		for j in 10:
			var y=.87+fmod(j*.369,1.526)
			sash.trim(x+side*(.014+.007*sin(j*23.)),y,5.9264,.007,.009+.022*absf(cos(j*38.)),.002,"916349",3)
			sash.trim(x+side*(.013+.007*sin(j*23.)),y+.003,5.9258,.004,.012,.0018,"abb3ad",3)
	sash.finish()
	view=MeshInstance3D.new()
	sash.add_child(view)
	view.position.z=Pane.Z
	view.material_override=glass
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel_view=preload("res://hold/night/panel_visual.gd").new()
	field.add_child(panel_view)
	panel_view.build()
	board=panel_view.timber
	_layer(sash,SASH_LAYER)
	_layer(panel_view,SASH_LAYER)
	braces=preload("res://hold/night/brace_visual.gd").new()
	field.add_child(braces)
	braces.name="Reinforcement"
	braces.build()
	for part in [scene.gate,braces]+scene.boards:_layer(part,GATE_LAYER)
	lens=MeshInstance3D.new()
	lens.name="HingedGlass"
	var face=simulation.pane.stair.FACE
	var plate=BoxMesh.new()
	plate.size=Vector3(face.size.x,face.size.y,simulation.pane.stair.THICK)
	lens.mesh=plate
	lens.position=Vector3(face.get_center().x,face.get_center().y,simulation.pane.stair.Z)
	lens.material_override=shards
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.add_child(lens)
	for i in 2:
		var panel=scene.scenery.get_node("StairFlight/"+["LeftBalustrade","RightBalustrade"][i])
		_layer(panel,RAIL_LAYER+i)
	sole=make_tread()
	sync()

func _layer(part,id):
	for item in part.find_children("*","GeometryInstance3D",true,false):
		item.layers=1<<(id-1)

func triangle(st,a,b,c):
	var normal=(c-a).cross(b-a).normalized()
	for v in [a,b,c]:
		st.set_normal(normal)
		st.add_vertex(v)

func prism(st,poly,depth):
	var low=Vector3(0,0,-depth*.5)
	var high=-low
	var points=[]
	for p in poly:points.append(Vector3(p.x,p.y,0.))
	for j in range(1,points.size()-1):
		triangle(st,points[0]+high,points[j+1]+high,points[j]+high)
		triangle(st,points[0]+low,points[j]+low,points[j+1]+low)
	for j in points.size():
		var a=points[j]
		var b=points[(j+1)%points.size()]
		triangle(st,a+high,b+high,b+low)
		triangle(st,a+high,b+low,a+low)

func rebuild():
	var pane=simulation.pane
	revision=pane.revision
	if is_instance_valid(signs):signs.free()
	signs=add_part(sash,"RadialFracture")
	view.visible=pane.phase<3
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in pane.cells:
		if not pane.kept(cell):continue
		prism(st,cell.points,.009)
		if pane.phase==0:continue
		if pane.phase==1 and cell.id%2==1:continue
		var a=cell.points[0]
		var b=cell.points[1]
		if pane.phase==1 and not cell.core:continue
		if pane.phase==1:b=a.lerp(b,.49+.38*sin(cell.id*3.12))
		fracture(a,b,cell.id)
		if pane.phase==2:
			var end=cell.points[3]
			# Exposed core edge, inside the surviving facet. Do not draw
			# fracture rods across the missing centre.
			var axis=Vector3(end.x-a.x,end.y-a.y,0.)
			var rim=Vector3(a.x,a.y,Pane.Z)
			for j in 4:
				var start=(j+.05+.08*sin(7*j+cell.id))*.25
				var width=.0013+.00085*absf(cos(cell.id+j*3.))
				signs.rod(rim+axis*start,rim+axis*(start+.206),width,"a7cdbe",8)
	if view.visible:view.mesh=st.commit()
	else:view.mesh=null
	if pane.phase==1:signs.ball(pane.point.x,pane.point.y,Pane.Z-.006,.038,.031,.008,"f1eee2",8)
	panel_view.rebuild_dents(pane.marks)
	_layer(panel_view.dents,SASH_LAYER)
	for record in pane.marks:
		if record[1]=="board":continue
		var p=record[0]
		for k in 5:
			signs.ball(p.x+.017*sin(k*7.),p.y+.014*cos(k*14.),5.921,.014,.01,.006,"ba9670" if k else "2b201b")
	signs.finish()
	_layer(signs,SASH_LAYER)

func fracture(a,b,id):
	var prev=a
	for k in range(1,6):
		var p=a.lerp(b,k*.2)
		if k!=5:p+=Vector2(.011*sin(k*33.+id),.014*cos(k*19.+id))
		p=p.clamp(Pane.CLEAR.position,Pane.CLEAR.end)
		for dz in [-.0056,.0056]:
			signs.rod(Vector3(prev.x,prev.y,Pane.Z+dz),Vector3(p.x,p.y,Pane.Z+dz),.0037,"d4e3df",8)
		prev=p

func make_chip(chip,stair=false):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var poly=Pane.contour(chip)
	var depth=chip.get("thick",.0045)
	var lip=minf(.00074,chip.radius*.052)
	var z=Vector3.BACK*depth*.5
	var edge=Vector3.BACK*(depth*.5-lip)
	for i in poly.size():
		var j=(i+1)%poly.size()
		var a=Vector3(poly[i].x,poly[i].y,0.)
		var b=Vector3(poly[j].x,poly[j].y,0.)
		var u=a.limit_length(a.length()-lip)
		var v=b.limit_length(b.length()-lip)
		triangle(st,z,v+z,u+z)
		triangle(st,-z,a-z,b-z)
		triangle(st,u+z,v+z,a+edge)
		triangle(st,v+z,b+edge,a+edge)
		triangle(st,a+edge,b+edge,b-z)
		triangle(st,a+edge,b-z,a-z)
	var n=MeshInstance3D.new()
	n.mesh=st.commit()
	n.material_override=shards
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if chip.large else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.add_child(n)
	if stair:
		n.name="LampFragment"+str(chip.id)
		stair_nodes.append(n)
	else:shard_nodes.append(n)

func make_tread():
	var plane=BoxMesh.new()
	plane.size=Vector3.ONE
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=plane
	batch.instance_count=Tracks.LIMIT*12*2
	batch.visible_instance_count=0
	var n=MultiMeshInstance3D.new()
	field.add_child(n)
	n.multimesh=batch
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness=.261
	n.material_override=m
	return batch

func print_steps():
	var next=0
	var tracks=simulation.tracks
	for step in tracks.prints:
		if lower and step.p.y>=H and step.support!="step":continue
		var fade=1.-smoothstep(9.,62.,tracks.current-step.time)
		for row in step.rows:
			var basis=Basis(Vector3.UP,row[6])
			for side in 2:
				if not (row[4] & (1<<side)):continue
				var p=row[5]+basis.x*(.027 if side==1 else -.027)
				p.y=row[1]+.000065*(step.id%4)
				var size=Vector3(.047 if row[0] not in [4,5] else .032,.0004,.012)
				sole.set_instance_transform(next,Transform3D(basis*Basis.from_scale(size),p))
				sole.set_instance_color(next,Color(.025,.021,.014,fade*row[2]*(.39 if row[3]=="mat" else .84)))
				next+=1
	sole.visible_instance_count=next

func sync():
	var pane=simulation.pane
	lens.visible=pane.stair.event.is_empty()
	while stair_nodes.size()<pane.stair.chips.size():make_chip(pane.stair.chips[stair_nodes.size()],true)
	for i in stair_nodes.size():
		var flake=pane.stair.chips[i]
		stair_nodes[i].transform=Transform3D(flake.basis,flake.p)
	if revision!=pane.revision:rebuild()
	sash.position.z=.011*sin(pane.jolted*122.)*pane.jolted/.156
	braces.sync(simulation.brace)
	panel_view.sync(simulation.panel,simulation.rain.timber)
	root.visible=not lower
	panel_view.visible=not lower
	while shard_nodes.size()<pane.chips.size():make_chip(pane.chips[shard_nodes.size()])
	for i in shard_nodes.size():
		var c=pane.chips[i]
		var n=shard_nodes[i]
		n.visible=not lower or c.p.y<H-.05
		n.position=c.p
		var tumble=0. if c.settled else smoothstep(.0,.145,c.p.y-H-1.01)
		n.rotation=Vector3(-PI*.5+tumble*(.92+sin(c.angle*1.61)*.66),c.angle,0.)
	while stones.size()<simulation.incoming.size():
		var n=add_part(field,"ThrownStone")
		n.ball(0,0,0,.146,.108,.127,"937c60",7)
		n.finish()
		stones.append(n)
	for i in stones.size():
		stones[i].visible=i<simulation.incoming.size()
		if stones[i].visible:stones[i].position=simulation.incoming[i].pos
	var frame=int(simulation.time*4.)
	if last_count!=simulation.tracks.revision or frame!=last_tick:
		last_count=simulation.tracks.revision
		last_tick=frame
		print_steps()
