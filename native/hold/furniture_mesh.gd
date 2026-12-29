extends RefCounted
## Reusable indexed surfaces. Distances are in metres for the textiles, unit
## diameter and height for turned objects. Each patch retains its sewn UVs.
static func grid(cols:int,rows:int,sample:Callable,two_sided=false,wrap=false)->ArrayMesh:
	var points=PackedVector3Array()
	var normals=PackedVector3Array()
	var uvs=PackedVector2Array()
	var indices=PackedInt32Array()
	var stride=cols+1
	for j in rows+1:
		for i in cols+1:
			var uv=Vector2(i/float(cols),j/float(rows))
			points.append(sample.call(uv.x,uv.y))
			uvs.append(uv)
	for j in rows+1:
		for i in cols+1:
			var n=j*stride+i
			var left=n-1 if i>0 else n+cols-1 if wrap else n
			var right=n+1 if i<cols else n-cols+1 if wrap else n
			var du=points[right]-points[left]
			var dv=points[mini(rows,j+1)*stride+i]-points[maxi(0,j-1)*stride+i]
			normals.append(dv.cross(du).normalized())
			if i<cols and j<rows:
				indices.append_array(PackedInt32Array([n,n+1,n+stride,n+1,n+stride+1,n+stride]))
	if two_sided:
		var count=points.size()
		points.append_array(points.duplicate())
		uvs.append_array(uvs.duplicate())
		for i in count:normals.append(-normals[i])
		for i in range(indices.size()-1,-1,-1):indices.append(count+indices[i])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=indices
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return m

static func turn(profile:Array):
	var last=profile.size()-1
	return grid(40,last,func(u,v):
		var p=profile[roundi(v*last)]
		return Vector3(-sin(TAU*u)*p[0],p[1],cos(TAU*u)*p[0]),false,true)

static func rolled(t:float,edge:float,r:float)->Vector2:
	# Quarter circle over a rail, continuing into a vertical fold.
	var over=maxf(0.,t-edge)
	var a=minf(PI*.5,over/r)
	return Vector2(minf(t,edge)+r*sin(a),r*(1.-cos(a))+maxf(0.,over-PI*.5*r))

# Two cut panels and a continuous boxing strip. Edges are sewn between
# corresponding vertices, including around the foot of the bed. One surface
# per cushion; no floating rods pretending to be piping.
static func boxed(cols,rows,pattern):
	var stride=cols+1
	var count=stride*(rows+1)
	var faces=PackedInt32Array()
	var points=PackedVector3Array()
	var normals=PackedVector3Array()
	var uv=PackedVector2Array()
	for layer in 2:
		for j in rows+1:
			for i in cols+1:
				var u=float(i)/cols
				var v=float(j)/rows
				points.append(pattern.call(u,v,layer))
				uv.append(Vector2(u,v))
	for j in rows+1:
		for i in cols+1:
			var a=j*stride+i
			if i==cols or j==rows:continue
			var b=a+stride
			faces.append_array(PackedInt32Array([a,a+1,b,b,a+1,b+1,a+count,b+count,a+count+1,b+count,b+count+1,a+count+1]))
	normals.resize(count*2)
	for n in count*2:
		var i=n%stride
		var j=(n%count)/stride
		var dx=points[n+int(i<cols)]-points[n-int(i>0)]
		var dz=points[n+stride*int(j<rows)]-points[n-stride*int(j>0)]
		normals[n]=dz.cross(dx).normalized()*(1. if n<count else -1.)
	var border=[]
	for i in cols:border.append(i)
	for j in rows:border.append(j*stride+cols)
	for i in cols:border.append(count-1-i)
	for j in rows:border.append((rows-j)*stride)
	for i in border.size():
		var a=border[i]
		var b=border[(i+1)%border.size()]
		faces.append_array(PackedInt32Array([a,count+a,b,b,count+a,count+b]))
		var outward=(points[b]-points[a]).cross(points[count+a]-points[a]).normalized()
		for n in [a,b,a+count,b+count]:normals[n]=(normals[n]+outward*.69).normalized()
	var mesh=ArrayMesh.new()
	var arr=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=points
	arr[Mesh.ARRAY_NORMAL]=normals
	arr[Mesh.ARRAY_INDEX]=faces
	arr[Mesh.ARRAY_TEX_UV]=uv
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

# The cushions are in metres. The two worn seats have different residual
# compression beneath the hips and where each loose pillow rests.
static func cushion(u,v,layer,back,side):
	var x=(u-.5)*(.881 if back else .886)
	var z=(v-.5)*(.53 if back else .67)
	var edge=minf(.5-absf(u-.5),.5-absf(v-.5))
	var crease=exp(-pow((edge-.042)*58.,2.))
	var roll=1.-smoothstep(0.,.132,edge)
	var fold=.0027*sin(79.*x+sin(z*52.)*1.9)*roll
	var welt=.0038*exp(-edge*94.)-.0021*crease
	var corner=1.-smoothstep(.0,.114,maxf(minf(u,1.-u),minf(v,1.-v)))
	x-=signf(x)*corner*.021
	z-=signf(z)*corner*.021
	var y=0.
	if back:
		var button=exp(-pow((x-roundf(x/.22)*.22)/.049,2.)-pow((z-.022)/.052,2.)) if absf(x)<.34 else 0.
		y=.099-.049*roll-.024*button+.006*sin(x*16.+z*2.)+fold
		if layer:y=-.051+.009*roll
	else:
		var hip=exp(-pow((x+.043*side)/.245,2.)-pow((z-.062)/.197,2.))
		var pillow=exp(-pow((x-side*.237)/.14,2.)-pow((z+.02)/.11,2.))
		y=.116-.043*roll-hip*(.037 if side<0 else .024)-.016*pillow+fold
		if layer:y=-.091+.019*roll
	return Vector3(x,y+welt*(1. if not layer else -1.),z)

static func bedding(u,v,layer):
	var sx=(u*2.-1.)*1.414
	var sz=(v*2.-1.)*1.218
	var side=rolled(absf(sx),.981,.064)
	var foot=rolled(sz,.793,.067)
	var corner=minf(side.y,foot.y)
	var ripple=sin(sz*24.+sx*3.)+.44*sin(sz*39.+2.)+.23*sin(sz*61.)
	var x=side.x+(.088+.047*ripple)*side.y+(.34+.14*ripple)*corner
	var z=foot.x+(.094+.077*sin(sx*28.))*foot.y+(.31+.18*sin(sx*24.))*corner
	var drop=Vector2(side.y,foot.y).length()
	var border=minf(minf(u,1.-u),minf(v,1.-v))
	var cuff=.065*exp(-pow((v-.069)*20.,2.))
	var stitch=absf(sin(u*PI*10.+.32*sin(v*13.))*sin(v*PI*9.+.16*sin(u*17.)))
	var loft=(.034+.031*sqrt(stitch)+.005*ripple+.008*sin(sx*6.+sz*3.)+cuff)*smoothstep(0.,.027,border)
	var turn=Vector2(minf(absf(sx)-.981,.1),minf(sz-.793,.105)).max(Vector2.ZERO)
	var a=minf(PI*.5,turn.length()*15.)
	var flat=turn.normalized()*sin(a)
	var fill=0. if layer else loft+.009
	var y=.660-drop+cos(a)*fill
	return Vector3(signf(sx)*(x+flat.x*fill),y,z+flat.y*fill)

static func linen(u,v):
	var sx=(u*2.-1.)*1.005
	var sz=(v*2.-1.)*.724
	var side=rolled(absf(sx),.766,.026)
	var foot=rolled(absf(sz),.504,.026)
	var corners=minf(side.y,foot.y)
	var folds=sin(sz*24.+sx*3.)+.52*sin(sz*39.+2.)+.32*sin(sz*61.)
	var x=signf(sx)*(side.x+(corners+.25*side.y)*(.33+folds*.32))
	var z=foot.x+(corners+.25*foot.y)*(.35+.46*sin(sx*24.+.6)+.18*sin(sx*37.))
	return Vector3(x,-Vector2(side.y,foot.y).length()+.0024*sin(24.*sx+12.*sz),z*signf(sz))

static func pillow(u:float,v:float):
	var a=-TAU*u
	var b=PI*(v-.5)*.9997
	var wave=sin(17.*a+sin(b*4.))+.4*sin(29.*a-b)
	var r=pow(cos(b),.47)*(.5+.008*wave-.04*exp(-absf(b)*13.))
	var x=signf(sin(a))*pow(absf(sin(a)),.42)*r
	var z=signf(cos(a))*pow(absf(cos(a)),.46)*r
	var y=sin(b)*(.5+.035*wave*(1.-absf(sin(b))))+.03*sin(a*4.)*cos(b)
	return Vector3(x,y,z)

static func pleat(u:float,v:float):
	var a=TAU*(u*6.+.095*sin(5.*v+u*9.)+.041*sin(u*14.))
	var y=v-.5+.012*sin(u*17.)*(1.-v)
	return Vector3((u-.5)*(.87+.13*cos(v*3.7)),y,.39*sin(a)+.07*sin(2.*a)+.08*cos(v*6.+u*7.))

static func build(key:String):
	match key:
		"quilt":return boxed(92,80,bedding)
		"linen":return grid(68,56,linen,true)
		"seatLeft","seatRight","tuft":
			return boxed(60,48,cushion.bind(key=="tuft",-1 if key=="seatLeft" else 1))
		"pillow":return grid(64,24,pillow,false,true)
		"curtain":return grid(76,25,pleat,true)
		"leaf":return grid(8,13,func(u,v):
			var w=pow(maxf(.00001,sin(PI*v)),.73)
			return Vector3((u-.5)*w,v,.24*sin(PI*v)-.32*v*v+.18*absf(u-.5)*w),true)
		"awning":return grid(8,20,func(u,v):
			var p=rolled(v*1.6,1.21,.099)
			return Vector3((u-.5)*.322,-.158*p.x-p.y-.018*sin(u*PI)-.058*p.y*sin(PI*u),p.x),true)
		"bowl":return turn([[.001,0],[.21,0],[.22,.12],[.24,.16],[.34,.26],[.44,.54],[.49,.83],[.5,.96],[.485,1.],[.457,.952],[.425,.673],[.36,.48],[.25,.30],[.001,.255]])
		"pitcher":return turn([[.001,0],[.28,0],[.30,.05],[.32,.11],[.464,.19],[.5,.42],[.475,.59],[.423,.68],[.284,.75],[.19,.79],[.18,.93],[.24,.99],[.18,1.],[.148,.97],[.12,.8],[.001,.74]])
		"urn":return turn([[.001,0],[.32,0],[.33,.05],[.42,.17],[.44,.64],[.5,.72],[.5,.86],[.475,.9],[.4,.91],[.41,.99],[.36,1.],[.34,.932],[.375,.76],[.323,.2],[.001,.146]])
		"cup":return turn([[.001,0],[.29,0],[.32,.13],[.43,.73],[.5,.96],[.485,1.],[.445,.972],[.391,.72],[.28,.135],[.001,.128]])
		"shade":return grid(96,4,func(u,v):
			var r=(.5-.207*v)*(1.-.043*pow(sin(u*PI*48.),2.))
			return Vector3(-sin(TAU*u)*r,v,cos(TAU*u)*r),true,true)
	return null
