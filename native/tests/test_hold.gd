extends SceneTree
const S=preload("res://hold/defense.gd")
const Scene=preload("res://hold.tscn")
var checks=0
var failures=0
var game

func _initialize():
	if DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	AudioServer.set_bus_mute(0,true)
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	else:print("PASS ",label)

func click(b):
	for state in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=b.get_global_rect().get_center()
		e.global_position=e.position
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=state
		root.push_input(e,true)

func key(code):
	for state in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=state
		root.push_input(e,true)

func play(dynamic):
	var sim=S.new()
	sim.toggle()
	var stairs=0
	var came_inside=0
	var positions={}
	var continuous=true
	var lowest=100.
	for i in 5400:
		if dynamic and i%120==0:
			var n=sim.counts()
			sim.dispatch(2 if n[2]>0 else 0 if n[0]>n[1] else 1)
		sim.tick(1./60.)
		lowest=minf(lowest,sim.door)
		for m in sim.hostiles:
			if m.stage=="stairs":
				stairs+=1
				if m.point.x<-.1 or m.point.x>1.62:continuous=false
			if m.stage=="shop":came_inside+=1
			if positions.has(m.id) and positions[m.id].distance_to(m.point)>.07:continuous=false
			positions[m.id]=m.point
		sim.events.clear()
		if sim.finished():break
	print("RUN dynamic=",dynamic," mode=",sim.mode," seconds=",sim.time," stopped=",sim.stopped," intruders=",sim.breaches," minimum door=",lowest)
	check(continuous,"No enemy teleportation, staircase matches opening")
	if dynamic:
		check(sim.mode=="won" and sim.time==90 and sim.cursor==72,"Active redeployment survives all 13 groups")
	else:
		check(came_inside>0 and stairs>0 and lowest==0 and sim.mode=="lost" and sim.breaches>=3,"Ignoring other approaches leads to a physical breach and loss")
	var frozen=sim.time
	sim.tick(.016)
	check(sim.time==frozen,"Terminal state is stable")

func rules():
	var s=S.new()
	var helper=s.team[3]
	var west=s.team[0]
	var target=s.spawn(0,5)
	S.place(target,Vector3(-10,0,3))
	check(S.visible_from(west,target) and not S.visible_from(s.team[1],target),"West opening selects street targets, opposite wall blocks")
	S.place(target,Vector3(-6.13,0,3))
	check(not S.visible_from(west,target),"Sill prevents firing straight through wall")
	S.place(target,Vector3(-6.65,0,-5.6))
	check(not S.visible_from(west,target),"Side of opening prevents firing through wall")
	s.hostiles.clear()
	s.toggle()
	s.schedule.clear()
	var previous=helper.point
	var okay=true
	for i in 202:
		if i%6==0:s.dispatch(1)
		s.tick(1./60.)
		if helper.point.distance_to(previous)>.076:okay=false
		previous=helper.point
	check(okay and helper.station==1 and helper.point==S.BRANCHES[1].back(),"Repeated orders preserve progress to second position")
	s.dispatch(2)
	s.tick(.016)
	check(helper.station==-1 and not S.visible_from(helper,target),"A moving support soldier cannot fire from his old window")
	s.door=42.
	s.reinforce()
	var intermediate=false
	for i in 480:
		s.tick(1./60.)
		if helper.elevation>0 and helper.elevation<S.H:intermediate=true
		if s.work>0:break
	check(intermediate and helper.elevation==0 and s.work>0 and s.kits==2 and s.door==42,"Repair requires a real trip down the stairs and to the door")
	s.dispatch(0)
	for i in 35:s.tick(1./60.)
	check(s.kits==2 and s.work==0 and s.door==42,"Interrupted work consumes no kit")
	s.reinforce()
	for i in 660:s.tick(1./60.)
	check(s.kits==1 and s.door==87 and helper.station==0,"Completed work consumes once and soldier returns upstairs")
	play(false)
	play(true)

func clear_sightline(target):
	var eye=game.camera.position
	for node in game.building.find_children("*","MultiMeshInstance3D",true,false):
		if not node.is_visible_in_tree():continue
		# Dummy rendering does not retain all MultiMesh transforms. Check
		# the authored instance bounds captured before renderer submission.
		if not node.has_meta("audit_bounds"):continue
		for bounds in node.get_meta("audit_bounds"):
			var box=node.global_transform*bounds
			if box.intersects_segment(eye,target)!=null:
				print("Obstruction ",node.get_path()," ",box)
				return false
	return true

func model_checks():
	var model=game.building
	var solids=preload("res://hold/solids.gd")
	var quilt=solids.shape("quilt")
	var cloth=solids.shape("linen")
	var curtain=solids.shape("curtain")
	check(quilt.get_aabb().size.y>.45 and cloth.get_aabb().size.y>.26 and curtain.get_aabb().size.z>.81,"Actual three-dimensional drape on duvet, table and curtain")
	var smooth=true
	for key in ["quilt","pillow","curtain","linen","awning","bowl","leaf"]:
		var surface=solids.shape(key).surface_get_arrays(0)
		for n in surface[Mesh.ARRAY_NORMAL]:
			if not n.is_finite() or n.length_squared()<.95:smooth=false
	check(smooth,"Custom mesh normals are finite and unit length")
	check(solids.FINISH.get_shader_uniform_list().any(func(p):return p.name=="finish"),"Shader exposes finish selector")
	check(game.guards.all(func(a):return a.find_child("HelmetRig",true,false)!=null and a.face_detail.faces.size()==2),"Head-mounted kit and near/far skin on every defender")
	check(game.clarity==1 and not root.use_taa and root.msaa_3d==Viewport.MSAA_4X,"Default crisp profile and geometry AA")
	key(KEY_G)
	check(game.clarity==2 and root.scaling_3d_scale==1.5,"Supersampling at 1280 by 800")
	key(KEY_G)
	check(game.clarity==0 and root.scaling_3d_scale==1. and root.msaa_3d==Viewport.MSAA_2X,"Lower-cost mode restores native scale")
	click(game.hud.clarity)
	check(game.clarity==1,"Quality button returns to crisp mode")
	var camera=game.camera
	var span=camera.unproject_position(Vector3(6,4,6)).x-camera.unproject_position(Vector3(-6,4,6)).x
	check(clear_sightline(Vector3(3.64,4.59,-5.426)) and clear_sightline(Vector3(5.332,4.239,-2.08)),"Kitchen and washbasin visible over cutaway")
	key(KEY_H)
	check(not game.hud.ui.visible,"Clean inspection mode")
	key(KEY_H)
	check(game.hud.ui.visible,"Restore command HUD")
	check(span>600 and span<730,"Deployment framing makes the apartment prominent")
	for i in game.ROOMS.size():
		key(KEY_C)
		var room=game.ROOMS[i][0]
		check(game.room==i and model.ceiling.is_visible_in_tree() and (room=="店门" or clear_sightline(game.center)),"Room camera and cutaway "+room)
	key(KEY_B)
	check(not model.ceiling.visible and not game.closeup and model.crosswall.visible,"Inspect mode restores the cutaway")
	for i in 3:
		key(KEY_1+i)
		key(KEY_V)
		var target=S.STATIONS[i]+Vector3.UP*1.67
		check(game.portrait and camera.is_position_in_frustum(target) and clear_sightline(target),"Clear face camera "+S.POSTS[i])
		key(KEY_TAB)
		check(game.closeup and not game.portrait and clear_sightline(game.center),"Unobstructed shoulder view "+S.POSTS[i])
		key(KEY_HOME)
		game.angle=PI
		game._update_camera()
		check(not model.crosswall.visible and not model.find_child("Gallery",true,false).is_visible_in_tree(),"Hiding support also hides wall art")
	key(KEY_1)
	key(KEY_B)

func inspect_actors():
	var studio=game.studio
	studio.set_process(false)
	root.size=Vector2i(1000,680)
	await process_frame
	await process_frame
	var panels_ok=true
	for control in studio.ui.get_children():
		panels_ok=panels_ok and Rect2(Vector2.ZERO,Vector2(root.size)).encloses(control.get_global_rect())
	check(panels_ok and studio.lens.current and not game.building.visible,"Opens in the full-size portrait viewer at minimum window size")
	var models={}
	for id in 8:
		if id!=0:click(studio.names[id])
		key(KEY_1)
		var a=studio.actor
		var enemy=id>=4
		var rig=a.skeleton
		var face=a.enemy_face if enemy else a.face_detail
		check(face!=null and studio.selected==id and face.faces.size()==2,"Facial rig "+studio.NAMES[id])
		if face==null:continue
		var head=face.faces[0]
		var far=face.faces[1]
		models[head.mesh.resource_path]=true
		var skin=head.get_active_material(0)
		check(head.mesh.surface_get_array_len(0)==17916 and head.mesh.get_surface_count()==2 and head.mesh.surface_get_array_len(1)>2000 and far.mesh.get_surface_count()==1 and head.mesh.get_blend_shape_count()==8 and far.mesh.get_blend_shape_count()==8,"Detailed near head and animated far mesh "+str(id))
		check(skin.get_shader_parameter("skin_normal")!=null and skin.get_shader_parameter("skin_specular")!=null and skin.get_shader_parameter("skin_color")!=null and head.get_active_material(1) is StandardMaterial3D,"Skin layers and separate facial hair material "+str(id))
		var first=head.get_blend_shape_value(7)
		var change=0.
		for j in 25:
			studio._process(1./30.)
			change=maxf(change,absf(first-head.get_blend_shape_value(7)))
		await process_frame
		var valid=true
		var view=studio.lens
		for eye in rig.find_children("Eye_*","MeshInstance3D",true,false):
			var at=view.unproject_position(eye.global_position)
			if not Rect2(282,125,524,390).has_point(at):valid=false
		check(valid and rig.find_children("Eye_*","MeshInstance3D",true,false).size()==2 and change>.022,"Camera tracks animated eye region "+str(id))
		var marker=studio.clock
		key(KEY_SPACE)
		studio._process(.05)
		check(not studio.playing and marker==studio.clock,"Viewer pauses independently "+str(id))
		key(KEY_SPACE)
		key(KEY_2)
		key(KEY_A)
		if not enemy:
			key(KEY_A)
			var max_slide=0.
			var max_error=0.
			var attached=true
			for j in 82:
				studio._process(1./30.)
				max_slide=maxf(max_slide,a.magazine.position.length())
				attached=attached and a.weapon.is_visible_in_tree()
				var grip=a.rifle_pose.hand_frames["L"]
				var hand=a.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(grip.bone)
				var contact=Vector3(.025,-.047,-.020).lerp(Vector3(-.01,-.096,-.024)+a.magazine.position,a.mag_weight)
				max_error=maxf(max_error,(hand*grip.center).distance_to(a.weapon.transform*contact))
			check(attached and max_slide>.14 and a.magazine.position.length()<.001 and max_error<.005,"Reload stays in the left hand "+str(id))
		else:
			studio._process(.06)
			check(a._melee_time>0 and a.model.find_child("geometry_0",true,false).mesh==face.bodies[face.id] and a.find_child("GatheredCollar",true,false)!=null,"Attack and fitted collar "+str(id))
		key(KEY_4)
		check(studio.framing==3 and studio.lens.is_position_in_frustum(studio.to_global(Vector3(0,.04,0))),"Whole figure fits portrait camera "+str(id))
		await process_frame
	check(models.size()==8,"Four squad members and four infected have distinct heads")
	key(KEY_L)
	key(KEY_R)
	key(KEY_H)
	check(studio.light_mode==1 and studio.turntable and not studio.ui.visible and game.sim.time==0 and game.sim.mode=="ready","Inspecting the cast leaves the battle untouched")
	key(KEY_H)

func run():
	rules()
	game=Scene.instantiate()
	game.review_mode=true
	root.add_child(game)
	game.set_process(false)
	await inspect_actors()
	key(KEY_P)
	await process_frame
	var h=game.hud
	var model=game.building
	check(model.frame_count==8 and model.scenery.pieces>4000 and model.upstairs.visible,"Independent 3D building, floors and eight window openings")
	check(model.find_children("*","MultiMeshInstance3D",true,false).size()>40 and model.find_children("*","Sprite3D",true,false).is_empty(),"Mesh-based environment with no billboard scenery")
	check(game.guards.size()==4 and game.guards.all(func(v):return v.skeleton.get_bone_count()>30 and v.weapon!=null),"Four rigged defenders with weapons")
	for extent in [Vector2i(1000,680),Vector2i(1280,800)]:
		root.size=extent
		await process_frame
		await process_frame
		var fits=true
		for c in [h.top,h.bottom,h.briefing]+h.pins:
			fits=fits and c.visible and Rect2(Vector2.ZERO,Vector2(extent)).encloses(c.get_global_rect())
		check(fits and not h.top.get_rect().intersects(h.briefing.get_rect()),"Core HUD within "+str(extent))
		click(h.posts[1])
		check(game.sim.focus==1 and game.sim.mode=="ready","Button selects support destination")
		click(h.pins[0])
		check(game.sim.focus==0,"Projected marker gives a command")
	model_checks()
	click(h.pause)
	check(not game.deployment_frame and game.distance>27,"Starting in deployment gives a wider lane view")
	for i in 22:game._process(.1)
	check(game.sim.mode=="running" and game.sim.time>2.1 and game.infected.size()>0 and game.infected.values()[0].skeleton!=null,"Button starts live wave with animated enemies")
	key(KEY_P)
	check(game.studio!=null and game.sim.mode=="paused","Inspecting a live match pauses it")
	key(KEY_ESCAPE)
	check(game.studio==null and game.sim.mode=="paused" and game.camera.current,"Returns to the paused encounter")
	key(KEY_2)
	var before=game.sim.time
	var loc=game.sim.team[3].point
	game._process(.1)
	check(game.sim.mode=="paused" and game.sim.focus==1 and game.sim.time==before and game.sim.team[3].point==loc,"Pause retains command without advancing combat")
	key(KEY_F)
	check(not model.upstairs.visible and game.lower and not h.pins[0].visible and model.shop_front.is_visible_in_tree() and not model.lintel.visible and model.gate.is_visible_in_tree(),"Cutaway exposes the store while retaining the gate")
	key(KEY_F)
	key(KEY_TAB)
	check(game.closeup and game.distance<4 and model.upstairs.visible,"Camera enters a physical close-up")
	key(KEY_HOME)
	key(KEY_SPACE)
	for i in 40:game._process(.1)
	check(game.sim.team[3].station==1 and game.guards[3].position.distance_to(game.sim.team[3].point)<.01,"Live actor arrives and matches simulation")
	game.sim.door=10
	game._process(.1)
	check(not model.boards[2].visible,"Damage removes physical braces")
	key(KEY_R)
	check(game.sim.repair,"R sends reinforcement to store")
	click(h.restart)
	await process_frame
	check(h.summary.visible and game.confirming,"Restart requires explicit choice")
	key(KEY_ESCAPE)
	check(not game.confirming and game.sim.mode=="running","Cancelled restart preserves current action")
	game.reset()
	check(game.sim.door==100 and game.sim.mode=="ready" and game.infected.is_empty() and game.sim.time==0,"Restart restores deployment")
	check(game.review_mode and not game.audio.enabled and game.audio.played_count==0,"Review mode stays silent")
	game.queue_free()
	await process_frame
	print("HOLD3D: ",checks," checks, ",failures," failures")
	quit(int(failures>0))
