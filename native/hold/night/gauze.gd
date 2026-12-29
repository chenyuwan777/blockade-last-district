extends MeshInstance3D
## Two helical turns with a folded selvedge. Copy the shirt's bind weights
## at each column, so the gauze follows the fabric when the arm raises.
const LEFT=132*104+2*42*106+45*144+12*76
const STRIDE=147*74+2*18*68+157*84+2*42*72
const COLS=74
var joint
var side
var centers=[]
var contours=[]
var fraction=0.

func build(actor,label):
	side=label
	joint=8 if side=="L" else 32
	name="Dressing"+side
	actor.add_child(self)
	var a=actor.outfit.get_node("Uniform").mesh.surface_get_arrays(0)
	var base=LEFT if side=="L" else LEFT+STRIDE
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var order=[0,1,2,2,1,3]
	for j in range(56):
		var center=Vector3.ZERO
		var row=PackedVector3Array()
		for k in COLS:
			var at=a[Mesh.ARRAY_VERTEX][base+j*COLS+k]
			row.append(at)
			center+=at
		centers.append(center/COLS)
		contours.append(row)
	for k in 2*COLS+1:
		var u=float(k)/COLS
		var col=(k+18)%COLS
		for n in 21:
			var row=22+n+roundi(6.*u)
			var index=base+row*COLS+col
			var normal=(contours[row][col]-centers[row]).normalized()
			var thickness=.0023+.00235*u+(.0013 if n in [1,19] else 0.)
			if n in [0,20]:thickness-=.0014
			st.set_normal(normal)
			st.set_uv(Vector2(u,n/20.))
			st.set_bones(a[Mesh.ARRAY_BONES].slice(index*4,index*4+4))
			st.set_weights(a[Mesh.ARRAY_WEIGHTS].slice(index*4,index*4+4))
			st.add_vertex(contours[row][col]+normal*thickness)
			if n==0 or k==0:continue
			var top=k*21+n
			for corner in order:st.add_index(top-[22,21,1,0][corner])
	mesh=st.commit()
	actor.outfit.take.bind(self)
	material_override=ShaderMaterial.new()
	material_override.shader=preload("res://hold/night/gauze.gdshader")
	wind(0.)

func wind(value):
	fraction=value
	visible=fraction>0.
	material_override.set_shader_parameter("wound_turn",value*2.)

func location(actor,row,normal):
	var rig=actor.skeleton
	var frame=rig.global_transform*rig.get_bone_global_pose(joint)*skin.get_bind_pose(joint)
	var axis=(frame.basis*(centers[row+2]-centers[row-2])).normalized()
	var out=normal.slide(axis).normalized()
	var midpoint=frame*centers[row]
	var radius=0.
	for p in contours[row]:radius=maxf(radius,out.dot(frame*p-midpoint))
	var h=0. if fraction==0. else .0034+.00235*fraction
	return {"p":midpoint+out*(radius+h),"out":out,"axis":axis,"center":midpoint,"radius":radius+h}
