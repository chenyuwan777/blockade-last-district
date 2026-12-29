extends RefCounted
## One cap per skull, cut on the actual scalp triangles. The hairline,
## temple notches and crown volume survive swaps of the face mesh.
static var cache={}
# Front height above eye plane, depth of temples, loft, part direction, silver.
const CUT=[
	[82,16,3,-.1,.44],[63,11,10,.8,.17],[52,8,6,-.5,.12],[48,4,13,.33,.05],
	[73,12,9,-.84,.32],[46,4,19,-.66,.01],[62,7,4,.19,.13],[39,4,25,.88,.005],
	[51,12,14,-.26,.08],[91,23,5,.47,.59],[61,13,8,-.95,.09],[68,14,11,.62,.22]]

static func height(p,c):
	var temples=smoothstep(.016,.062,absf(p.x))
	var forehead=1.707+.001*(c[0]+temples*c[1])+p.x*c[3]*.086
	var sides=1.675+.046*smoothstep(-.07,.003,p.z)-.032*exp(-pow((p.z-.017)/.011,2.))
	var hairline=lerpf(sides,forehead,smoothstep(.011,.072,p.z))
	return p.y-hairline+.0019*sin(391.*p.x+196.*p.z)

static func make(head,id):
	if cache.has(id):return cache[id]
	var c=CUT[id]
	var rng=RandomNumberGenerator.new()
	rng.seed=139+id*811
	var arr=head.surface_get_arrays(0)
	var p=arr[Mesh.ARRAY_VERTEX]
	var indices=arr[Mesh.ARRAY_INDEX]
	var t=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark=Color("291f1a").srgb_to_linear()
	var gray=Color("928a7f").srgb_to_linear()
	var center=Vector3(0.,1.709,-.013)
	for k in range(0,indices.size(),3):
		var a=p[indices[k]]
		var b=p[indices[k+1]]
		var d=p[indices[k+2]]
		if maxf(a.y,maxf(b.y,d.y))<1.669:continue
		# Clip the boundary, with a tapered bevel where it meets the skin.
		var outline=[]
		var prev=d
		var last=height(prev,c)
		for v in [a,b,d]:
			var h=height(v,c)
			if (h>0.)!=(last>0.):outline.append(prev.lerp(v,last/(last-h)))
			if h>0.:outline.append(v)
			prev=v
			last=h
		if outline.size()<3:continue
		var pts=[]
		for v in outline:
			var n=(v-center).normalized()
			var crown=smoothstep(1.715,1.807,v.y)
			var wave=sin(165.*v.x+73.*v.z+sin(v.z*97.)*1.47)
			var bulk=lerpf(.21,1.,crown)*(.9+.13*wave-.16*c[3]*n.x)
			var loft=.0013+c[2]*.001*bulk*smoothstep(0.,.021,height(v,c))
			pts.append(v+n*loft)
		for j in range(2,pts.size()):
			var u=pts[0]
			var v=pts[j-1]
			var w=pts[j]
			var area=(u-v).cross(w-v).length()
			if area<.00000001:continue
			var tint=dark.lerp(gray,c[4]*.58)*rng.randf_range(.8,1.21)
			for q in [u,v,w]:
				t.set_color(tint)
				t.set_normal((q-center).normalized())
				t.add_vertex(q)
			# Individual tapered tufts, lying along the scalp rather than
			# radiating straight out. Shared between near and distant views.
			for strand in mini(30,int(area*14800.+rng.randf())):
				var x=rng.randf()
				var y=rng.randf()
				if x+y>1.:
					x=1.-x
					y=1.-y
				var root=u+(v-u)*x+(w-u)*y
				var n=(root-center).normalized()
				var sweep=Vector3(c[3]+rng.randf_range(-.24,.24),-.52,-.78).slide(n).normalized()
				var span=n.cross(sweep)*rng.randf_range(.00042,.00131)
				var tip=root+sweep*(.003+c[2]*.00058)+n*rng.randf_range(.0008,.0034)
				var dye=(gray if rng.randf()<c[4] else dark)*rng.randf_range(.7,1.53)
				for q in [root-span,root+span,tip]:
					t.set_color(dye)
					t.set_normal(n)
					t.add_vertex(q)
	var mesh=t.commit()
	var mat=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.68
	mesh.surface_set_material(0,mat)
	cache[id]=mesh
	return mesh
