extends SceneTree
## Structural / interaction regression only. Dummy mode cannot measure shading or FPS.
var errors=0

func expect(ok,details):
	if not ok:
		errors+=1
		printerr("SENTINEL failed ",details)

func _initialize():
	call_deferred("run")

func run():
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1000,680)
	var study=preload("res://sentinel/solo.tscn").instantiate()
	study.review_mode=true
	root.add_child(study)
	study.set_process(false)
	await process_frame
	var track=study.take
	expect(track.rig.get_bone_count()==65,"capture rig")
	expect(study.find_children("*","Skeleton3D").size()<=1,"one skeleton")
	expect(study.face.mesh.surface_get_array_len(0)>130000,"subdivision")
	expect(study.face.mesh.get_blend_shape_count()==4,"live shapes")
	expect(study.skin.get_shader_parameter("pigment").get_width()>=4096,"scan detail")
	for surface in [study.skin,study.irises,study.get_node("Uniform").material_override,study.hat.get_node("Shell").material_override]:
		expect(not surface.shader.get_shader_uniform_list().is_empty(),"shader "+surface.shader.resource_path)
	for id in ["Uniform","RightHand","LeftHand"]:
		var node=study.get_node(id)
		expect(node.get_node(node.skeleton)==track.rig and node.skin.get_bind_count()==65,id)
		var a=node.mesh.surface_get_arrays(0)
		expect(a[Mesh.ARRAY_WEIGHTS]!=null and a[Mesh.ARRAY_BONES]!=null,id+" weights")
	expect(study.hat.pieces>210,"hardware")
	expect(study.ui.footer.size.x<=1000,"narrow layout")
	study._animate(1.793)
	expect(study.blink>.9,"lid closure")
	study._animate(.32)
	expect(study.blink<.01,"reopen")
	study.scrub(.25)
	var before=round(study.take.time*60.)
	study.command(KEY_RIGHT)
	expect(is_equal_approx(study.take.time*60.,before+1.),"single frame")
	expect(study.gear==1,"stowed optics at rest")
	study._equipment(0)
	for gear in 4:
		expect(study.hat.visible!=study.crop.visible,"exclusive hair and helmet")
		expect(study.hat.pivot.visible==(gear==1 or gear==2),"optical gear")
		study._process(.51)
		if gear==2:expect(is_zero_approx(study.hat.pivot.rotation.x),"hinge")
		study.command(KEY_N)
	for clip in 4:
		study.scrub(.025)
		var first=track.pose[6]
		var finger=track.pose[38]
		study.scrub(.62)
		expect(not first.is_equal_approx(track.pose[6]),"head motion")
		expect(not finger.is_equal_approx(track.pose[38]),"finger motion")
		var frozen=track.time
		study._process(.036)
		expect(track.time==frozen,"paused")
		study.command(KEY_SPACE)
		for i in 4:
			study.command(KEY_1+i)
			expect(study.framing==i and study.lens.is_position_in_frustum(study.focus),"frame "+str(i))
			study._process(.019)
		study.command(KEY_A)
		study._process(.299)
		expect(track.clip==(clip+1)%4 and track.fade==0.,"crossfade")
	root.size=Vector2i(1280,800)
	await process_frame
	study.command(KEY_1)
	expect(study.lens.is_position_in_frustum(track.pose[6]*Vector3(0,1.842,-.022)),"crown visible")
	expect(not root.use_taa,"temporal trails")
	study.command(KEY_N)
	study.command(KEY_N)
	study.command(KEY_L)
	study.command(KEY_G)
	study.command(KEY_R)
	study.command(KEY_H)
	study._process(.51)
	expect(not study.ui.visible and not study.high and study.light_mode==1 and study.orbit,"controls")
	print("SENTINEL regression   checks complete   errors=",errors,"   gear=",study.hat.pieces,"   bar=",study.ui.footer.size)
	study.queue_free()
	await process_frame
	quit(1 if errors else 0)
