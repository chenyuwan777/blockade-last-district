extends "res://hold/game.gd"
const Night=preload("res://hold/night/watch.gd")
const Hero=preload("res://hold/night/rifleman.gd")
const Weather=preload("res://hold/night/weather.gd")
const Evidence=preload("res://hold/night/evidence.gd")
const Screen=preload("res://hold/night/screen.gd")
# Include the projecting handle and the near side of the installed timber.
const SASH_BOUNDS=AABB(Vector3(Night.Pane.CASING.position.x,Night.Pane.H+Night.Pane.CASING.position.y,Night.Pane.Z-.134),Vector3(Night.Pane.CASING.size.x,Night.Pane.CASING.size.y,.19))
# Shutter, outer planks and the full travel of the captive beam.
const GATE_BOUNDS=AABB(Vector3(-1.02,0.,Night.GATE-.308),Vector3(2.04,2.47,.53))
const Solo=preload("res://sentinel/solo.tscn")
var weather
var effects
var care
var shot_fx
var blood_mode=2
var following=false
var hands_view=false
var gear_view=false
var foot_view=false
var street_view=false
var street_return={}
var gate_framing=0.
var aftermath=false
var drill=false
var pointer=preload("res://hold/night/command_pointer.gd").new()
var has_selection=true
var preview_slot=-1
var preview=-1
var preview_line
var log_view=false
var pending_switch=false
var inspection


func _init():sim=make_sim()

func make_interface():return Screen.new()
func make_guard(_i):return Hero.new()
func contact_garment(index):return sim.rain.gear[index]
func make_sim():
	var watch=Night.new()
	watch.setup_drill(drill)
	return watch
func open_scene():
	weather=Weather.new()
	building.add_child(weather)
	weather.setup(building)
	set_clarity(2)
	_bind()
	get_window().title="封锁线 · 滨河公寓    /    第一晚"
	print("FIRST NIGHT READY | guards=",guards.size()," | rest=",guards.map(func(actor):return actor.rest_error)," | lights=",weather.practicals.size())

func _bind():
	if care!=null:care.free()
	care=preload("res://hold/night/aid_view.gd").new()
	add_child(care)
	if shot_fx!=null:shot_fx.free()
	shot_fx=preload("res://hold/night/shot_effects.gd").new()
	add_child(shot_fx)
	shot_fx.setup(building,sim,blood_mode)
	for actor in guards:actor.shot_fx=shot_fx
	if effects!=null:effects.free()
	effects=Evidence.new()
	building.add_child(effects)
	effects.setup(building,sim)
	weather.set_power(sim.power)
	weather.bind_pane(sim.pane)
	weather.ingress.attach_sash(effects.sash)
	weather.ingress.sync(sim.rain,lower)
	weather.water_revision=-1
	weather.sync_water(sim.tracks)
	for guard in guards:
		guard.construction=preload("res://hold/night/gate_hands.gd").new(sim.brace,sim.panel)
		guard.bind_lighting(weather)
		guard.tracking.scene=weakref(self)
		sim.rain.gear.append(preload("res://hold/night/rainwear.gd").new(guard))
	_refresh()
	_visibility()

func reset():
	pointer.cancel(self)
	pointer.peek=false
	pointer.last_pinch=-1000
	pointer.saved.clear()
	pointer.floors.clear()
	has_selection=true
	hud.relief.close()
	hud.extra.hide()
	hud.names.hide()
	hud.ui.show()
	if pending_switch:drill=not drill
	pending_switch=false
	aftermath=false
	following=false
	preview_post(-1)
	if effects!=null:
		effects.free()
		effects=null
	super.reset()
	_bind()

func abort_reset():
	pending_switch=false
	super.abort_reset()

func switch_drill():
	pending_switch=true
	if sim.mode=="ready" or sim.finished():reset()
	else:confirm_reset()

func lock_camera():return sim.finished() and not aftermath

func examine():
	aftermath=true
	hud.summary.hide()
	hud.refresh()
	window_view()

func study():
	if inspection!=null:
		inspection.queue_free()
		inspection=null
		show()
		hud.show()
		camera.current=true
		set_clarity(clarity)
		get_window().title="封锁线 · 滨河公寓    /    第一晚"
		_refresh()
		return
	if confirming:return
	if sim.mode=="running":toggle()
	orbiting=false
	panning=false
	hide()
	hud.hide()
	inspection=Solo.instantiate()
	inspection.review_mode=review_mode
	inspection.position=Vector3(0,112,0)
	get_parent().add_child(inspection)
	inspection.ui.button(inspection.ui.top,KEY_ESCAPE,"返回防守")
	var back=inspection.ui.btn[KEY_ESCAPE]
	back.pressed.connect(study)
	inspection.ui.refresh()
	inspection.ui.place()

func original():
	if review_mode:return
	get_tree().change_scene_to_file("res://hold.tscn")

func _exit_tree():
	if is_instance_valid(inspection):inspection.queue_free()
	super._exit_tree()

func _input(e):
	# The result owns the viewport until the player explicitly inspects
	# the scene. A held drag or a key release cannot reach the next round.
	if lock_camera() and hud!=null:
		if e is InputEventMouse and not hud.summary.get_global_rect().has_point(e.position):
			get_viewport().set_input_as_handled()
		return
	if hud!=null and hud.relief.input(self,e):
		get_viewport().set_input_as_handled()
		return
	if inspection!=null:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_P,KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			study()
		return
	if e is InputEventMouseButton and not e.pressed:pointer.release(self,e)
	elif e is InputEventMouseMotion and pointer.button!=0:
		pointer.handle(self,e)
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.keycode==KEY_O and not e.pressed and pointer.peek:
		pointer.peek=false
		exit_camera()

func _notification(what):
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready():
		hud.relief.close()
		pointer.cancel(self)
		if pointer.peek:exit_camera()

func back(keyboard):
	if confirming:abort_reset()
	elif hud.close_menu():return
	elif not hud.ui.visible:hud.ui.show()
	elif preview>=0:pointer.cancel(self)
	elif street_view:outside()
	elif aftermath:
		aftermath=false
		home()
	elif not pointer.saved.is_empty():exit_camera()
	elif closeup:building_view()
	elif has_selection:
		has_selection=false
		_refresh()
	elif keyboard:hud.menu()

func exit_camera():
	pointer.peek=false
	if pointer.saved.is_empty():return
	var saved=pointer.saved
	pointer.saved={}
	pointer.restore(self,saved)

func take_camera():
	deployment_frame=false
	if following:
		following=false
		portrait=false
		hands_view=false
		gear_view=false
		foot_view=false

func pan(delta):
	if delta.length_squared()<1.:return
	take_camera()
	super.pan(delta)

func zoom(factor,point):
	if is_equal_approx(factor,1.):return
	deployment_frame=false
	var ray=camera.project_ray_normal(point)
	var origin=camera.position
	var y=0. if lower else S.H
	var start=Plane(Vector3.UP,y).intersects_ray(origin,ray)
	if not lower:
		for j in S.STEPS:
			var q=Plane(Vector3.UP,(j+1)*S.H/S.STEPS).intersects_ray(origin,ray)
			if q!=null and Night.Tracks.Ground.on_flight(q) and Night.Tracks.Ground.stair(q)==j+1:
				start=q
				break
		var sill=Plane(Vector3.UP,S.H+.766).intersects_ray(origin,ray)
		if sill!=null and absf(sill.z-6.)<.26 and sill.x>S.SOUTH_OPEN.x and sill.x<S.SOUTH_OPEN.y:start=sill
	var old=distance
	distance=clampf(distance*factor,_minimum_distance(),48.)
	if old==distance:return
	if start!=null and not following and origin.distance_to(start)<72.:
		center=start+(center-start)*distance/old
	_update_camera()

func building_view():
	pointer.saved={}
	super.building_view()

func home():
	pointer.saved={}
	super.home()

func change_floor():
	pointer.floors[lower]=pointer.capture(self)
	pointer.saved={}
	if pointer.floors.has(not lower):pointer.restore(self,pointer.floors[not lower])
	elif not lower:
		_clear_view()
		lower=true
		# Keep the real doorway above the order strip at minimum height.
		_frame(Vector3(0,.46,3.92),-.28,.988,23.8)
	else:building_view()

func edit_order(command):
	if not has_selection or confirming or sim.finished():return
	var before=sim.edits.capture(sim)
	command.call()
	sim.edits.record(sim,before)
	preview_post(-1)
	_refresh()

func revise(redo=false):
	if confirming:return
	if sim.edits.change(sim,redo):
		preview_post(-1)
		_refresh()

func halt():edit_order(sim.halt.bind(sim.selected))

func reinforce():edit_order(sim.reinforce)
func sector():edit_order(sim.choose_sector.bind(sim.selected))


func _unhandled_input(e):
	if lock_camera():return
	if hud.relief.input(self,e):return
	if inspection!=null:return
	if confirming:
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:abort_reset()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.shift_pressed and e.keycode==KEY_7:
			outside()
			return
		if e.shift_pressed and e.keycode in [KEY_5,KEY_6]:
			impact_view(e.keycode==KEY_6)
			return
		match e.keycode:
			KEY_F1,KEY_F2,KEY_F3,KEY_F4:select(e.keycode-KEY_F1)
			KEY_4:order(3)
			KEY_5:
				if e.alt_pressed:table_view()
				else:window_view()
			KEY_6:landing_view()
			KEY_U:boot_view()
			KEY_Q,KEY_E:pointer.rotate(self,Vector2((1 if e.keycode==KEY_Q else -1)*PI/(12.*pointer.sensitivity.x),0.))
			KEY_O:
				if not following:
					follow()
					pointer.peek=true
			KEY_BACKSPACE:halt()
			KEY_7:door_view()
			KEY_8:hand_view()
			KEY_9:equipment_view()
			KEY_T:panel()
			KEY_Y:call_medic()
			KEY_I:sector()
			KEY_X:strike(0)
			KEY_J,KEY_K:
				if drill:sim.practice_stairs(e.keycode==KEY_K)
			KEY_L:lights()
			KEY_M:switch_drill()
			KEY_Z:
				if e.ctrl_pressed or e.meta_pressed:revise(e.shift_pressed)
				else:cycle_gait(e.shift_pressed)
			KEY_V:face_view()
			KEY_P:study()
			KEY_H:
				preview_post(-1)
				hud.ui.visible=not hud.ui.visible
			KEY_ESCAPE:back(true)
			_:super._unhandled_input(e)
		return
	if not confirming and not lock_camera():pointer.handle(self,e)

func _clear_view():
	street_view=false
	street_return={}
	following=false
	hands_view=false
	gear_view=false
	for actor in guards:actor.sleeve_camera=null
	foot_view=false
	gate_framing=0.
	super._clear_view()

func select(index):
	hud.relief.close()
	if confirming:return
	preview_post(-1)
	var again=has_selection and index==sim.selected
	has_selection=true
	hud.names.hide()
	sim.selected=index
	var man=sim.team[index]
	if man.slot>=0 and man.goal<3:sim.focus=man.goal
	if again:
		_refresh()
		return
	if following and portrait:
		_clear_view()
		face_view()
	elif following and hands_view:
		_clear_view()
		hand_view()
	elif following and foot_view:
		_clear_view()
		foot_camera()
	elif following and gear_view:
		_clear_view()
		equipment_view()
	elif following:_shoulder()
	sim.notify(man.name+" · "+man.task+"   "+str(int(man.hp))+"%   "+str(man.ammo)+" 发",2.)
	_refresh()

func remember_view():
	if pointer.saved.is_empty():pointer.saved=pointer.capture(self)

func follow():
	if following:
		exit_camera()
		return
	if not has_selection:return
	remember_view()
	_shoulder()

func _shoulder():
	_clear_view()
	following=true
	closeup=true
	var man=sim.team[sim.selected]
	lower=man.point.y<S.H-.1
	_frame(man.point+Vector3.UP*1.02,man.heading+PI+.43,.33,3.12,49.)

func _minimum_pitch():
	if hands_view:return -.48
	return -.58 if portrait else super._minimum_pitch()

func _minimum_distance():
	return .46 if hands_view or gear_view or foot_view else super._minimum_distance()

func _hand_point(actor):
	if attending():return care.focus
	if actor.construction!=null and actor.construction.working:
		var state=actor.construction
		var point=state.brace.support(-state.brace.side)
		# Bias toward the working fingertip without losing the supporting hand.
		var pin=state.brace.pin(state.brace.side)
		return point.lerp(state.brace.support(state.brace.side).lerp(pin,state.reaching),.54)
	var rig=actor.skeleton
	var knuckle=rig.get_bone_global_pose(rig.find_bone("middle_01_l")).origin
	var point=rig.to_global(knuckle)
	if not actor.weapon.visible:return point
	return point.lerp(actor.magazine.to_global(Vector3(-.011,-.085,0.)),.42)

func _window_job():
	var man=sim.team[sim.selected]
	return man.job=="panel" and man.point.distance_to(Night.DEST[1][0])<.2

func attending():
	return care!=null and care.working and sim.selected in [care.patient,3]

func care_yaw():
	return atan2(care.approach.x,care.approach.z)+1.03

func hand_view():
	if confirming or lock_camera():return
	if hands_view:
		exit_camera()
		return
	remember_view()
	_clear_view()
	var actor=guards[sim.selected]
	closeup=true
	hands_view=true
	following=true
	lower=sim.team[sim.selected].point.y<S.H-.1
	if attending():
		_frame(care.focus,care_yaw(),.31,.78,40.)
	elif actor.construction.working or _window_job():
		gate_framing=1.
		var yaw=2.04 if _window_job() else -actor.construction.brace.side*2.23
		_frame(_hand_point(actor),yaw,-.31,.915,44.)
	else:_frame(_hand_point(actor),2.04 if actor.at_board else actor.rotation.y-.91,-.08,.61,34.)

func _gear_angle(frame:Transform3D):
	var normal=frame.basis.z
	return atan2(normal.x,normal.z)+.32

func gear_actor():
	return guards[3] if attending() else guards[sim.selected]

func equipment_view():
	if confirming or lock_camera():return
	if gear_view:
		exit_camera()
		return
	remember_view()
	_clear_view()
	gear_view=true
	closeup=true
	following=true
	lower=sim.team[sim.selected].point.y<S.H-.1
	var actor=gear_actor()
	# Choose a mount only on a cut. Follow it through the turn even if
	# the last damp patch dries or the gunner changes posts.
	if actor.identity==1 and sim.rain.gear.size()>1:
		actor.sleeve_camera=sim.rain.gear[1].cloth.focus()
	var frame=actor.equipment_pose()
	if actor.sleeve_camera!=null:_frame(frame.origin,_gear_angle(frame),.34,.68,39.)
	else:_frame(frame.origin,_gear_angle(frame),.265,.79,38.)

func _portrait_angles(actor):
	# The pistol reload clip turns the skull well away from the body.
	# Keep a slight three-quarter view, with some room for the head to move.
	var forward=actor._head_transform().basis.z.normalized()
	var yaw=atan2(forward.x,forward.z)
	return Vector2(lerp_angle(actor.rotation.y,yaw,.78)+.21,asin(forward.y)*.79+.035)

func face_view():
	if portrait:
		exit_camera()
		return
	remember_view()
	_clear_view()
	var man=sim.team[sim.selected]
	closeup=true
	portrait=true
	lower=man.point.y<S.H-.1
	following=true
	var actor=guards[sim.selected]
	var angles=_portrait_angles(actor)
	_frame(actor.eye_position()+Vector3.DOWN*.014,angles.x,angles.y,.87,30.)

# Reverse angles, clear of the south sill and the upper landing. Locked
# to the building, not the target, so adjacent reactions remain comparable.
func impact_view(stairs):
	_clear_view()
	closeup=true
	lower=false
	if stairs:_frame(Vector3(.85,3.415,-.29),-.30,.774,3.76,78.)
	else:_frame(Vector3(4.12,.81,10.91),-.69,.23,4.75,53.)

func table_view():
	_clear_view()
	closeup=true
	lower=false
	_frame(Vector3(4.02,S.H+.962,3.446),-2.76,.334,2.91,58.)

func window_view():
	_clear_view()
	closeup=true
	lower=false
	# Keep the aperture, sill and wet boards in the same projection before
	# the breach, while mounting timber and after closing the latch.
	_frame(Vector3(4.105,S.H+.966,5.314),2.45,.267,2.31,57.)

func _foot_point(man):
	var a=man.feet.boots[0].frame.origin
	var b=man.feet.boots[1].frame.origin
	return a.lerp(b,.5).lerp(man.point,.38)+Vector3.UP*.196

func foot_camera():
	remember_view()
	_clear_view()
	var man=sim.team[sim.selected]
	following=true
	foot_view=true
	closeup=true
	lower=man.point.y<S.H-.1
	_frame(_foot_point(man),1.26,.326,1.51,51.)

func boot_view():
	if foot_view:exit_camera()
	else:foot_camera()

func landing_view():
	if confirming or lock_camera():return
	_clear_view()
	closeup=true
	lower=false
	_frame(Vector3(.45,S.H-.097,-2.602),-2.82,.572,3.3,53.)

func outside():
	if confirming or lock_camera():return
	hud.extra.hide()
	if street_view:
		var view=street_return
		pointer.restore(self,view)
		return
	var prior=pointer.capture(self)
	_clear_view()
	street_view=true
	street_return=prior
	closeup=true
	lower=false
	# Stay on the street side of the jamb. Look across the attacking palm
	# and down just enough to retain the front boot above the order strip.
	_frame(Vector3(0,.856,7.998),1.13,.149,2.47,54.)

func _press_gate():
	super._press_gate()
	if shot_fx==null:return
	for h in sim.facade.loads:
		if h.tick!=sim.facade.tick:continue
		for k in 5:
			var v=Vector3(cos(h.id+k*2.4)*.36,.15-.085*k,.115+.04*k)
			var tone=Color(.57,.408,.226,.51) if h.board>=0 else Color(.52,.57,.51,.37)
			shot_fx.puff(h.point+Vector3.BACK*.018,v,tone,.177+.021*k,.024+.008*k,false)

func door_view():
	_clear_view()
	closeup=true
	lower=true
	if sim.door_worker>=0:
		var side=-1. if sim.team[sim.door_worker].slot==0 else 1.
		_frame(Vector3(0,1.22,7.29),-side*2.87,.075,2.46,48.)
	else:_frame(Vector3(0,.816,6.82),-2.81,.392,3.46,54.)

func order(post,slot=-1):
	if not has_selection or confirming or sim.finished():return
	hud.relief.close()
	var target=sim.free_slot(sim.selected,post) if slot<0 else slot
	var full=slot<0 and sim.team[sim.selected].station==post and sim.relief.occupant(sim,post,0)>=0 and sim.relief.occupant(sim,post,1)>=0
	if full or not sim.seat_open(sim.selected,post,target):
		hud.relief.show_at(self,post,slot)
		return
	edit_order(sim.assign.bind(sim.selected,post,"",slot))

func call_medic():edit_order(sim.aid.request.bind(sim,sim.selected))

func panel():edit_order(sim.assign.bind(sim.selected,1,"panel"))

func lights():
	if confirming:return
	sim.power=not sim.power
	weather.set_power(sim.power)
	sim.notify("室内电源接通" if sim.power else "停电 · 楼梯应急灯仍在工作")
	_refresh()

func cycle_gait(reverse=false):
	if not has_selection or confirming or sim.finished():return
	var before=sim.edits.capture(sim)
	var list=["rush","walk","crouch"]
	sim.gait="back" if reverse and sim.gait!="back" else list[(list.find(sim.gait)+1)%list.size()]
	sim.edits.record(sim,before)
	if preview>=0:preview_post(preview,preview_slot,true)
	_refresh()

func strike(which):
	if not drill or sim.mode!="running" or confirming:return
	var pos=[Night.Pane.AIM if sim.pane.phase<2 else Vector2(5.08,2.14),Vector2(3.67,1.19),Night.Pane.AIM][which]
	sim.impact(pos,"manual_"+str(sim.pane.events.size())+"_"+str(sim.time))
	effects.sync()
	_refresh()

func pick(at):
	if not confirming:pointer.commit(self,pointer.target(self,at),at)

func preview_post(post,requested=-1,force=false):
	if not force and post==preview and requested==preview_slot:return
	preview_slot=requested
	if preview_line!=null:
		preview_line.free()
		preview_line=null
	preview=post
	if post<0 or sim.finished() or not has_selection:return
	var slot=sim.free_slot(sim.selected,post) if requested<0 else requested
	if not sim.seat_open(sim.selected,post,slot):return
	var line=Night.route_for(post,slot)
	var man=sim.team[sim.selected]
	var path=sim.plan(man,line)
	preview_line=preload("res://hold/solids.gd").new()
	add_child(preview_line)
	var side=1.
	for j in range(1,path.points.size()):
		var a=path.points[j-1]
		var b=path.points[j]
		var forward=a.direction_to(b)
		if forward.length_squared()<.01:continue
		var right=Vector3.UP.cross(forward).normalized()
		var count=maxi(1,ceili(a.distance_to(b)/.53))
		for k in count:
			var pos=a.lerp(b,(k+.64)/count)+right*.076*side
			side=-side
			if lower!=(pos.y<S.H*.5):continue
			pos.y=Night.Tracks.surface(pos)[1]+.027
			var toe=Vector3(forward.x,0.,forward.z).normalized()
			var last=pos-right*.048-toe*.109
			for v in [Vector2(-.056,.063),Vector2(-.03,.118),Vector2(.032,.118),Vector2(.056,.063),Vector2(.048,-.109),Vector2(-.048,-.109)]:
				var next=pos+right*v.x+toe*v.y
				preview_line.rod(last,next,.009,"c6d4ce")
				last=next
	if post<2 and not lower:
		var start=Night.DEST[post][slot]+Vector3.UP*1.44
		for i in 7:
			var end=Vector3(-10.55,1.12,-2.+2.1*i) if post==0 else Vector3(-1.+2.54*i,1.12,10.75)
			var pref=sim.team[sim.selected].sector
			var accent=post==1 and pref!=0 and ((end.x<=Night.STREET_SPLIT)==(pref==1))
			var origin={"point":Night.DEST[post][slot],"station":post,"hp":100.}
			if S.visible_from(origin,{"point":end-Vector3.UP*1.12,"stage":"street","hp":100.}) and (post==0 or sim.pane.ray(start,end)=="open"):
				for j in 3:
					var p=start.lerp(end,(j+2)*.16)
					preview_line.ball(p.x,p.y,p.z,.062 if accent else .049,.044,.049,"ffe085" if accent else "998f72" if post==1 and pref!=0 else "d2af6d")
	preview_line.finish()

func _opponent(m):
	var actor=super._opponent(m)
	actor.room_light=weather
	return actor

func _step_infected(dt):
	if weather!=null:weather.decay(dt)
	if shot_fx!=null:shot_fx.tick(dt)
	for guard in guards:
		# A rain snapshot can only replace a display sync in its own tick.
		# The new fixed tick must still advance, even with six ticks per view.
		guard.posed_in_rain=false
		guard.response(sim.time)
	super._step_infected(dt)
	# Contact, medicine and relief can already have posed these bodies.
	# The cloth sweep still needs the matrices, but not another animation tick.
	for receiver in sim.rain.gear:
		receiver.preposed=contact_times.get(receiver.id,-1.)==sim.time
	if sim.pane.stair.event.is_empty():
		for m in sim.hostiles:
			if m.stage=="stairs" and infected.has(m.id):sim.pane.stair.inspect(m,infected[m.id].contact_surface,sim.time)
	if care!=null:care.step(sim,guards,lower)

func _on_contact(shot,man,victim):
	# Resolve the actual skinned point once before seating the receiver.
	shot.recoil_played=true
	_opponent(victim).shot_fx=shot_fx
	super._on_contact(shot,man,victim)

func _seat_shot(shot,man):
	var shooter=guards[man.id]
	shooter.tracking.point=shot.to
	if contact_times.get(man.id,-1.)!=sim.time:
		shooter.pose(man,Step)
		contact_times[man.id]=sim.time
		sim.rain.gear[man.id].preposed=true
	shooter.align_bore(shot.to)
	shooter.tracking.point=null
	shooter.discharge(shot,man)
	if weather!=null:weather.pulse(shot.muzzle)

func _combat_step():
	super._combat_step()
	# The next shot reads the preceding skeleton, not the last display frame.
	# Consume a rain pose here too, before the next substep. _sync reuses it.
	_pose_guards(Step,false,true)
	if sim.finished():
		pointer.cancel(self)
		pointer.peek=false
		hud.names.hide()
		hud.extra.hide()
		hud.relief.close()

func _sync(dt):
	if weather!=null:
		weather.sync_pane()
		weather.sync_water(sim.tracks)
	super._sync(dt)
	if shot_fx!=null:
		shot_fx.sync(lower)
		if sim.mode=="running" or (sim.finished() and guards.any(func(a):return a.shown_id!=a.shot_id)):
			var lit=0
			for j in guards.size():
				var actor=guards[(sim.selected+j)%guards.size()]
				if actor.show_pulse(lit<2):lit+=1
	if effects!=null:effects.sync()
	if weather!=null:weather.ingress.sync(sim.rain,lower)
	for receiver in sim.rain.gear:receiver.sync()
	for i in guards.size():
		var contact=sim.tracks.actors.get(i)
		if contact==null:continue
		for side in 2:
			var tread=guards[i].outfit.treads[side]
			tread.set_shader_parameter("sole_water",contact.water[side])
			if contact.water[side]>0.:tread.set_shader_parameter("bars",contact.lugs[side])
	if following:
		var man=sim.team[sim.selected]
		lower=man.point.y<S.H-.1
		if hands_view:
			# Track the live wrist and magazine from the finger side. Never
			# scrub an animation or advance the shot clock to stage a view.
			if sim.mode=="running":
				var actor=guards[sim.selected]
				var blend=1.-exp(-dt*22.)
				center=center.lerp(_hand_point(actor),blend)
				var work=actor.construction.working or actor.construction.approaching
				var yaw=2.04 if actor.construction.paneling else -actor.construction.brace.side*2.23
				angle=lerp_angle(angle,care_yaw() if attending() else 2.04 if actor.at_board else (yaw if work else actor.rotation.y-.91),blend)
				# Only add the change in framing so a player's wheel zoom persists.
				var next=move_toward(gate_framing,1. if work else 0.,dt*4.5)
				var shift=next-gate_framing
				distance+=.305*shift
				pitch-=.23*shift
				camera.fov+=10.*shift
				gate_framing=next
		elif foot_view:
			if sim.mode=="running":
				center=center.lerp(_foot_point(man),1.-exp(-dt*28.))
		elif gear_view:
			if sim.mode=="running":
				var frame=gear_actor().equipment_pose()
				var blend=1.-exp(-dt*23.)
				center=center.lerp(frame.origin,blend)
				angle=lerp_angle(angle,_gear_angle(frame),blend)
		elif portrait:
			# Dampen head bob without moving the character or the viewing rig
			# during a pause. Follow the actual eyes even on the stairs.
			var weight=1.-exp(-dt*14.) if sim.mode=="running" else 0.
			center=center.lerp(guards[sim.selected].eye_position()+Vector3.DOWN*.014,weight)
			var angles=_portrait_angles(guards[sim.selected])
			angle=lerp_angle(angle,angles.x,weight)
			pitch=lerpf(pitch,angles.y,weight)
		else:
			center=man.point+Vector3.UP*1.02
		# Following moves only the camera. Use the regular HUD refresh in
		# game._process instead of laying out every control on every frame.
		_update_camera(false)

func _visibility():
	super._visibility()
	# A portrait can be taken from outside the right sash. Cut away only
	# intervening geometry in this camera, leaving light and LOS intact.
	var detail=portrait or hands_view or gear_view or foot_view
	var through_window=detail and camera.position.z>Night.Pane.Z-.134 and SASH_BOUNDS.grow(.092).intersects_segment(center,camera.position)!=null
	camera.set_cull_mask_value(Evidence.SASH_LAYER,not through_window)
	# When filming from inside, keep the actual latch and timber visible.
	# Only cut the doorway when it is between the subject and a camera outside.
	var through_gate=detail and camera.position.z>Night.GATE-.12 and GATE_BOUNDS.intersects_segment(center,camera.position)!=null
	camera.set_cull_mask_value(Evidence.GATE_LAYER,not through_gate)
	# Hide only the screen-side balustrade intersecting the boot camera.
	for i in 2:
		var near_rail=false
		if foot_view:
			var axis=[-.119,1.63][i]
			var delta=camera.position-center
			if absf(delta.x)>.0001:
				var f=(axis-center.x)/delta.x
				var p=center+delta*f
				var base=(S.LOWER-p.z)*S.H/S.RUN
				near_rail=f>0. and f<1. and p.z>S.UPPER-.14 and p.z<S.LOWER+.14 and p.y>=base-.2 and p.y<base+1.09
		camera.set_cull_mask_value(Evidence.RAIL_LAYER+i,not near_rail)
	for actor in guards:actor.detail.sync(camera)
	for actor in infected.values():
		if actor.enemy_face!=null:actor.enemy_face.detail(actor,camera)
	for item in fallen:
		if item.node.enemy_face!=null:item.node.enemy_face.detail(item.node,camera)
	for i in guards.size():guards[i].marker.visible=has_selection and i==sim.selected and not closeup and sim.team[i].hp>0
	if care!=null:
		for item in care.packets:item.visible=not lower or item.position.y<S.H
	if weather!=null and weather.ingress.source!=null:weather.ingress.sync(sim.rain,lower)
	if effects!=null and effects.lower!=lower:
		effects.lower=lower
		effects.last_tick=-1
		effects.sync()

func _process(dt):
	if inspection!=null:return
	super._process(dt)
