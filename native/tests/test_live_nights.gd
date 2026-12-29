extends SceneTree
var app

func _initialize():call_deferred("go")
func key(code,shift=false,ctrl=false):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		e.shift_pressed=shift
		e.ctrl_pressed=ctrl
		root.push_input(e,true)
func click(b):
	var r=b.get_global_rect()
	log_event("click",[b.text.split("\n")[0],r.get_center(),app.hud.seats[1].get_global_rect(),app.hud.gate_order.get_global_rect(),app.hud.ui.visible,b.is_visible_in_tree()])
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=r.get_center()
		e.global_position=e.position
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
func reset_button():
	for b in app.hud.summary.find_children("*","Button",true,false):
		if b.text=="重新部署":return b
	return null
func boot():
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1440,900)
	app=load("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	await process_frame

## Real first-night controller, one scene, one viewport. Freeze only the automatic
## wall clock and feed the same _process used in play, in groups of 1 or 6 ticks.
## No calls to assign, reset, tick, or drill and no writes to combat data.
const SERIES=["idle","lens","single","pair","swap","queue","gate","left","care","rotate"]
const CAM={300:"5",780:"7+",1080:"7+",1260:"6+",1500:"V",1620:"U",1800:"8",1920:"B"}
const PLAN={
	"pair":{0:"c4 left I c2 I",840:"F4 I",1620:"F2 I",2700:"F4 3",3120:"2",3780:"I"},
	"swap":{0:"F2 1 focus 1 row undo redo",720:"F4 2",1020:"F1 I",1500:"F3 4",1980:"R"},
	"queue":{0:"F3 gate c4 gate",300:"6",660:"F3 3 F4 2",900:"F3 R",1320:"F4 I",1920:"F3 3"},
	"gate":{0:"F3 gate",420:"7+",1080:"F3 R",1260:"R",1380:"7",1740:"F4 3",2280:"F3 3"},
	"left":{0:"c2 left I I",480:"pause F4 gate undo redo undo pause",660:"F4 right",960:"5",1200:"I",1620:"F2 I",2400:"F4 3",3000:"2"},
	"care":{0:"c2 left I I",660:"F4 right",960:"5",1200:"I",1620:"F2 I",2400:"F3 Y",2520:"8",2700:"9",2940:"6",3000:"F4 2"},
	"rotate":{0:"F4 2 F2 1 F4"}
}
var tag=""
var stream=false
var failed=0
var checks=0
var tick=0
var stamps={}
var hits=0
var shots=0
var foot=[0,0]
var map0
var step_trace=[]
var comparison=[]
var exact=[]
var near=[]
var breach=[]
var waiting=[0,0,0,0]
var last_state
var history=[]
var old=[]
var aim_errors=0
var attempts=0
var first_break=0
var shooter_gap=0.
var bad_contact=0
func verify(ok,label):
	checks+=1
	if not ok:
		failed+=1
		print("LIVE ISSUE ",tag," ",tick," ",label)
func log_event(kind,values):
	if stream:print("TRACE ",JSON.stringify([tag,tick,kind,values],"",false,true))
func group_state():
	var g=app.sim
	return g.team.map(func(m):return [m.station,m.goal,m.slot,m.job,m.sector,int(m.moving),int(m.waiting),m.hp,m.get("wound",{}).get("side",""),int(m.interacting)])
func ui_state():
	var g=app.sim
	return [g.mode,g.selected,group_state(),g.door_worker,g.aid.patient,g.aid.used,g.aid.completed,g.relief.active.get("ids",[]),g.edits.past.size(),g.edits.future.size(),app.hud.relief.box.visible,g.history.size(),app.camera.position]
func input_token(token):
	var h=app.hud
	var g=app.sim
	var before=ui_state()
	var prior=g.last_notice
	var b
	match token:
		"left","right":b=h.seats[int(token=="right")]
		"gate":b=h.gate_order
		"row":b=h.relief.rows[0]
		"c2","c4":b=h.roster[1 if token=="c2" else 3]
		"pause","start":b=h.pause
		"focus":app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		"undo","redo":key(KEY_Z,token=="redo",true)
		"space":key(KEY_SPACE)
		"esc":key(KEY_ESCAPE)
		"stop":key(KEY_BACKSPACE)
		_:key(OS.find_keycode_from_string(token.trim_suffix("+")),token.ends_with("+"))
	if b!=null:
		verify(b.is_visible_in_tree() and not b.disabled,"button "+token)
		click(b)
	var after=ui_state()
	log_event("input",[token,after!=before,g.last_notice if g.last_notice!=prior or g.notice_left>0 else "",after])
	match token:
		"focus":verify(before[10] and not after[10] and before[2]==after[2],"cancel on focus loss")
		"row":verify(not g.relief.active.is_empty(),"confirm occupied west")
		"undo","redo":verify(after[2]!=before[2],"command history "+token)
		"pause":verify(after[0]!=before[0],"pause toggle")
		"c2","c4":verify(after[1]==int(token[1])-1,"roster selection")
		"left","right":verify(g.team[g.selected].goal==1 and g.team[g.selected].slot==int(token=="left"),"exact south seat")
		"gate":verify(g.team[g.selected].goal==3,"gate order")
		"start","space":verify(g.mode=="running","battle starts")
func point3(p):
	return [roundi(p.x*10000),roundi(p.y*10000),roundi(p.z*10000)]
func shot(s,m,t):
	shots+=1
	var actor=app.guards[m.id]
	var gap=actor.global_position.distance_to(m.point)
	shooter_gap=maxf(shooter_gap,gap)
	if m.station<0 or m.interacting or m.moving:aim_errors+=1
	if tag in ["idle","lens","single"]:exact.append([tick,shots,m.id,t.id,s.part,int(s.fatal),s.vertex,point3(s.to),point3(s.muzzle)])
	log_event("shot",[shots,m.id,t.id,s.part,int(s.fatal),s.vertex,point3(s.to),point3(s.muzzle),m.ammo,roundi(gap*10000)])
func gate():
	var g=app.sim
	for event in g.door_hits:
		if event.tick!=tick:continue
		hits+=1
		var idx=g.hostiles.find_custom(func(m):return m.id==event.id)
		var attached=idx>=0 and g.hostiles[idx].ram.attached
		if not attached or event.sample<0 or absf(event.gap)>.0011:bad_contact+=1
		log_event("door",[event.id,event.kind,event.hand,event.board,event.sample,event.gap,point3(event.point),attached,g.door])
	if g.door<=0. and not first_break:first_break=tick
func advance(_dt):
	tick+=1
	var g=app.sim
	var team=[]
	var foes=[]
	for m in g.team:
		if m.waiting:waiting[m.id]+=1
		team.append([m.point,m.hp,m.station,m.goal,m.slot,m.shots,m.ammo,m.reload,m.cooldown,m.sector,m.elapsed,m.job,m.heading])
		for side in 2:
			var boot=m.feet.boots[side]
			var id=m.id*2+side
			if boot.planted and not stamps.get(id,true):
				foot[0]+=1
				log_event("sole",[m.id,side,m.gait,point3(boot.frame.origin)])
			stamps[id]=boot.planted
	for e in g.hostiles:
		if e.stage=="breach":
			breach.append([tick,e.id,e.kind,point3(e.point)])
			log_event("breach",breach.back())
		foes.append([e.id,e.point,e.hp,e.stage,e.heading,e.cooldown,e.motion.contacts[0],e.motion.contacts[1]])
		for side in 2:
			var id=2*(e.id+1000)+side
			var count=e.motion.contacts[side]
			if count!=stamps.get(id,0):
				foot[1]+=1
				log_event("sole",[1000+e.id,side,e.stage,point3(e.motion.soles[side].origin)])
				stamps[id]=count
	if stream or tag in ["idle","lens","single"]:
		var compact=[hash(team),hash(foes),g.cursor,g.stopped,g.breaches,g.shot_serial,g.door,g.kits,g.stair_owner,g.aid.used,g.aid.completed,g.melee_serial,g.pane.phase,g.tracks.steps]
		if tag in ["idle","lens","single"]:step_trace.append(hash(compact))
		log_event("step",compact)
	var state=[group_state(),g.stair_owner,g.door,g.kits,g.aid.patient,g.aid.used,g.aid.completed,g.pane.phase,g.relief.active.get("phase",-1)]
	if last_state!=state:
		log_event("state",[state,g.last_notice])
		last_state=state
func sync_melee():
	var g=app.sim
	for row in g.melee_log:
		if history.has(row.serial):continue
		history.append(row.serial)
		if tag in ["idle","lens","single"]:near.append([roundi(row.time*60),row.attacker,row.target,row.damage,point3(row.point),point3(row.tip)])
		log_event("grab",[roundi(row.time*60),row.attacker,row.target,row.part,row.side,row.reason,row.damage,point3(row.point),point3(row.tip),row.tip.distance_to(row.point)])
func memory():
	return [get_node_count(),int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),int(Performance.get_monitor(Performance.OBJECT_COUNT)),OS.get_static_memory_usage()]
func snapshot():
	var g=app.sim
	var bag=app.guards[3].outfit.aid_bag
	return [g.time,app.accumulator,app.ui_clock,g.selected,g.history.size(),g.edits.past.size(),g.edits.future.size(),app.preview,app.pointer.button,app.pointer.peek,app.pointer.saved.size(),app.hud.relief.box.visible,app.shot_fx.pieces.size(),app.tracers.size(),g.pane.chips.size(),g.pane.stair.chips.size(),g.tracks.prints.size(),g.aid.used,bag.rolls.filter(func(r):return r.visible).size(),app.care.packets.size(),app.weather.pulses.size(),app.infected.size(),app.fallen.size(),app.camera.position,app.guards.map(func(a):return a.flashes),g.door,g.kits,app.hud.summary.visible,app.following,app.lower,g.team.map(func(m):return m.ammo),g.power,app.weather.water_time]
func natural_aid():
	var g=app.sim
	if attempts>0 or g.aid.patient>=0:return
	for m in g.team.slice(0,3):
		if m.hp>0 and m.has("wound") and not m.moving and g.aid.reason(g,m.id)=="":
			input_token("F"+str(1+m.id))
			input_token("Y")
			attempts+=1
			break
func play():
	var g=app.sim
	var mode_step=1 if tag=="single" else 6
	var plan=PLAN.get(tag,CAM if tag in ["lens","single"] else {})
	tick=0
	shots=0
	hits=0
	step_trace=[]
	exact=[]
	near=[]
	stamps.clear()
	breach.clear()
	history.clear()
	foot=[0,0]
	aim_errors=0
	bad_contact=0
	first_break=0
	attempts=0
	shooter_gap=0.
	waiting=[0,0,0,0]
	last_state=null
	g.opponents_advanced.connect(advance)
	g.door_loaded.connect(gate)
	g.shot_landed.connect(shot)
	verify(g.mode=="ready" and not g.rehearsal and g.schedule.size()==72 and app.guards.size()==4,"ordinary match")
	log_event("begin",[memory(),snapshot()])
	if plan.has(0):
		for token in plan[0].split(" "):
			await process_frame
			input_token(token)
	await process_frame
	input_token("start" if tag in ["pair","queue","left","care"] else "space")
	for frame in range(0,5400,mode_step):
		if g.mode!="running":break
		if tick and plan.has(tick):
			for token in plan[tick].split(" "):
				await process_frame
				input_token(token)
		if tag in ["queue","gate"] and tick%6==0:natural_aid()
		if tag=="care" and tick==2400:attempts+=1
		if tag=="rotate" and tick and tick%90==0:
			# Follow the three counts visible on the HUD, never accept a swap
			# implicitly. Do not cancel a movement already taking that route.
			var n=g.counts()
			var goal=2 if n[2]>0 else 0 if n[0]>n[1] else 1
			if g.team[3].goal!=goal:
				input_token(str(goal+1))
				if app.hud.relief.box.visible:input_token("esc")
		app._process(mode_step/60.)
		sync_melee()
		if tick%30==0:await process_frame
		if tick%600==0:log_event("clock",[memory(),snapshot()])
	await process_frame
	await process_frame
	log_event("panel",[g.finished(),tick,roundi(g.time*60.),app.hud.ui.visible,app.hud.visible,app.hud.summary.visible,app.hud.summary.is_visible_in_tree(),app.hud.outcome.text])
	verify(g.finished() and tick==roundi(g.time*60.) and tick<=5400 and app.hud.summary.is_visible_in_tree(),"natural settlement")
	verify(aim_errors==0 and g.shot_serial==shots and shots==app.shot_fx.fired,"no firing while travelling + one casing per shot")
	verify(hits==g.door_hits.size() and bad_contact==0,"rig strikes only")
	verify(breach.size()==g.breaches,"breaches")
	verify(shooter_gap<.001,"shooting from the assigned root")
	if tag in ["idle","lens","single"]:
		var trace=[step_trace,exact,near,breach.duplicate(true),g.door_hits.duplicate(true)]
		if comparison.is_empty():comparison=trace
		else:
			for i in trace.size():verify(trace[i]==comparison[i],"grouping and lens "+str(i))
	if tag=="care":verify(g.aid.used==1 and g.aid.completed==1,"natural shoulder treated once")
	if tag=="queue":verify(waiting[2]>0 and waiting[3]>0 and g.finished_work==1,"stair priority and one repair")
	if tag=="gate":verify(g.kits==0 and g.finished_work==2,"two beams paid")
	if tag=="swap":verify(g.history.any(func(order):return order[3]=="relief") and g.team[0].goal==1,"paired relief")
	if tag=="rotate":verify(tick==5400 and g.cursor==72 and g.mode=="won","sustained defence to clock")
	var flashes=app.guards.map(func(a):return a.flashes)
	var fired=g.team.map(func(m):return m.shots)
	var sum={"mode":g.mode,"ticks":tick,"spawn":g.cursor,"stopped":g.stopped,"door":g.door,"opened":first_break,"hits":hits,"breach":breach,"shots":shots,"fired":fired,"flashes":flashes,"ammo":g.team.map(func(m):return m.ammo),"life":g.team.map(func(m):return m.hp),"kits":g.kits,"care":[attempts,g.aid.used,g.aid.completed],"guard_foe":foot,"waiting":waiting,"melee":history.size(),"gap":shooter_gap,"bad_rig":bad_contact,"nodes":memory(),"snapshot":snapshot(),"history":g.history}
	log_event("end",sum)
	print("LIVE NIGHT ",tag," ",JSON.stringify(sum))
	verify(fired==flashes,"every final flash visible")
	# Modal settlement should not pass unrelated keys into the frozen round.
	var prior=ui_state()
	key(KEY_7)
	key(KEY_L)
	key(KEY_H)
	verify(ui_state()==prior and g.power and app.hud.summary.is_visible_in_tree(),"settlement shields map")
	log_event("result_keys",[ui_state(),g.power,app.hud.summary.is_visible_in_tree()])
	if not g.power:key(KEY_L)
	if not app.hud.ui.visible:key(KEY_H)
	await process_frame
	var button=reset_button()
	verify(button!=null and button.is_visible_in_tree(),"reset present")
	if button==null:return
	old=[weakref(g),weakref(app.guards[0]),weakref(app.shot_fx),weakref(app.effects)]
	click(button)
func go():
	await boot()
	var args=OS.get_cmdline_user_args()
	stream="--trace" in args
	var selection=SERIES if "--series" in args else ["idle","lens","single"]
	for a in args:
		if a.begins_with("--only="):selection=Array(a.trim_prefix("--only=").split(","))
	map0=snapshot()
	var count=get_node_count()
	for sample in selection:
		tag=sample
		await play()
		await process_frame
		await process_frame
		await process_frame
		var again=snapshot()
		var retained=old.map(func(item):return item.get_ref()!=null)
		print("LIVE RESET ",tag," ",memory()," ",retained," ",again)
		log_event("reset",[memory(),again,retained])
		verify(again==map0 and app.sim.mode=="ready" and app.hud.ui.is_visible_in_tree() and app.hud.pause.is_visible_in_tree(),"clean deployment")
		verify(not true in retained,"last scene released")
		verify(get_node_count()==count and memory()[1]==0,"node counts")
		if app.sim.mode!="ready":break
	app.queue_free()
	await process_frame
	await process_frame
	print("LIVE NIGHTS: ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
