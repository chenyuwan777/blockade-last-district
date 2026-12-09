extends SceneTree
func _init():call_deferred('run')
func vectors(data):
 var a=PackedVector3Array()
 for p in data:a.append(Vector3(p[0],p[1],p[2]))
 return a
func run():
 var cache=ProjectSettings.globalize_path('res://../tools/assets-downloads/v07/')
 for part in ['field_head','field_hand_L','field_hand_R','field_head_low','field_hand_L_low','field_hand_R_low']:
  var d=JSON.parse_string(FileAccess.get_file_as_string(cache+part+'.json'))
  var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX]=vectors(d.vertices);arrays[Mesh.ARRAY_NORMAL]=vectors(d.normals)
  var uv=PackedVector2Array()
  for p in d.uv:uv.append(Vector2(p[0],p[1]))
  arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(d.indices)
  arrays[Mesh.ARRAY_BONES]=PackedInt32Array(d.bones);arrays[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array(d.weights)
  var temporary=ArrayMesh.new();temporary.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  var st=SurfaceTool.new();st.create_from(temporary,0);st.generate_tangents();arrays=st.commit_to_arrays()
  var mesh=ArrayMesh.new();mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
  var blends:Array[Array]=[]
  for name in d.shapes:
   mesh.add_blend_shape(name)
   var blend=[];blend.resize(Mesh.ARRAY_MAX)
   var points=vectors(d.shapes[name])
   for i in range(points.size()):points[i]+=arrays[Mesh.ARRAY_VERTEX][i]
   blend[Mesh.ARRAY_VERTEX]=points
   blend[Mesh.ARRAY_NORMAL]=arrays[Mesh.ARRAY_NORMAL].duplicate()
   blend[Mesh.ARRAY_TANGENT]=arrays[Mesh.ARRAY_TANGENT].duplicate()
   blends.append(blend)
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,blends)
  var err=ResourceSaver.save(mesh,'res://assets/characters/realistic/'+part+'.res')
  print('BAKED ',part,' vertices=',d.vertices.size(),' result=',err)
 quit()
