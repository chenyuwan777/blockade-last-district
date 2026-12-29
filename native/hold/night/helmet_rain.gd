extends RefCounted
## A few real glints along the silhouette. Register each one on the detailed
## outer shell rather than on the coarser strip used to resolve the flight.
const COLUMNS=184
const ROWS=77
var vertices:PackedVector3Array
var normals:PackedVector3Array
var batch=MultiMesh.new()

func _init(hat,mesh,limit):
	vertices=mesh[Mesh.ARRAY_VERTEX].slice(0,ROWS*COLUMNS)
	normals=mesh[Mesh.ARRAY_NORMAL].slice(0,ROWS*COLUMNS)
	var drop=SphereMesh.new()
	drop.radius=1.
	drop.height=2.
	drop.radial_segments=12
	drop.rings=6
	batch.mesh=drop
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.instance_count=limit
	batch.visible_instance_count=0
	batch.custom_aabb=AABB(Vector3(-.12,1.68,-.174),Vector3(.24,.18,.302))
	var hint=StandardMaterial3D.new()
	hint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	hint.albedo_color=Color(.52,.63,.68,.19)
	hint.roughness=.069
	hint.metallic_specular=.76
	var node=MultiMeshInstance3D.new()
	node.name="ShellDrops"
	node.multimesh=batch
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override=hint
	hat.add_child(node)

func anchor(hit):
	var row=0.
	var col=0.
	var first=0
	for j in 3:
		var index=hit.corners[j*2].indices[hit.corners[j*2+1]]
		var x=index%COLUMNS
		if j==0:first=x
		# Interpolate across the cap's wrap seam in the short direction.
		if x-first>COLUMNS/2:x-=COLUMNS
		if first-x>COLUMNS/2:x+=COLUMNS
		row+=hit.blend[j]*floorf(float(index)/COLUMNS)
		col+=hit.blend[j]*x
	var k=clampi(roundi(row),0,ROWS-1)*COLUMNS+posmod(roundi(col),COLUMNS)
	var normal=normals[k].normalized()
	var frame=Basis(Quaternion(Vector3.UP,normal))
	return Transform3D(frame,vertices[k])

func sync(shell):
	var count=0
	for i in shell.marks.size():
		# Free water shrinks first, leaving a film under it for longer.
		var t=smoothstep(.32,.92,shell.marks[i].w)
		if t<=.001:continue
		var mount=shell.mounts[i]
		var r=(.00135+.00032*sin(267.*mount.origin.x))*sqrt(t)
		mount.basis=mount.basis*Basis.from_scale(Vector3(r,r*.69,r))
		batch.set_instance_transform(count,mount)
		count+=1
	batch.visible_instance_count=count
