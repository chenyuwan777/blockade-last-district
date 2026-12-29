extends SceneTree
## Transfer the actual pose and instancing transforms to the offline portrait.
const Kit=preload("res://sentinel/kit.gd")
const Take=preload("res://sentinel/take.gd")
var data={"items":[],"pose":[]}
func matrix(t):
	var b=t.basis
	return [b.x.x,b.y.x,b.z.x,t.origin.x,b.x.y,b.y.y,b.z.y,t.origin.y,b.x.z,b.y.z,b.z.z,t.origin.z]
func flatten(group,base):
	var world=base*group.transform
	for batch in group.parts.values():
		for key in batch.instances:
			var c=key[1]
			data.items.append([batch.shape,batch.finish,[c.r,c.g,c.b],matrix(world*key[0])])
	for child in group.get_children():
		flatten(child,world)
func _initialize():
	var body=Node3D.new()
	var take=Take.new()
	take.build(body)
	take.sample(.28)
	for t in take.pose:data.pose.append(matrix(t))
	var helmet=Kit.new()
	helmet.headwear()
	helmet.pivot.rotation.x=-2.56
	flatten(helmet,take.pose[6])
	var vest=Kit.new()
	vest.plate()
	flatten(vest,take.pose[4])
	var dir=ProjectSettings.globalize_path("res://").path_join("../tools/assets-downloads/portrait").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var f=FileAccess.open(dir.path_join("pose.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"",false,true))
	print("PORTRAIT ",data.items.size()," hardware transforms")
	helmet.free()
	vest.free()
	body.free()
	quit()
