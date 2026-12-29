extends Node3D

const Apartment = preload("res://apartment.gd")
const Actor = preload("res://family_actor.gd")
const Interface = preload("res://hud.gd")
const Sound = preload("res://sound.gd")
const Courtyard = preload("res://courtyard.gd")
const Keepsakes = preload("res://memory_objects.gd")
const PHONE_SPOT := Vector2(1.99,-0.26)
const DESK := Vector2(-5.0, -1.85)
const TABLE := Vector2(2.45,0.2)
const SHOES := Vector2(5.1,1.8)
const EXIT := Vector2(6.0,3.4)
const MOM_SPOT := Vector2(4.05,-1.22)
const START := Vector2(-4.85,0.78)
const YARD := Vector3(38,0,0)
const WALK_SPEED := 2.40
const SOFT_SPEED := 1.32

var house
var keepsakes
var memories := preload("res://household_memory.gd").new()
var phone_carried := false
var phone_request := false
var reach_amount := 0.0
var contact_time := 0.0
var hand_checked_by := ""
var personal_space := 0.0
var witness_speaker := "dad"
var voice_enabled := false
var conflict_demo := false
var replay_phone_done := false
var replay_spoke_dad := false
var scene_paths := {}
var scene_positions := {}
var shot_phase := 0
var kid
var mom
var dad
var hud
var audio
var yard
var lens := preload("res://trailing_camera.gd").new()
var state := "title"
var dialogue_id := ""
var answers: Array = []
var ending_kind := ""
var time := 0.0
var clock := 0.0
var elapsed_state := 0.0
var player := START
var facing := Vector2(0,-1)
var father := Vector2(0,-1.1)
var father_facing := Vector2(0,-1)
var mother := Vector2(4,-2.5)
var mother_facing := Vector2(0,-1)
var watching := false
var camera_taken := false
var quiet_phone := true
var phone_broken := false
var seated_warning := false
var told_dad := false
var promised_table := false
var set_table := false
var shoes_on := false
var retry_shoes := false
var shoe_time := 0.0
var risk := 0.0
var grace := 0.0
var step_clock := 0.0
var cue_text := ""
var cue_time := 0.0
var active_item := ""
var demo := false
var demo_path: Array[Vector2] = []
var demo_target := Vector2.INF
var demo_wait := 0.0
var demo_start_from_cli := false
var motion := 0.0
var sneak := false
var paused_mode := "play"
var flash := ColorRect.new()
var flash_amount := 0.0
var flash_host := CanvasLayer.new()

func _ready() -> void:
	house = Apartment.new()
	add_child(house)
	keepsakes=Keepsakes.new()
	house.add_child(keepsakes)
	audio = Sound.new()
	add_child(audio)
	yard = Courtyard.new()
	yard.position=YARD
	add_child(yard)
	yard.hide()
	kid = spawn("kid")
	mom = spawn("mom")
	dad = spawn("dad")
	add_child(lens)
	lens.current=true
	lens.fov=71
	hud=Interface.new()
	add_child(hud)
	hud.chosen.connect(on_choice)
	flash_host.layer=24
	add_child(flash_host)
	flash_host.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	flash.color=Color(1.0,0.94,0.80,0)
	flash.hide()
	reset_run()
	show_title()
	for arg in OS.get_cmdline_user_args():
		if arg in ["--preview","--memory-demo"]: demo_start_from_cli=true
		if arg=="--memory-demo": conflict_demo=true

func spawn(role: String):
	var actor=Actor.new()
	actor.configure(role)
	add_child(actor)
	return actor

func reset_run() -> void:
	player=START
	facing=Vector2(0,-1)
	lens.yaw=0.0
	lens.pitch=deg_to_rad(-7.0)
	clock=0.0
	camera_taken=false
	quiet_phone=true
	phone_carried=false
	phone_request=false
	reach_amount=0
	kid.set_reach_target(Keepsakes.PHONE,0.0)
	lens.hand_focus=0.0
	contact_time=0
	personal_space=0
	hand_checked_by=""
	replay_phone_done=false
	replay_spoke_dad=false
	scene_paths.clear()
	scene_positions.clear()
	shot_phase=0
	memories.reset()
	keepsakes.set_phone(false,false)
	phone_broken=false
	seated_warning=false
	told_dad=false
	promised_table=false
	set_table=false
	shoes_on=false
	retry_shoes=false
	shoe_time=0.0
	risk=0.0
	grace=0.0
	motion=0.0
	sneak=false
	cue_time=0.0
	flash.hide()
	flash_amount=0.0
	demo_path.clear()
	demo_target=Vector2.INF
	house.show()
	yard.hide()
	kid.show()
	mom.show()
	dad.show()
	audio.house_active(true)
	house.set_camera_taken(false)
	house.set_shoes_on(false)
	house.set_table_ready(false)
	kid.set_camera_carried(false)
	kid.set_shoes_worn(false)
	update_adults(0)
	sync_actors()

func show_title() -> void:
	if voice_enabled: audio.stop_speech()
	demo=false
	reset_run()
	state="title"
	lens.yaw=1.67
	facing=lens.forward_xz()
	set_mouse_capture(false)
	elapsed_state=0
	hud.show_title()
	update_camera(1.0,true)

func start_run(watch_demo: bool, play_conflict:=false) -> void:
	reset_run()
	demo=watch_demo
	conflict_demo=play_conflict
	set_mouse_capture(not demo)
	state="play"
	elapsed_state=0.0
	demo_wait=0.65
	hud.show_play()
	cue("楼下的小满喊：「我明天就搬家啦，别忘了相机！」",5.3)
	update_play_hud()
	update_camera(1.0,true)
	announce("开始晚饭前的合照")

func set_mouse_capture(enabled: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and state=="play" and not demo and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		lens.rotate_mouse(event.screen_relative)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(hud) and state=="play" and not demo:
		open_pause()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key=event.keycode
	if key==KEY_F2 and audio.has_method("set_voice_enabled"):
		voice_enabled=audio.set_voice_enabled(not voice_enabled)
		cue("中文对白朗读已开启。" if voice_enabled else "字幕模式。",2)
		get_viewport().set_input_as_handled()
		return
	match state:
		"title":
			if key in [KEY_ENTER,KEY_SPACE,KEY_E]: start_run(false)
		"talk","pause":
			if key>=KEY_1 and key<=KEY_3 and key-KEY_1<answers.size():
				on_choice(answers[key-KEY_1]["id"])
			elif key==KEY_ESCAPE and state=="pause":
				on_choice("resume")
		"play","yard":
			if key==KEY_ESCAPE:
				if demo: show_title()
				else: open_pause()
			elif not demo and key in [KEY_E,KEY_SPACE]: interact()
		"conflict":
			if key in [KEY_ESCAPE,KEY_E,KEY_SPACE,KEY_ENTER]: finish_conflict()
		"end":
			if key in [KEY_E,KEY_ENTER,KEY_SPACE]: on_choice("continue")
			elif key==KEY_ESCAPE: show_title()
	if demo and state=="talk" and key==KEY_ESCAPE: show_title()
	get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	var delta:=minf(dt,0.09)
	time+=delta
	elapsed_state+=delta
	if state=="title" and demo_start_from_cli and elapsed_state>1:
		demo_start_from_cli=false
		start_run(true,conflict_demo)
	if state=="play":
		clock+=delta
		grace=maxf(0,grace-delta)
		cue_time=maxf(0,cue_time-delta)
		demo_wait=maxf(0,demo_wait-delta)
		update_adults(delta)
		play_frame(delta)
	elif state=="title":
		clock+=delta*0.45
		update_adults(delta)
	elif state=="talk":
		var subject:=player
		if dialogue_id=="mom": subject=mother
		elif dialogue_id in ["dad","dad_calm","phone_warn","match"]: subject=father
		if not witness_speaker.is_empty() and dialogue_id in ["phone_reach","door_before","door_check","dinner","permission"]:
			subject=mother if witness_speaker=="mom" else father
		var phone_pause:=dialogue_id=="phone_reach" and elapsed_state<0.90
		if dialogue_id=="phone_reach" and not phone_pause:
			reach_amount=move_toward(reach_amount,0.0,delta*2.7)
			kid.set_reach_target(Keepsakes.PHONE,reach_amount)
		if subject!=player and not phone_pause and clear_view(Vector3(player.x,1.20,player.y),Vector3(subject.x,1.45,subject.y)):
			lens.turn_towards((subject-player).normalized(),delta*0.65)
			facing=facing.lerp(lens.forward_xz(),1-exp(-8.0*delta)).normalized()
		var action={"camera":"silent","mom":"honest","dinner":"okay","dad":"explain","phone_warn":"pocket","broken":"go_on","permission":"okay","dad_calm":"okay","photo_note":"okay"}.get(dialogue_id,"")
		if dialogue_id in ["door_before","door_check"]: action=answers[0]["id"]
		if dialogue_id=="phone_reach": action="leave_phone"
		if dialogue_id=="phone_read": action="silent_phone"
		if conflict_demo and dialogue_id=="camera": action="ring"
		if conflict_demo and dialogue_id=="dad": action="excuse"
		if conflict_demo and dialogue_id=="mom": action="later"
		if demo and action!="" and elapsed_state>(3.3 if dialogue_id=="phone_reach" else 2.4): on_choice(action)
	elif state=="conflict":
		advance_conflict(delta)
	elif state=="yard":
		yard.animate(time)
		if demo and elapsed_state>2.3: interact()
	if flash_amount>0:
		flash_amount=maxf(0,flash_amount-delta*1.7)
		flash.color.a=flash_amount
		if flash_amount==0: flash.hide()
	if state!="conflict" and not (state=="end" and ending_kind=="retry") and not yard.visible: sync_actors()
	if state=="play":
		update_hand_observation(delta)
		if state=="play": notice_shared_match(delta)
	if house.visible:
		keepsakes.tick(time,not phone_carried and not phone_broken and fmod(clock+2.0,15.0)<0.6,delta)
	update_camera(delta)

func update_adults(_delta: float) -> void:
	var phase:=fmod(clock,18.0)
	var before:=father
	var target:=Vector2(0,-1.1)
	if phase<6.0:
		father=target
		father_facing=Vector2(-0.15,-1)
	elif phase<8.0:
		father=target.lerp(Vector2(0.6,0.42),smoothstep(6,8,phase))
		father_facing=Vector2(0.42,0.9)
	elif phase<13.4:
		father=Vector2(0.6,0.42)
		father_facing=Vector2(1,0.20)
	elif phase<15.4:
		father=Vector2(0.6,0.42).lerp(target,smoothstep(13.4,15.4,phase))
		father_facing=(target-Vector2(0.6,0.42)).normalized()
	else:
		father=target
		father_facing=Vector2(-0.15,-1)
	var prev_watch:=watching
	watching=phase>=7.6 and phase<13.6
	if watching!=prev_watch:
		audio.tv_quiet(watching)
		if state=="play" and camera_taken and not set_table and cue_time<1:
			cue("客厅里，电视声忽然小了。拖鞋声离门口更近了。" if watching else "电视机又响起来了。沙发吱呀了一声。",3)
	var kitchen_wave:=(1.0-cos(clock*0.38))*0.5
	mother=Vector2(4.03+0.16*kitchen_wave,-2.55+0.70*kitchen_wave)
	mother_facing=Vector2(-0.58,0.82) if kitchen_wave>0.35 else Vector2(0.3,-1)
	var meal_time:=fmod(clock,32.0)
	var at_stove:=Vector2(4.19,-1.89)
	var at_door:=Vector2(4.30,-0.30)
	if meal_time>=13.0 and meal_time<17.0:
		mother=at_stove.lerp(at_door,smoothstep(13,17,meal_time))
		mother_facing=Vector2(0.05,1)
	elif meal_time>=17.0 and meal_time<23.0:
		mother=at_door
		mother_facing=Vector2(-0.90,-0.23) if meal_time<20.0 else Vector2(0.42,0.93)
	elif meal_time>=23.0 and meal_time<27.0:
		mother=at_door.lerp(at_stove,smoothstep(23,27,meal_time))
		mother_facing=Vector2(-0.02,-1)

	dad.set_meta("moving",minf(1.0,before.distance_to(father)*35.0))

func sync_actors() -> void:
	kid.position=Vector3(player.x,0,player.y)
	var kid_pose:="idle"
	if state=="talk": kid_pose="talk"
	elif retry_shoes: kid_pose="shoes"
	elif reach_amount>0.18: kid_pose="listen"
	elif motion>0: kid_pose="crouch" if sneak else "walk"
	kid.pose(facing,motion,kid_pose,time)
	mom.position=Vector3(mother.x,0,mother.y)
	dad.position=Vector3(father.x,0,father.y)
	var mf:=mother_facing
	var df:=father_facing
	if state=="talk" and dialogue_id=="mom": mf=(player-mother).normalized()
	if state=="talk" and dialogue_id in ["dad","phone_warn","dad_calm","broken"]: df=(player-father).normalized()
	var mom_speaking:=state=="talk" and (dialogue_id=="mom" or (dialogue_id in ["phone_reach","door_before","door_check","dinner","permission"] and witness_speaker=="mom"))
	var dad_speaking:=state=="talk" and (dialogue_id in ["dad","dad_calm","phone_warn","match"] or (dialogue_id in ["phone_reach","door_before","door_check","dinner","permission"] and witness_speaker=="dad"))
	if mom_speaking: mf=(player-mother).normalized()
	if dad_speaking: df=(player-father).normalized()
	var mphase:=fmod(clock,32.0)
	var mom_walk:=0.42 if state=="play" and ((mphase>13.3 and mphase<16.7) or (mphase>23.3 and mphase<26.7)) else 0.0
	mom.pose(mf,mom_walk,"talk" if mom_speaking else "walk" if mom_walk>0.0 else "idle",time+0.6)
	dad.pose(df,float(dad.get_meta("moving",0.0)) if state in ["play","title"] else 0.0,"talk" if dad_speaking else "watch" if watching else "idle",time)

func update_camera(delta: float, snap:=false) -> void:
	if yard.visible:
		# The shutter sequence is framed through the camera the child just carried down.
		lens.position=YARD+Vector3(0.20,1.40,3.45)
		lens.fov=49
		lens.look_at(YARD+Vector3(0,1.03,-0.60),Vector3.UP)
		return
	var inspecting:=0.0
	if state=="play" or (state=="talk" and dialogue_id in ["phone_reach","phone_read"] and elapsed_state<0.90):
		inspecting=reach_amount
	lens.focus_point=Keepsakes.PHONE+Vector3.UP*0.08
	lens.hand_focus=lerpf(lens.hand_focus,inspecting,1-exp(-8.5*delta))
	lens.fov=lerpf(71.0,58.0,lens.hand_focus)
	lens.follow(Vector3(player.x,0,player.y),delta,snap)

func clear_view(a: Vector3, b: Vector3) -> bool:
	if a.distance_squared_to(b)<0.0001: return true
	var ray:=PhysicsRayQueryParameters3D.create(a,b,1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func keys_vector() -> Vector2:
	var x:=float(Input.is_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A))
	var z:=float(Input.is_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W))
	return lens.camera_relative(Vector2(x,z).normalized())

func play_frame(delta: float) -> void:
	var stick:=Vector2.ZERO
	sneak=not demo and Input.is_key_pressed(KEY_SHIFT)
	if retry_shoes:
		shoe_time+=delta
		if shoe_time>=1.25:
			retry_shoes=false
			shoes_on=true
			house.set_shoes_on(true)
			kid.set_shoes_worn(true)
			audio.play("cloth")
			cue("两只鞋都穿好了。门就在右手边。",2.9)
			demo_wait=0.65
	elif demo:
		stick=demo_direction()
		if stick.length_squared()>0.01: lens.turn_towards(stick,delta)
	else:
		stick=keys_vector()
	if not retry_shoes:
		facing=facing.lerp(lens.forward_xz(),1-exp(-14*delta)).normalized()
	var old:=player
	motion=0
	if stick.length()>0.05 and state=="play":
		var offset:=stick*(SOFT_SPEED if sneak else WALK_SPEED)*delta
		var new_x:=player+Vector2(offset.x,0)
		if house.walk_allowed(new_x): player=new_x
		var new_z:=player+Vector2(0,offset.y)
		if house.walk_allowed(new_z): player=new_z
	if state=="play":
		# A walking adult can reach the child's space even when no movement key is down.
		player=clear_personal_space(player,father,father_facing)
		player=clear_personal_space(player,mother,mother_facing)
	if stick.length()>0.05 and state=="play":
		if demo and not demo_path.is_empty():
			var next:=demo_path[0]
			if next.distance_to(father)<0.54 or next.distance_to(mother)<0.54:
				demo_path.clear()
		if player.distance_to(old)>0.0001:
			motion=0.44 if sneak else 1.0
			step_clock-=delta
			if step_clock<=0:
				step_clock=0.47 if sneak else 0.30
				audio.play("step",-29.0 if sneak else -20.0)
	if state!="play": return
	update_attention(delta)
	if state=="play": update_play_hud()

func clear_personal_space(point: Vector2, adult: Vector2, heading: Vector2) -> Vector2:
	var from_adult:=point-adult
	if from_adult.length_squared()>=0.48*0.48: return point
	var outward:=from_adult.normalized() if not from_adult.is_zero_approx() else -heading.normalized()
	# When a wall stops the child stepping directly back, slide along the adult's shoulder.
	for angle in [0,15,-15,30,-30,45,-45,60,-60,90,-90,120,-120,150,-150,180]:
		var candidate:=adult+outward.rotated(deg_to_rad(angle))*0.48
		if house.walk_allowed(candidate): return candidate
	return point

func update_attention(delta: float) -> void:
	var towards:=player-father
	var near_door:=player.distance_to(EXIT)<1.42
	var near_shoes:=player.distance_to(SHOES)<1.28
	var eye_target:=Vector3(player.x,1.13,player.y)
	for parent in ["dad","mom"]:
		var watching_threshold:=near_door and parent_sees(parent,eye_target)
		var knows_friend: bool = memories.knows(parent,"waiting_friend")
		if memories.witness(parent,"door/allowed",watching_threshold and set_table,delta,0.32):
			audio.play("keys",-14)
			var goodbye := "小满要是还没吃饭，就喊她上来。" if knows_friend else "下楼看着点台阶，把钥匙带上。"
			cue(parent_name(parent)+"：「"+goodbye+"」",4.2)
		if memories.witness(parent,"door/forgot_table",watching_threshold and promised_table and not set_table,delta,0.50):
			ask_about_table_at_door(parent)
			return
		if memories.witness(parent,"door/slippers",watching_threshold and not camera_taken,delta,0.55):
			witness_speaker=parent
			var question := "鞋都系好了，楼下是谁在喊你？" if shoes_on else "脚上还是家里的拖鞋。楼下是谁在喊你？"
			if knows_friend: question="小满又喊啦？你说要给她拍照，相机拿了么？"
			ask("door_before",parent_name(parent),question,[option("friend","是小满，我去拿相机"),option("nothing","没事，我听听")])
			return
		if parent=="mom" and memories.witness(parent,"door/outing",watching_threshold and camera_taken and not promised_table and not told_dad and not memories.knows(parent,"leaving_before_table"),delta,0.72):
			witness_speaker=parent
			var question := "相机拿好了？小满还在等你拍照呢。" if knows_friend else "相机背上了，人也站到门边了。是有什么事儿赶着去？"
			ask("mom","妈妈",question,[option("honest","小满明天搬家，想下楼合张照"),option("later","我在等楼道里的声音")])
			return
	var seen := watching and towards.length()<5.9 and father_facing.dot(towards.normalized())>0.79
	var conspicuous:=camera_taken and not set_table and (near_door or near_shoes)
	if seen and conspicuous:
		seen=clear_view(Vector3(father.x,1.47,father.y),Vector3(player.x,1.13,player.y))
	if seen and conspicuous and grace<=0 and not promised_table:
		var rate:=0.57 if sneak else 0.91
		if retry_shoes: rate=1.2
		risk=minf(1.0,risk+delta*rate)
	else: risk=maxf(0,risk-delta*0.68)
	if risk<0.998: return
	risk=0
	if phone_carried and not quiet_phone and not phone_broken and not seated_warning:
		audio.play("message")
		ask("phone_warn","爸爸","手机又响了？先收起来，菜都端上桌了。",[option("pocket","收进书包"),option("listen","点开小满的语音")])
	elif memories.knows("dad","garbage"):
		fail_checkpoint()
	else:
		witness_speaker="dad"
		var question := "刚才说小满等你，是去拍那张照片吧？" if memories.knows("dad","waiting_friend") else "你跟我说说，晚饭前背着相机换鞋，是准备去哪儿？"
		ask("dad","爸爸",question,[option("explain","说实话，小满明天就搬家"),option("excuse","我就去倒个垃圾")])

func option(id: String, label: String) -> Dictionary:
	return {"id":id,"text":label}

func ask(id: String, speaker: String, line: String, opts: Array) -> void:
	state="talk"
	set_mouse_capture(false)
	dialogue_id=id
	elapsed_state=0
	answers=opts
	motion=0
	hud.show_dialogue(speaker,line,opts)
	if voice_enabled: audio.speak_line(speaker,line)
	announce("对白 "+id+" / "+speaker)

func in_reach(spot: Vector2, radius: float) -> bool:
	return player.distance_to(spot)<radius and clear_view(Vector3(player.x,1.16,player.y),Vector3(spot.x,1.16,spot.y))

func nearest_item() -> String:
	if not camera_taken and in_reach(DESK,1.18): return "camera"
	if in_reach(EXIT,1.02): return "exit"
	if not shoes_on and in_reach(SHOES,1.15): return "shoes"
	if promised_table and not set_table and in_reach(TABLE,1.10): return "table"
	if not phone_carried and not phone_broken and not phone_request and near_phone_hand(): return "phone"
	if camera_taken and player.distance_to(mother)<1.72 and clear_view(Vector3(player.x,1.22,player.y),Vector3(mother.x,1.45,mother.y)): return "mom"
	if camera_taken and player.distance_to(father)<1.18 and clear_view(Vector3(player.x,1.22,player.y),Vector3(father.x,1.45,father.y)): return "dad"
	return ""

func interact() -> void:
	if state=="yard":
		audio.play("shutter",-3)
		flash_amount=1
		flash.show()
		state="end"
		ending_kind="photo"
		elapsed_state=0.0
		hud.show_ending("win","相片洗出来以后","相片背面，小满写了四个字：「明年再见。」","再过一次这个傍晚")
		announce("合照完成")
		return
	if state!="play" or retry_shoes: return
	match nearest_item():
		"camera":
			audio.play("message")
			camera_taken=true
			kid.set_camera_carried(true)
			house.set_camera_taken(true)
			var responses := [option("silent","背好相机")]
			if not phone_carried and not phone_broken:
				responses.append(option("ring","也许她还发了短信"))
			ask("camera","小满 · 楼下","「带那台银色的！上回拍出来像下雪那张，我一直都留着。」最后一句被开过楼下的公交车盖住了。",responses)
		"phone":
			phone_request=true
			cue("手指往机身边沿探去。转身或退开可以收手。",2.1)
		"mom":
			witness_speaker="mom"
			if set_table:
				ask("permission","妈妈","出门带着钥匙，到了楼下靠边走。",[option("okay","知道啦！")])
			elif promised_table and memories.knows("mom","table_promise"):
				ask("dinner","妈妈","两副碗筷在餐桌边，摆好就去吧。",[option("okay","我记得")])
			else:
				var line := "小满还等着你呢？给她多拍一张吧。" if memories.knows("mom","waiting_friend") else "拿相机做什么？过会儿还吃不吃饭了？"
				ask("mom","妈妈",line,[option("honest","小满明天搬家，想下楼合张照"),option("later","没什么，我再转转")])
		"dad":
			witness_speaker="dad"
			if set_table or (promised_table and memories.knows("dad","table_promise")):
				var line := "给小满拍的时候，记得叫她看镜头。" if memories.knows("dad","waiting_friend") else "相机带子挂好，别摔着了。"
				ask("dad_calm","爸爸",line,[option("okay","点点头")])
			elif told_dad:
				cue("爸爸看看你的书包，又调高了电视音量。",2.2)
			else:
				var line := "刚才说的小满，还在楼下等你拍照吧？" if memories.knows("dad","waiting_friend") else "背着相机去哪儿？饭可要好了。"
				ask("dad","爸爸",line,[option("explain","想跟小满拍张合照"),option("excuse","就去倒个垃圾")])
		"table":
			set_table=true
			audio.play("plate")
			house.set_table_ready(true)
			witness_speaker="mom" if memories.knows("mom","table_promise") else "dad"
			var thanks := "筷子头朝一边。嗯，去吧！回来顺便带瓶醋。" if witness_speaker=="mom" else "碗我来端。你去吧，饭给你留着。"
			ask("permission",parent_name(witness_speaker),thanks,[option("okay","下楼赴约" if shoes_on else "穿鞋下楼")])
		"shoes":
			retry_shoes=true
			shoe_time=0
			facing=Vector2(1,0)
			audio.play("cloth")
		"exit":
			if not camera_taken:
				cue("楼下小满还在等照片。银色相机在卧室书桌上。",3.1)
			elif not shoes_on:
				cue("脚上还是拖鞋。鞋凳就在门边。",2.5)
			elif promised_table and not set_table:
				var eye_target := Vector3(player.x,1.13,player.y)
				var observer := ""
				for adult in ["mom","dad"]:
					if parent_sees(adult,eye_target):
						observer=adult
						if memories.knows(adult,"table_promise"): break
				ask_about_table_at_door(observer)
			else:
				open_yard()

func ask_about_table_at_door(observer: String) -> void:
	witness_speaker=observer
	var line := "手已经搭上门把。屋里没人朝这边看。桌上还扣着两副碗。"
	if not observer.is_empty():
		if memories.knows(observer,"table_promise"):
			line="碗还扣在桌上。你刚才应下的事，打算怎么办？"
		elif memories.knows(observer,"waiting_friend"):
			line="急着去找小满？你跟我说一声，我给你留着门。"
		else:
			line="饭快好了，你站门口，是赶着出什么门？"
	var decision := "我先去，回来再摆" if observer.is_empty() else "说明小满明天搬家，不能再等了"
	ask("door_check","玄关 · 门把手" if observer.is_empty() else parent_name(observer),line,[option("return","回去摆碗筷"),option("leave_first",decision)])

func on_choice(id: String) -> void:
	if state=="title":
		if id in ["start","demo","memory_demo"]: start_run(id!="start",id=="memory_demo")
		return
	if state=="conflict" and id=="skip":
		finish_conflict()
		return
	if state=="end":
		if id!="continue": return
		if ending_kind=="photo": show_title()
		else: restore_checkpoint()
		return
	if state=="pause":
		if id=="title": show_title()
		elif id=="resume":
			state=paused_mode
			set_mouse_capture(state=="play" and not demo)
			elapsed_state=0
			hud.show_play()
			if state=="yard": yard_hud()
			else: update_play_hud()
		return
	if state!="talk" or not answers.any(func(x): return x["id"]==id): return
	match dialogue_id:
		"match":
			if id=="watch":
				memories.remember("dad","shared_match")
				cue("爸爸把遥控器往你手边递了递。「看清了吧？你眼睛比我好。」",5.0)
			else:
				memories.remember("dad","waiting_friend")
				cue("爸爸点点头，拇指把电视声音按低了一格。",3.6)
		"camera":
			cue("手机搁在餐桌靠门那一角。" if id=="ring" else "客厅里传来电视机的声音。",4.3)
		"mom":
			if id=="honest":
				witness_speaker="mom"
				var familiar: bool = memories.knows("mom","waiting_friend")
				memories.remember("mom","waiting_friend")
				var line := "知道，你刚才跟我提过小满。帮我摆两副碗筷就去，行吗？" if familiar else "……小满要搬了？那你帮我摆两副碗筷。饭凉之前回来啊。"
				ask("dinner","妈妈",line,[option("okay","我来摆")])
				return
		"dad":
			if id=="explain":
				witness_speaker="dad"
				memories.remember("dad","waiting_friend")
				ask("dinner","爸爸","那就赶紧拍。走前帮我把两副碗筷摆好，行吗？",[option("okay","去餐桌")])
				return
			told_dad=true
			memories.remember("dad","garbage")
			replay_spoke_dad=true
			cue("爸爸：「倒垃圾还要背相机？」他记住了你的说法。",4)
		"phone_reach":
			replay_phone_done=true
			personal_space=2.4
			phone_request=false
			if id=="explain_phone":
				memories.remember(witness_speaker,"waiting_friend")
				take_phone(false)
				cue("「回一句就好。手上有水，擦一下再碰。」",3.4)
			else:
				memories.remember(witness_speaker,"left_phone")
				keepsakes.dimmed=true
				cue("你把手缩回来。屏幕过了一会儿自己暗了。",3.2)
		"phone_read":
			replay_phone_done=true
			take_phone(id=="silent_phone")
		"dinner":
			promised_table=true
			memories.remember(witness_speaker,"table_promise")
		"door_before":
			if id=="friend": memories.remember(witness_speaker,"waiting_friend")
		"door_check":
			if id=="leave_first":
				if not witness_speaker.is_empty():
					memories.remember(witness_speaker,"waiting_friend")
					memories.remember(witness_speaker,"leaving_before_table")
				promised_table=false
				if camera_taken and shoes_on:
					open_yard()
					return
				cue("回来再摆。先去系鞋带。" if not shoes_on else "回来再摆。先去卧室拿相机。",3.3)
			else:
				cue("你松开门把，回头去摆那两双筷子。",2.8)
		"phone_warn":
			seated_warning=true
			if id=="listen":
				phone_broken=true
				phone_carried=false
				var floor_pos:=player + (father-player).normalized()*0.36
				keepsakes.drop_phone(Vector3(floor_pos.x,0.03,floor_pos.y))
				quiet_phone=true
				audio.play("crack")
				ask("broken","玄关","后来只记得一声脆响。爸把手机摔在我脚边，屏幕再也没亮。楼下，小满还在喊我。",[option("go_on","听见了，继续去赴约")])
				return
			quiet_phone=true
		"broken": cue("手机没再亮过。你把相机带好，顺着楼下的声音走。",4)
	state="play"
	elapsed_state=0
	set_mouse_capture(not demo)
	grace=4.0
	risk=0.0
	demo_wait=0.4
	hud.show_play()
	update_play_hud()

func parent_name(id: String) -> String:
	return "妈妈" if id=="mom" else "爸爸"

func parent_sees(id: String, point: Vector3) -> bool:
	var point_xz:=Vector2(point.x,point.z)
	var adult:=mother if id=="mom" else father
	var look:=mother_facing if id=="mom" else father_facing
	var delta:=point_xz-adult
	if delta.length()>6.6 or delta.length()<0.07: return false
	if look.normalized().dot(delta.normalized())<0.44: return false
	var eye:=Vector3(adult.x,1.49 if id=="mom" else 1.62,adult.y)
	return clear_view(eye,point)

func near_phone_hand() -> bool:
	var target:=Vector2(Keepsakes.PHONE.x,Keepsakes.PHONE.z)
	var displacement:=target-player
	if displacement.length()>0.85 or displacement.length()<0.1: return false
	return lens.forward_xz().dot(displacement.normalized())>0.53 and clear_view(Vector3(player.x,1.26,player.y),Keepsakes.PHONE+Vector3.UP*0.06)

func take_phone(silent: bool) -> void:
	phone_carried=true
	quiet_phone=silent
	phone_request=false
	reach_amount=0.0
	contact_time=0.0
	keepsakes.set_phone(true,false)
	if kid.has_method("set_reach_target"): kid.set_reach_target(Keepsakes.PHONE,0.0)
	audio.play("fabric",-14)

func update_hand_observation(delta: float) -> void:
	personal_space=maxf(0.0,personal_space-delta)
	var can_reach:=not phone_carried and not phone_broken and not retry_shoes and personal_space<=0 and near_phone_hand()
	if not can_reach:
		phone_request=false
	var intends:=can_reach and (phone_request or (motion<0.20 and player.distance_to(PHONE_SPOT)<0.48))
	reach_amount=move_toward(reach_amount,1.0 if intends else 0.0,delta*(1.25 if intends else 2.6))
	if kid.has_method("set_reach_target"):
		kid.set_reach_target(Keepsakes.PHONE+Vector3.UP*0.025,reach_amount)
	var hand: Vector3=kid.get_hand_position() if kid.has_method("get_hand_position") else Vector3(player.x,1.0,player.y)
	var hand_close:=intends and reach_amount>0.26 and hand.distance_to(Keepsakes.PHONE)<0.235
	for parent in ["mom","dad"]:
		var knows_intent:=memories.knows(parent,"waiting_friend")
		if memories.witness(parent,"hand/phone",hand_close and parent_sees(parent,hand),delta,0.24):
			witness_speaker=parent
			hand_checked_by=parent
			phone_request=false
			memories.remember(parent,"saw_hand")
			contact_time=0.0
			var line:="手都伸过去了，是等小满的消息吧？" if knows_intent else ("手先擦擦。那手机打从早上就接触不好，你等谁的信儿？" if parent=="mom" else "手先等等。刚震那一下，是找你的？")
			ask("phone_reach",parent_name(parent),line,[option("leave_phone","收回手，把手机留在桌上"),option("explain_phone","给你看，是小满约我拍照")])
			announce("看见手靠近手机 / "+parent)
			return
	if hand_close and phone_request and reach_amount>0.80 and hand.distance_to(Keepsakes.PHONE)<0.085:
		contact_time+=delta
		if contact_time>=0.48:
			phone_request=false
			ask("phone_read","未读短信 · 小满","「我在楼道口躲太阳。你慢慢来，我等你。」",[option("silent_phone","静音收好"),option("keep_ring","开着提示音收好")])
	else:
		contact_time=0.0

func notice_shared_match(delta: float) -> void:
	# A child can spend the evening with someone before committing to the errand.
	if camera_taken or demo: return
	var tv:=Vector2(-0.56,-3.79)
	var towards:=(tv-player).normalized()
	var together:=motion<0.1 and player.distance_to(father)<1.50 and not watching
	together=together and lens.forward_xz().dot(towards)>0.88 and parent_sees("dad",Vector3(player.x,1.23,player.y))
	if memories.witness("dad","watching_tv",together,delta,1.15):
		ask("match","爸爸","往这儿站，刚才那球要放慢镜头了。你看他是先碰到球，还是先踩了线？",[option("watch","陪他看完这次回放"),option("tell","小满在楼下等，我一会儿再看")])

func fail_checkpoint() -> void:
	state="conflict"
	ending_kind="retry"
	set_mouse_capture(false)
	elapsed_state=0.0
	retry_shoes=false
	motion=0
	shot_phase=0
	scene_positions={"dad":father,"mom":mother}
	# The doorway and furniture constrain the parents just as they constrain the player.
	scene_paths={
		"dad":find_path(father,player+Vector2(-1.25,-0.42)),
		"mom":find_path(mother,player+Vector2(-0.10,-1.48))
	}
	hud.show_play()
	hud.update_play("玄关","E · 跳过","","",0)
	audio.play("fabric",-10)
	announce("玄关冲突开始")

func advance_conflict(delta: float) -> void:
	for who in ["dad","mom"]:
		var route: Array=scene_paths[who]
		var pos: Vector2=scene_positions[who]
		while not route.is_empty() and pos.distance_to(route[0])<0.07:
			route.pop_front()
		var walking:=not route.is_empty()
		var gaze:=player-pos
		if walking:
			var toward: Vector2=route[0]-pos
			pos=pos.move_toward(route[0],delta*(1.65 if who=="dad" else 1.43))
			gaze=toward
		scene_positions[who]=pos
		var actor=dad if who=="dad" else mom
		actor.position=Vector3(pos.x,0,pos.y)
		actor.pose(gaze.normalized(),0.82 if walking else 0.0,"walk" if walking else ("scold_dad" if who=="dad" else "scold_mom"),elapsed_state+(0.75 if who=="mom" else 0.0))
	var focus: Vector2=scene_positions["dad"]
	if elapsed_state>3.35: focus=focus.lerp(scene_positions["mom"],0.56)
	if clear_view(Vector3(player.x,1.23,player.y),Vector3(focus.x,1.4,focus.y)):
		lens.turn_towards((focus-player).normalized(),delta*0.8)
	facing=facing.lerp(lens.forward_xz(),1.0-exp(-8*delta)).normalized()
	kid.pose(facing,0,"flinch" if elapsed_state>3.4 else "listen",elapsed_state)
	if shot_phase==0 and elapsed_state>0.40:
		shot_phase=1
		conflict_line("爸爸","你说倒垃圾。那手上拿的是什么？")
	elif shot_phase==1 and elapsed_state>2.45:
		shot_phase=2
		audio.play("plate",-8)
		conflict_line("妈妈","楼道里都听见了。有话不能好好说么？")
	elif shot_phase==2 and elapsed_state>4.75:
		shot_phase=3
		audio.play("fabric",-7)
		conflict_line("孩子","两个人一起开口。我看着妈围裙上的水印，一句都答不上来。")
	if elapsed_state>7.40:
		finish_conflict()

func conflict_line(speaker: String, text: String) -> void:
	hud.update_play("玄关","E · 跳过",speaker+"：「"+text+"」","",0)
	if voice_enabled: audio.speak_line(speaker,text)

func finish_conflict() -> void:
	state="end"
	ending_kind="retry"
	elapsed_state=0.0
	if voice_enabled: audio.stop_speech()
	hud.show_ending("caught","那只鞋还在门口","我后来只记得，楼下有人又按了一下车铃。那晚的合照，还来得及。","从拿到相机后再试")
	announce("玄关被拦，检查点可重试")

func restore_checkpoint() -> void:
	var broken_before:=phone_broken
	var silent_before:=quiet_phone
	var carried_before:=phone_carried
	var dropped_at: Vector3=keepsakes.resting
	reset_run()
	camera_taken=true
	phone_broken=broken_before
	quiet_phone=silent_before
	phone_carried=carried_before
	if phone_broken: keepsakes.resting=dropped_at
	keepsakes.set_phone(phone_carried,phone_broken)
	player=Vector2(-3.45,0.95)
	kid.set_camera_carried(true)
	house.set_camera_taken(true)
	state="play"
	set_mouse_capture(not demo)
	grace=2.0
	elapsed_state=0
	hud.show_play()
	cue("相机还在包里。你可以换个时机，也可以去跟妈妈聊聊。",4)
	update_play_hud()
	update_camera(1,true)

func open_yard() -> void:
	state="yard"
	set_mouse_capture(false)
	elapsed_state=0
	house.hide()
	kid.hide()
	mom.hide()
	dad.hide()
	yard.show()
	audio.play("latch")
	audio.house_active(false)
	hud.show_play()
	yard_hud()
	update_camera(1,true)
	announce("抵达楼下，等待拍照")

func yard_hud() -> void:
	hud.update_play("给小满和同学拍张合照","胶片相机 · 最后一张","小满：「快拍快拍！我妈也在楼上喊了！」","按下快门",0.0)

func open_pause() -> void:
	if voice_enabled: audio.stop_speech()
	paused_mode=state
	state="pause"
	set_mouse_capture(false)
	answers=[option("resume","继续这个傍晚"),option("title","回到标题")]
	hud.show_dialogue("暂停","晚饭可以再等一会儿。",answers)

func cue(line: String, length: float) -> void:
	cue_text=line
	cue_time=length

func goal_pos() -> Vector2:
	if not camera_taken: return DESK
	if promised_table and not set_table: return TABLE
	if not shoes_on: return SHOES
	return EXIT

func update_play_hud() -> void:
	active_item=nearest_item()
	var goal:="卧室 · 拿上书桌前的相机"
	if camera_taken:
		if promised_table and not set_table:
			goal="摆好两副碗筷，或在玄关说明来意"
		elif shoes_on:
			goal="推开玄关的门，去楼下赴约"
		else:
			goal="玄关 · 换鞋下楼，或去厨房找妈妈"
	elif shoes_on:
		goal="卧室 · 穿好鞋了，回书桌拿相机"
	var inv:="室外鞋" if shoes_on else "拖鞋"
	if camera_taken: inv+="  /  胶片相机"
	if phone_broken: inv+="  /  手机黑屏"
	elif phone_carried: inv+=("  /  手机静音" if quiet_phone else "  /  提示音开")
	var labels:={"camera":"拿起相机","mom":"跟妈妈说话","dad":"跟爸爸说话","shoes":"坐下换鞋","exit":"推门下楼","phone":"拿起桌上的手机","table":"摆好碗筷","":""}
	var prompt:=str(labels.get(active_item,""))
	if retry_shoes: prompt=""
	var line:=cue_text if cue_time>0 else ""
	if reach_amount>0.32 and active_item=="phone": line="小满的名字亮在屏幕上。你可以把手收回来。"
	elif retry_shoes: line="鞋带绕一圈，拉紧……"
	elif risk>0.20: line="爸爸正望向这边。可以退开，也可以等他开口。"
	elif line=="" and watching and camera_taken and not promised_table: line="客厅的电视声小了下来。"
	if demo: inv="实机演示  /  Esc 退出"
	hud.update_play(goal,inv,line,prompt,risk)

func announce(msg: String) -> void:
	print("[十分钟] ",msg)

func demo_direction() -> Vector2:
	if demo_wait>0: return Vector2.ZERO
	if conflict_demo:
		var heard_at_door:=memories.noticed.has("mom/door/slippers") or memories.noticed.has("dad/door/slippers")
		if not heard_at_door:
			var doorstep:=Vector2(5.47,2.55)
			if player.distance_to(doorstep)>0.16: return walk_demo_to(doorstep)
			lens.turn_towards((EXIT-player).normalized(),0.05)
			return Vector2.ZERO
		if camera_taken: return memory_demo_direction()
	var destination:=goal_pos()
	var wanted:="camera"
	if camera_taken and not promised_table:
		destination=MOM_SPOT
		wanted="mom"
	elif promised_table and not set_table: wanted="table"
	elif set_table and not shoes_on: wanted="shoes"
	elif shoes_on: wanted="exit"
	if nearest_item()==wanted:
		interact()
		demo_target=Vector2.INF
		demo_path.clear()
		return Vector2.ZERO
	if demo_target!=destination or demo_path.is_empty():
		demo_path=find_path(player,destination)
		demo_target=destination
	while not demo_path.is_empty() and player.distance_to(demo_path[0])<0.12:
		demo_path.pop_front()
	if demo_path.is_empty(): return Vector2.ZERO
	return (demo_path[0]-player).normalized()

func memory_demo_direction() -> Vector2:
	var dest:=PHONE_SPOT
	if not replay_phone_done:
		if player.distance_to(dest)<0.12:
			var toward:=Vector2(Keepsakes.PHONE.x,Keepsakes.PHONE.z)-player
			lens.turn_towards(toward.normalized(),0.12)
			# Just look and lean. The replay does not press the interaction key here.
			return Vector2.ZERO
	elif not replay_spoke_dad:
		dest=Vector2(0.35,-0.15)
		if nearest_item()=="dad":
			interact()
			demo_target=Vector2.INF
			return Vector2.ZERO
	else:
		dest=Vector2(5.45,2.55)
		if player.distance_to(dest)<0.16:
			lens.turn_towards((father-player).normalized(),0.04)
			return Vector2.ZERO
	return walk_demo_to(dest)

func walk_demo_to(destination: Vector2) -> Vector2:
	if demo_target!=destination or demo_path.is_empty():
		demo_path=find_path(player,destination)
		demo_target=destination
	while not demo_path.is_empty() and player.distance_to(demo_path[0])<0.095:
		demo_path.pop_front()
	if demo_path.is_empty():
		return (destination-player).normalized() if player.distance_to(destination)>0.045 and house.walk_allowed(destination) else Vector2.ZERO
	return (demo_path[0]-player).normalized()

func find_path(origin: Vector2, destination: Vector2) -> Array[Vector2]:
	# The demo walks the same apartment footprint as a player holding the arrow keys.
	var grid:=AStarGrid2D.new()
	grid.region=Rect2i(-26,-18,53,37)
	grid.cell_size=Vector2(0.25,0.25)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var from:=Vector2i.ZERO
	var to:=Vector2i.ZERO
	var near_from:=INF
	var near_to:=INF
	for x in range(-26,27):
		for y in range(-18,19):
			var cell:=Vector2i(x,y)
			var pos:=Vector2(cell)*0.25
			var occupied:=state=="play" and (pos.distance_squared_to(father)<0.56*0.56 or pos.distance_squared_to(mother)<0.56*0.56)
			if occupied or not house.walk_allowed(pos):
				grid.set_point_solid(cell)
				continue
			var a:=pos.distance_squared_to(origin)
			var b:=pos.distance_squared_to(destination)
			if a<near_from: from=cell; near_from=a
			if b<near_to: to=cell; near_to=b
	var path: Array[Vector2]=[]
	for cell in grid.get_id_path(from,to): path.append(Vector2(cell)*0.25)
	return path
