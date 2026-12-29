extends "res://hold/infected_tailor.gd"
## Only the extra collar, welt and shoulder panels vary. All hand, pressure
## morph and sole data stay in the shared physical outfit.
const Cast=preload("res://hold/civilian.gd")
static var patterns={}
# Open angle, stand height, lapel width, shoulder ease, shoe height.
const PATTERN=[
	[.24,.028,.014,.009,.101],[.53,.032,.041,.012,.131],
	[.17,.053,.012,.015,.127],[.096,.066,.014,.023,.076],
	[.35,.022,.017,.007,.083],[.45,.038,.046,.018,.104],
	[.13,.044,.018,.013,.134],[.38,.029,.031,.011,.091]]
var cut
var edge
var spec

func sew(kit,body,style):
	cut=style
	var key=kit.profile*8+cut
	if not patterns.has(key):
		profile=kit.profile
		index=kit.index
		rig=kit.rig
		spec=PATTERN[cut]
		fabric=Color(Cast.DYE[cut]).srgb_to_linear()
		edge=Color(Cast.EDGE[cut]).srgb_to_linear()
		builder=SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		collar()
		for side in 2:shoe_rim(side)
		panels(body)
		patterns[key]=builder.commit()
		builder=null
	var node=MeshInstance3D.new()
	node.name="CivilianOuterwear"
	body.get_parent().add_child(node)
	node.skeleton=body.skeleton
	node.skin=body.skin
	node.transform=body.transform
	node.mesh=patterns[key]
	node.material_override=kit.cloth
	return node

func collar():
	# A continuous turned edge with a free lapel on each side of the opening.
	# Profile 1 has a high, heavy underlying coat, 3 a narrow hunched back.
	var count=44
	var bulky=profile==1
	for j in 8:
		var v=[0.,.26,.68,.89,.96,1.,.96,.42][j]
		for k in count+1:
			var u=float(k)/count
			var lapel=pow(absf(2.*u-1.),10.)
			var opening=spec[0]*(1.33-.52*v)
			var a=lerpf(opening,TAU-opening,u)
			var n=Vector3(sin(a),0.,cos(a))
			var back=maxf(0.,-n.z)
			var r=.096+.049*(1.-v)+(.032 if bulky else 0.)
			r+=spec[2]*lapel*v+.004*sin(7.*a+2.*v)+.002*sin(17.*a-v)
			if j>=5:r-=[.003,.008,.018][j-5]
			if cut==5:r+=.067*back*sin(PI*v*.81)
			var y=1.373+(.055+spec[1])*v+.007*sin(3.*a+.46*cut)
			if bulky:y+=.039
			y-=maxf(n.z,0.)**4*(.028+.021*(1.-v))
			y-=lapel*(1.-v)*.068
			if cut==5:y-=.045*back
			var pos=Vector3(n.x*(r+.02*(1.-v)),y,.009+n.z*(r+.006))
			var normal=Vector3(n.x,.45,n.z)
			if j==5:normal=Vector3.UP
			elif j>=6:normal=-n
			var shoulder="mixamorig_"+("Left" if n.x>0. else "Right")+"Shoulder"
			var tint=edge if j==4 or k in [0,count] else fabric*(.64+.35*v+.061*cos(12.*a))
			vertex(pos,normal,tint,.89,Vector2(u,v*.5),"Torso",shoulder,.38*(1.-v)*absf(n.x))
			quad(k,j,count+1)

func shoe_rim(side):
	var base=Legs.pad(rig,side)
	var bone="mixamorig_"+("Left" if side==0 else "Right")+"Foot"
	var height=spec[4]
	for j in 5:
		var r=[.86,1.,1.03,1.,.78][j]
		for k in 21:
			var a=TAU*k/20.
			var n=Vector3(sin(a),.16,cos(a))
			var h=height+[-.026,-.012,-.005,0.,-.005][j]+.008*n.z
			var q=Vector3(.073*n.x*r,h,-.046+.104*r*n.z)
			vertex(base+q,n,edge if j==2 else fabric*.57,.76,Vector2(k/20.,j*.2),bone)
			quad(k,j,21)

func panels(body):
	# Copy only the fabric islands, never a whole actor. Lay in the folds in
	# bind space. The opening, armholes and hem taper back into the base.
	var arr=body.mesh.surface_get_arrays(0)
	var p=arr[Mesh.ARRAY_VERTEX]
	var indices=arr[Mesh.ARRAY_INDEX]
	var ns=arr[Mesh.ARRAY_NORMAL]
	var joints=arr[Mesh.ARRAY_BONES]
	var weights=arr[Mesh.ARRAY_WEIGHTS]
	var used={}
	var hemline=[1.17,1.07,1.21,1.04,1.23,1.18,1.17,1.09][cut]
	var armhole=[.26,.31,.28,.184,.21,.29,.27,.225][cut]
	if profile==1:armhole+=.078
	for k in range(0,indices.size(),3):
		var mid=(p[indices[k]]+p[indices[k+1]]+p[indices[k+2]])/3.
		if mid.y<hemline or absf(mid.x)>armhole or mid.y>1.505:continue
		for j in range(k,k+3):
			var i=indices[j]
			if not used.has(i):
				var q=p[i]
				var n=ns[i]
				var border=minf(armhole-absf(q.x),q.y-hemline)
				var rib=cos(q.y*103.+q.x*3.) if cut in [3,5] else sin(q.x*124.+q.y*37.)
				var seam=absf(q.x)<.016 and q.z>.047
				var ease=spec[3]*(.79+.21*rib)*smoothstep(-.01,.071,border)-.001
				var tint=edge if seam or border<.014 else fabric*(.91+.11*rib)
				used[i]=cursor
				builder.set_bones(joints.slice(i*4,i*4+4))
				builder.set_weights(weights.slice(i*4,i*4+4))
				builder.set_uv(Vector2(q.x*1.5,q.y))
				builder.set_uv2(Vector2.ZERO)
				builder.set_color(Color(tint.r,tint.g,tint.b,.88))
				builder.set_normal(n)
				builder.add_vertex(q+n*ease)
				cursor+=1
			builder.add_index(used[i])
