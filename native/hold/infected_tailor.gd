extends RefCounted
## Two batches per outfit. All panels live in the body's bind space; their
## shared Skin continues to deform through grabs and the last fall pose.
const Legs=preload("res://hold/infected_legs.gd")
static var cache={}
var core
var close
var builder
var rig
var index={}
var profile
var cursor=0
var hem=[]
var detail_counts=[]
var ranges={}
var fabric
var cloth
var pull=Vector2.ZERO
var pressure=Vector2.ZERO
var shoulders=[]
var neck_bone
var indentation={}
const Brace=preload("res://hold/night/rail_brace.gd")
const Ground=preload("res://hold/night/ground.gd")

func build(actor,body,id):
	profile=id
	rig=actor.skeleton
	for j in body.skin.get_bind_count():index[str(body.skin.get_bind_name(j))]=j
	var mat=ShaderMaterial.new()
	cloth=mat
	neck_bone=rig.find_bone("mixamorig_Neck")
	for side in ["L","R"]:
		var joint=rig.find_bone("UpperArm."+side)
		var span=rig.get_bone_global_rest(neck_bone).origin.distance_to(rig.get_bone_global_rest(joint).origin)
		shoulders.append([joint,span])
	mat.shader=preload("res://hold/infected_clothing.gdshader")
	mat.set_shader_parameter("phase_seed",float(actor.identity%17))
	fabric=Color(["4a423b","333d42","827966","464737"][id]).srgb_to_linear()
	for fine in [false,true]:
		var key=id*2+int(fine)
		if not cache.has(key):
			cursor=0
			builder=SurfaceTool.new()
			builder.begin(Mesh.PRIMITIVE_TRIANGLES)
			neck(fine)
			for side in 2:
				shoe(side,fine)
				if fine:digits(side,body)
				else:
					palm_and_cuff(side)
					if profile==0:digits(side,body,true)
			var sewn=builder.commit()
			cache[key]=[sewn if fine else deformable(sewn),ranges.duplicate()]
		var node=MeshInstance3D.new()
		# Retain the inspection scene’s collar path on the shared skinned batch.
		node.name="FoldsFingersAndWelt" if fine else "GatheredCollar"
		body.get_parent().add_child(node)
		node.skeleton=body.skeleton
		node.skin=body.skin
		node.transform=body.transform
		node.mesh=cache[key][0]
		node.material_override=mat
		if fine:
			close=node
			ranges.merge(cache[key][1])
		else:
			core=node
			ranges=cache[key][1].duplicate()
		detail_counts.append(node.mesh.surface_get_array_index_len(0)/3)
	builder=null

# Measure after reach IK or the fall solver. Same crease through both LODs.
func strain(swing,closing):
	var pivot=rig.get_bone_global_pose(neck_bone).origin
	for i in 2:
		var limb=rig.get_bone_global_pose(shoulders[i][0]).origin
		var reach=limb.distance_to(pivot)-shoulders[i][1]
		var pos=rig.global_transform*limb
		var gap=pos.y-Ground.surface(pos)[1]
		pressure[i]=closing*(1.-smoothstep(.068,.156,gap))
		var draw=0.
		if swing!=null and swing.arm==["L","R"][i]:draw=swing.extension
		pull[i]=clampf(-.19*reach+.011*draw-.012*pressure[i],-.016,.016)
	cloth.set_shader_parameter("collar_pull",pull)

func vertex(p,n,tint,rough,uv,a,b="",w=0.):
	if b=="":b=a
	builder.set_bones(PackedInt32Array([index[a],index[b],0,0]))
	builder.set_weights(PackedFloat32Array([1.-w,w,0.,0.]))
	builder.set_normal(n.normalized())
	builder.set_color(Color(tint.r,tint.g,tint.b,rough))
	builder.set_uv(uv)
	# Bind-height weighting keeps the fine seam attached to the base knit.
	var mask=Vector2(smoothstep(1.278,1.41,p.y),smoothstep(-.081,.081,p.x)) if rough==.89 else Vector2.ZERO
	if rough==.60:mask.y=1. if p.x>0. else 0.
	builder.set_uv2(mask)
	builder.add_vertex(p)
	cursor+=1

func quad(u,v,width):
	if u==0 or v==0:return
	var k=cursor-1
	for corner in [k-width-1,k-1,k,k-width-1,k,k-width]:builder.add_index(corner)

func pipe(a,b,r,color,bone,rough=.75,detail=6):
	var axis=a.direction_to(b)
	var across=axis.cross(Vector3.UP)
	if across.length_squared()<.00001:across=axis.cross(Vector3.BACK)
	across=across.normalized()
	for j in 2:
		for k in detail+1:
			var u=float(k)/detail
			var n=across.rotated(axis,TAU*u)
			vertex(a.lerp(b,float(j))+n*r,n,color,rough,Vector2(u,j),bone)
			quad(k,j,detail+1)

func neck(fine):
	var count=48 if fine else 28
	var start=cursor
	# Knit yoke pulled by the clavicles. Rolled edge and inner neck have
	# different weights; looking sideways must not rotate the whole collar.
	var levels=[[1.279,.208,.139],[1.334,.191,.129],[1.373,.147,.115],[1.397,.105,.096],[1.425,.092,.087],[1.432,.083,.081],[1.413,.078,.075]]
	if fine:levels=[[1.413,.096,.09],[1.421,.097,.091],[1.426,.094,.089]]
	for j in levels.size():
		var row=levels[j]
		var v=float(j)/(levels.size()-1)
		for k in count+1:
			var u=float(k)/count
			var a=u*TAU
			var sag=pow(maxf(0.,cos(a)),6.)*(.046 if profile==0 else .012)
			var twist=.006*sin(a*3.+profile)+.004*cos(8.*a+v*1.14)
			var p=Vector3(sin(a)*(row[1]+twist),row[0]-sag+.008*sin(a+profile)+.011*profile/3.,.014+cos(a)*(row[2]+twist))
			var n=Vector3(sin(a),.45 if fine or j>2 else 1.14,cos(a))
			var side="Left" if sin(a)>0. else "Right"
			var amount=.44*absf(sin(a))*clampf((row[1]-.093)/.095,0.,1.)
			var tint=fabric*(1.22 if fine else .83+.17*sin(PI*v)+.076*cos(a*7.))
			vertex(p,n,tint,.89,Vector2(u,v),"Torso","mixamorig_"+side+"Shoulder",amount)
			quad(k,j,count+1)
	if fine:return
	ranges["collar"]=Vector2i(start,cursor)
	start=cursor
	var dermis=Color(["80685c","675548","806856","8c7062"][profile]).srgb_to_linear()
	for j in 10:
		var v=float(j)/9.
		for k in count+1:
			var u=float(k)/count
			var a=u*TAU
			var radius=.072+.016*(1.-v)+.004*cos(5.*a+v)+.004*pow(sin(2.*a+.75*v),8.)
			var n=Vector3(sin(a),.13,cos(a))
			var p=Vector3(radius*n.x-.009*v,1.345+v*.192,.011+.034*v+radius*n.z*.95)
			var w=smoothstep(.21,.83,v)
			if v<.32:vertex(p,n,dermis,.68,Vector2(u,v),"Torso","mixamorig_Neck",v/.32)
			else:vertex(p,n,dermis,.68,Vector2(u,v),"mixamorig_Neck","Head_2",w)
			quad(k,j,count+1)
	ranges["neck"]=Vector2i(start,cursor)

func shoe(side,fine):
	var count=36 if fine else 22
	var bone="mixamorig_"+("Left" if side==0 else "Right")+"Foot"
	var base=Legs.pad(rig,side)
	var sign_x=1. if side==0 else -1.
	var color=Color(["403832","232729","49443b","544d47"][profile]).srgb_to_linear()
	var edge=Color("282522").srgb_to_linear()
	# Profile of the sole, bevel, stitched welt, vamp and open ankle.
	var rows=[[.0032,.94],[.006,1.],[.023,1.],[.028,.974],[.036,.976],[.041,.938],[.060,.91],[.084,.76],[.106,.56],[.127,.45]]
	if fine:rows=[[.026,.998],[.029,1.001],[.032,.992]]
	var start=cursor
	for j in rows.size():
		var h=rows[j][0]
		var r=rows[j][1]
		var vamp=smoothstep(.061,.127,h)
		for k in count+1:
			var u=float(k)/count
			var a=TAU*u
			var z=signf(cos(a))*pow(absf(cos(a)),.78)
			var x=signf(sin(a))*pow(absf(sin(a)),.78)
			var width=.071-.007*(1.-smoothstep(-.85,-.23,z))-.007*exp(-21.*(z+.146)**2)
			var shift=-.008*sign_x*z
			var shape=Vector3(x*width*minf(1.,r+.36*vamp)+shift,h+.004*maxf(0.,z),z*.158*r-.067*vamp)
			var n=Vector3(x,.3+vamp,z*.73)
			var tint=(edge*1.6 if fine else edge if j<4 else color)*(.95+.091*sin(a*5.+profile))
			vertex(base+shape,n,tint,.72 if j<4 else .52,Vector2(u,h*7.),bone)
			quad(k,j,count+1)
	if not fine:
		# Close the underside against the first ring. The heel and toe
		# bars stay in the common mesh at every viewing distance.
		var center=cursor
		vertex(base+Vector3.UP*.0032,Vector3.DOWN,edge,.79,Vector2(.5,.5),bone)
		for k in count:
			for id in [center,start+k+1,start+k]:builder.add_index(id)
		var tread=cursor
		for k in 12:
			var p=base+Vector3(0.,.003,-.142+.025*k)
			var x=.055 if k>=2 and k<=9 else .042 if k!=0 else .025
			pipe(p-Vector3.RIGHT*x,p+Vector3.RIGHT*x,.003,edge,bone,.78,8)
		ranges[bone+"Tread"]=Vector2i(tread,cursor)
		ranges[bone]=Vector2i(start,cursor)
		return
	var lace=Color("706453").srgb_to_linear()
	for k in 5:
		var center=base+Vector3(.002*sign_x,.113-.0052*k,-.019+.017*k)
		for s in [-1.,1.]:
			var a=center+Vector3(.037*s,-.007,0.)
			var b=center+Vector3(-.035*s,-.010,.016)
			var mid=center+Vector3(.002*s,.002,.008)
			pipe(a,mid,.0025,lace,bone)
			pipe(mid,b,.0025,lace,bone)

func digits(side,body,bed=false):
	# Seat each nail in the last phalanx using the actual garment mesh,
	# including characters with a different length of finger or glove.
	var a=body.mesh.surface_get_arrays(0)
	var xyz=a[Mesh.ARRAY_VERTEX]
	var joints=a[Mesh.ARRAY_BONES]
	var weights=a[Mesh.ARRAY_WEIGHTS]
	var sign_x=1. if side==0 else -1.
	var prefix="mixamorig_"+("Left" if side==0 else "Right")+"Hand"
	for digit in ["Thumb","Index","Middle","Ring","Pinky"]:
		var name=prefix+digit+"3"
		if not index.has(name):continue
		var root=rig.get_bone_global_rest(rig.find_bone(name)).origin
		var axis=rig.get_bone_global_rest(rig.find_bone(prefix+digit+"2")).origin.direction_to(root)
		var up=(Vector3.UP+Vector3.RIGHT*sign_x*.21).slide(axis).normalized()
		var wide=axis.cross(up)
		var points=[]
		var tip=0.
		for j in xyz.size():
			var influence=0.
			for slot in range(4*j,4*j+4):
				if joints[slot]==index[name]:influence+=weights[slot]
			if influence<.18:continue
			var p=xyz[j]-root
			tip=maxf(tip,p.dot(axis))
			points.append(p)
		if points.size()<4 or tip<.006:
			# The second coat has an unweighted last little-finger joint.
			# Overlap the middle phalanx and round off the distal pad.
			tip=.018
			var tint=Color("796557").srgb_to_linear()
			for j in 9:
				var v=j/8.
				for k in 13:
					var angle=TAU*k/12.
					var n=up*cos(angle)+wide*sin(angle)
					var r=.0081*sqrt(maxf(0.,1.-pow(maxf(0.,(v-.65)/.35),2.)))
					var p=axis*lerpf(-.013,tip,v)+r*n
					vertex(root+p,n+axis*pow(v,6.),tint,.68,Vector2(k/12.,v),prefix+digit+"2",name,smoothstep(.08,.62,v))
					quad(k,j,13)
					points.append(p)
		var offset=cursor
		var nail=root+axis*(tip*.57)
		var rise=0.
		for p in points:
			if p.dot(axis)>tip*.27:rise=maxf(rise,p.dot(up))
		# Leave the fleshy bed in the shared skinned batch. Its top
		# follows the curved plate, and the folded rim joins the digit.
		var length=minf(tip*.58,.013)
		if bed:
			for j in 8:
				var v=clampf((j-1)/5.,0.,1.)
				for k in 9:
					var u=clampf((k-4)/3.,-1.,1.)
					var p=nail+axis*((v-.5)*length)+wide*u*.0056
					p+=up*(rise+.00032-.0026*u*u-.001*(v-.5)**2)
					var outer=k==0 or k==8 or j==0 or j==7
					var normal=up+wide*u*.39+axis*.09*(v-.5)
					if outer:
						normal=wide*u+axis*(v-.5)*2.
						p=p.lerp(root+axis*(tip*.52),.64)
					var tint=Color("76554a" if outer else "8c7062").srgb_to_linear()
					vertex(p,normal,tint,.64,Vector2(u,v),name)
					quad(k,j,9)
			ranges["bed"+name]=Vector2i(offset,cursor)
			continue
		var keratin=Color("986f59" if digit=="Thumb" else "91806c").srgb_to_linear()
		for j in 6:
			var v=float(j)/5.
			for k in 7:
				var u=k/3.-1.
				var p=nail+axis*((v-.5)*length)+wide*u*.0056+up*(rise+.0007-.0026*u*u-.001*(v-.5)**2)
				var edge=smoothstep(.78,1.,v)
				var rim=smoothstep(.64,1.,absf(u))
				var hue=keratin.lerp(Color("c4b292").srgb_to_linear(),edge*.46)
				hue*=.65+.28*smoothstep(.0,.34,v)-.25*rim-.23*exp(-pow((v-.76)*12.,2.))
				vertex(p+up*.00046*edge,up+wide*u*.39+axis*.09*(v-.5),hue,.43+.13*rim,Vector2(u,v),name)
				quad(k,j,7)
		ranges[name]=Vector2i(offset,cursor)

# Skin, cloth and the rolled hem deform in the original mesh's bind frame.
# Both detail levels keep the bearing surface, digit silhouettes and cuff.
func palm_and_cuff(i):
	var side="L" if i==0 else "R"
	var hand="Index1."+side
	var forearm="LowerArm."+side
	var prefix="mixamorig_"+("Left" if i==0 else "Right")+"Hand"
	var w=rig.get_bone_global_rest(rig.find_bone(hand)).origin
	var basis=Brace.bind_frame(rig,side)
	var dermis=Color(["806454","715549","826355","8c7160"][profile]).srgb_to_linear()
	var start=cursor
	indentation[side]={}
	# Thenar and hypothenar masses separated by the transverse palmar fold.
	for j in 21:
		var u=j/20.
		for k in 21:
			var v=k/10.-1.
			var x=.044+.054*(u-.5)*2.
			var y=v*.044
			var edge=sqrt(maxf(0.,1.-v*v))*smoothstep(.0,.23,u)*(1.-smoothstep(.72,1.,u))
			var crease=exp(-pow((u-.64-.12*v+.1*v*v)*58.,2.))
			crease+=exp(-pow((u-.32+.21*v-.21*v*v)*51.,2.))
			var height=.001+edge*(.0261+.0027*v*v-.0015*crease)
			var q=w+basis*Vector3(x,y,-height)
			var normal=(basis*Vector3((u-.5)*.59,v*.8,-1.)).normalized()
			var width=exp(-pow(v*2.9,2.))*edge
			indentation[side][cursor]=basis*Vector3(.0003*width,.0014*v*edge,.0021*width)
			var tone=dermis*(1.+.115*sin(u*PI)-.28*crease-.18*v*v)
			vertex(q,normal,tone,.60,Vector2(u,v),hand)
			quad(k,j,21)
	ranges["pad"+side]=Vector2i(start,cursor)
	start=cursor
	# Rounded dorsal knuckles and a crease over each middle joint.
	for digit in ["Thumb","Index","Middle","Ring","Pinky"]:
		for n in [1,2]:
			var label=prefix+digit+str(n)
			if not index.has(label):continue
			var ctr=rig.get_bone_global_rest(rig.find_bone(label)).origin
			var tip=rig.get_bone_global_rest(rig.find_bone(prefix+digit+str(n+1))).origin
			var axis=ctr.direction_to(tip)
			var up=basis.z.slide(axis).normalized()
			var flank=axis.cross(up)
			var radius=(.0139 if n==1 else .0113)*(.83 if digit=="Pinky" else 1.)
			for j in 7:
				var u=j/6.
				var a=(u-.5)*PI
				for k in 11:
					var v=k/10.
					var b=(v-.5)*3.51
					var dir=axis*sin(a)+(up*cos(b)+flank*sin(b))*cos(a)
					var wrinkle=exp(-pow((u-.5)*17.,2.))
					var p=ctr+dir*radius*(1.-.067*wrinkle)+up*.003
					vertex(p,dir,dermis*(.87+.16*cos(b)-.26*wrinkle),.66,Vector2(u,v),label)
					quad(k,j,11)
	ranges["knuckle"+side]=Vector2i(start,cursor)
	start=cursor
	var line=rig.get_bone_global_rest(rig.find_bone(forearm)).origin.direction_to(w)
	var radius_axis=basis.z.slide(line).normalized()
	for j in 14:
		var u=j/13.
		for k in 33:
			var angle=TAU*k/32.
			var n=radius_axis.rotated(line,angle)
			var seam=cos(PI*(u*5.+.36*sin(3.*angle)))
			var fold=1.-smoothstep(.05,.44,absf(u-.58))
			var radius=.057+.0032*seam+.0031*cos(5.*angle+profile)+.004*fold
			if j in [0,13]:radius*=.66
			var p=w+line*(-.125+u*.069+.005*sin(angle*2.+u))+n*radius
			var mud=pow(maxf(0.,sin(4.*angle+profile)*.5+.5),2.)
			indentation[side][cursor]=fold*(n*.0045*seam-line*.006)
			var tone=fabric*(.895+.15*seam-.27*mud)
			if j in [2,11]:tone=Color("94826a").srgb_to_linear()*(.7+.13*cos(16.*angle))
			vertex(p,n+line*.31*seam,tone,.87,Vector2(k/32.,u),forearm)
			quad(k,j,33)
	ranges["cuff"+side]=Vector2i(start,cursor)

func deformable(source):
	var a=source.surface_get_arrays(0)
	var out=ArrayMesh.new()
	var blends=[]
	for side in ["L","R"]:
		out.add_blend_shape("Bearing"+side)
		var shape=[]
		shape.resize(Mesh.ARRAY_MAX)
		var p=a[Mesh.ARRAY_VERTEX].duplicate()
		for k in indentation[side]:p[k]+=indentation[side][k]
		shape[Mesh.ARRAY_VERTEX]=p
		shape[Mesh.ARRAY_NORMAL]=a[Mesh.ARRAY_NORMAL]
		if a[Mesh.ARRAY_TANGENT]!=null:shape[Mesh.ARRAY_TANGENT]=a[Mesh.ARRAY_TANGENT]
		blends.append(shape)
	out.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,blends)
	indentation.clear()
	return out

func hand_load(side,amount):
	for j in 2:
		core.set_blend_shape_value(j,amount if side==["L","R"][j] else 0.)
	cloth.set_shader_parameter("bearing",Vector2(amount if side=="L" else 0.,amount if side=="R" else 0.))
