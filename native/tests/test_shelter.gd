extends "res://tests/test_grapple.gd"
const G=Night.Tracks.Ground

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		if failures<25:printerr("SHELTER FAIL ",label)

func sample(_case,_frame,_plan):pass

func armed(sim):
	var seats=[]
	for m in sim.team:
		if m.hp<=0. or m.slot<0:continue
		var k=m.goal*2+m.slot
		if k in seats:return false
		seats.append(k)
	return true

func setup_case(tag):
	app.reset()
	g=app.sim
	man=g.team[2]
	if tag in ["hall","up","down","swap"]:
		g.setup_drill(true)
		app.drill=true
		app.toggle()
		key(KEY_F3)
		shift_six()
		key(KEY_J)
		for j in 480:
			g.tick(STEP)
			if man.has("wound") and not man.has("reaction") and not g.hostiles.any(func(e):return e.id==301):break
		check(man.hp==28 and man.wound.side=="R","J contact "+tag)
		if tag=="swap":
			key(KEY_1)
			key(KEY_ENTER)
			check(g.relief.contains(2),"wounded guard exchange")
		else:key(KEY_2 if tag=="hall" else KEY_4)
		for j in 850:
			g.tick(STEP)
			if (tag in ["hall","swap"] and man.point.z>.1) or (tag=="up" and man.point.y<2.4) or (tag=="down" and man.point.y<1.4):break
		key(KEY_BACKSPACE)
		for j in 880:
			if not man.moving:break
			g.tick(STEP)
	else:
		app.drill=false
		g.setup_drill(false)
		app.toggle()
		key(KEY_F3)
		man.hp=76.
		man.wound={"part":"shoulder","side":"L","serial":7}
		key(KEY_2)
		for j in 300:
			g.tick(STEP)
			if man.point.z>3.25:break
		key(KEY_BACKSPACE)
		if tag=="blackout":key(KEY_L)
	app._sync(STEP)
	app._refresh()
	check(man.station<0 and man.slot<0 and not man.moving and g.stair_owner<0,"clear stop "+tag)
	check(not app.hud.treat.disabled and "接近" in app.hud.treat.text and "靠边" in app.hud.treat.text,"forecast "+tag+" "+app.hud.treat.text)
	if tag in ["up","down"]:check(man.point.distance_to(Night.Pace.BASE)>.65 and man.point.distance_to(Night.Pace.TOP)>.65,"off stair")

func cut():
	key(KEY_SPACE)
	var a=g.aid
	var before=[g.time,a.used,a.elapsed,man.point,man.hp,app.care.roll_frame,app.care.band.fraction,app.guards[3].press_weight,app.care.site,g.tracks.steps]
	for code in [KEY_8,KEY_9,KEY_U,KEY_V,KEY_8]:
		key(code)
		app._process(.1)
		app._sync(.1)
		if code==KEY_8:check(app.camera.is_position_in_frustum(app.care.focus),"8 frames hands")
		check(before==[g.time,a.used,a.elapsed,man.point,man.hp,app.care.roll_frame,app.care.band.fraction,app.guards[3].press_weight,app.care.site,g.tracks.steps],"frozen "+str(code))
	var snapshot=g.edits.capture(g)
	app.halt()
	check(a.patient==-1 and a.used==1 and a.packets.back().discarded,"pause cancel open")
	app.revise()
	check(g.edits.capture(g)==snapshot and a.used==1 and not a.packets.back().discarded,"undo open")
	app.revise(true)
	check(a.patient<0 and a.used==1 and man.has("wound"),"redo open")
	app.revise()
	key(KEY_SPACE)

func complete(tag):
	setup_case(tag)
	var a=g.aid
	var doc=g.team[3]
	var start=man.hp
	var side=man.wound.side
	var first_shots=man.shots
	if tag=="left":app.hud.treat.pressed.emit()
	else:key(KEY_Y)
	check(a.patient==2 and not a.site.is_empty(),"call "+tag)
	if a.patient<0:return
	var p=a.site
	var first=-1
	var second=-1
	var opened=-1
	var completed=-1
	var resume=-1
	var n=0
	var closest=INF
	var jump=0.
	var peak=Vector2.ZERO
	var lean=0.
	var guard=0.
	var prior=[man.point,doc.point]
	var invalid=0
	var count=0
	var owners=0
	var prev=-1
	var end=0
	for tick in range(1,3101):
		g.tick(STEP)
		end=tick
		if tick%6==0 or a.elapsed>0.:app._sync(STEP)
		if g.stair_owner>=0 and prev!=g.stair_owner:owners+=1
		prev=g.stair_owner
		if not armed(g):invalid+=1
		var pts=[man.point,doc.point]
		closest=minf(closest,man.point.distance_to(doc.point))
		for j in 2:jump=maxf(jump,pts[j].distance_to(prior[j]))
		prior=pts
		if man.point.distance_to(p.origin)<.001 and not man.moving and first<0:first=tick
		if doc.point.distance_to(p.dock)<.001 and not doc.moving and second<0:second=tick
		if man.station<0 and man.shots!=first_shots:invalid+=1
		if a.patient>=0 and man.station!=-1:invalid+=1
		if a.elapsed>0.:
			n+=1
			if not a.space.clear_line(doc.point,man.point) or absf(doc.point.y-man.point.y)>.01 or doc.point.distance_to(man.point)>.75:invalid+=1
			if man.hp!=start or a.used!=int(n>=81):invalid+=1
			if n==92 and tag in ["hall","down","left"]:cut()
			if n in [37,110,178]:
				check(app.guards[3].stowed_rifle.visible and not app.guards[3].weapon.visible,"stow")
				check(app.care.band.side==side,"wound side")
			if n in range(102,185) and app.care.contact.size()==2:
				count+=1
				peak=peak.max(Vector2(app.care.contact.L,app.care.contact.R))
		if a.used>0 and opened<0:opened=tick
		if a.completed>0 and completed<0:completed=tick
		lean=maxf(lean,app.guards[3].press_weight)
		guard=maxf(guard,app.guards[2].guard_weight)
		sample(tag,tick,p)
		if man.station>=0 and resume<0:resume=tick
		if a.patient<0 and not man.moving and not doc.moving and not man.has("resume_post"):break
	app._sync(STEP)
	print("COVER ",tag," ",p.name," ticks ",[first,second,opened,completed,resume,end]," prediction ",[p.first,p.second]," gap ",closest," jump ",jump," contact ",peak," invalid ",invalid," posts ",[man.station,doc.station]," owner changes ",owners," note ",g.last_notice)
	check(first==p.first and second-first==p.second,"approach "+tag)
	check(opened-second==80 and completed-second==214,"open & heal clock "+tag)
	check(a.completed==1 and a.used==1 and a.stocked()==2 and a.packets.size()==1 and man.hp==minf(start+24.,100.) and not man.has("wound"),"single spend and recovery "+tag)
	check(count==83 and peak.x<.015 and peak.y<.015 and guard>.98 and lean>.98,"pressure "+tag)
	check(invalid==0 and jump<.13 and closest>.575 and g.stair_owner<0,"no crossing "+tag)
	check(doc.station==0 and doc.slot==1 and man.station==2 and resume>=completed and app.guards[3].weapon.visible,"return "+tag)
	check(app.care.band!=null and app.care.band.visible and app.care.band.skin==app.guards[2].outfit.take.skin,"attached "+tag)
	if tag=="down":check(owners==3,"three flight traversals")
	return [first,second,completed,end,man.hp,doc.point,man.point]

func fixture():
	var s=Night.new()
	s.schedule.clear()
	s.toggle()
	var m=s.team[2]
	m.hp=76.
	m.wound={"side":"R","part":"shoulder","serial":7}
	s.assign(2,1)
	while m.point.z<.08:s.tick(STEP)
	s.halt(2)
	return s

func cancel(why):
	var s=fixture()
	var a=s.aid
	var m=s.team[2]
	var doc=s.team[3]
	check(a.request(s,2),"request "+why)
	if a.patient<0:return
	var mark={"enroute":.0,"patient":1.65,"opened":1.45,"sealed":.98,"hit":1.92,"medic":1.74,"dead":.57,"floor":2.,"halt":.91}[why]
	for i in 1600:
		s.tick(STEP)
		if (mark==0. and i==12) or (mark>0. and a.elapsed>=mark):break
	var alive=m.hp
	match why:
		"patient","enroute":check(s.assign(2,1),"patient new order "+why)
		"hit":m.last_hit=15
		"medic":doc.last_hit=15
		"dead":doc.hp=0.
		"floor":Night.place(doc,doc.point+Vector3.DOWN*Night.H)
		"halt":s.halt(2)
		_:check(s.assign(3,3),"medic new order")
	for j in 1700:
		s.tick(STEP)
		if a.patient<0 and not doc.moving and not m.moving and not m.has("resume_post"):break
	check(a.patient<0 and a.site.is_empty() and a.completed==0 and a.used==int(mark>=1.35) and a.stocked()==3-a.used and m.has("wound") and m.hp==alive and not m.interacting and not doc.interacting,"interrupted "+why)
	if why in ["enroute","patient"]:check(m.station==1,"redirected "+why)
	check(armed(s) and s.stair_owner<0,"clear route "+why)
	print("COVER cancel ",why," ",[a.used,m.station,doc.station,m.hp])

func threats():
	var s=fixture()
	var a=s.aid
	var e=s.spawn(1,80)
	e.stage="landing"
	Night.place(e,s.team[2].point+Vector3.BACK*.54)
	check(not a.request(s,2) and a.patient<0 and a.used==0 and "近敌" in s.last_notice,"danger feedback")
	s.hostiles.clear()
	check(a.request(s,2),"clear after danger")
	check(not s.assign(1,2) and s.team[1].station==1,"third through reserved lane")
	s.toggle()
	var snapshot=s.edits.capture(s)
	s.halt(2)
	s.edits.record(s,snapshot)
	check(s.edits.change(s,false) and s.aid.patient==2 and s.aid.used==0 and s.edits.capture(s)==snapshot,"undo before opening")
	check(s.edits.change(s,true) and s.aid.patient==-1 and s.aid.used==0,"redo before opening")
	s.toggle()
	s.halt(2)
	check(s.assign(1,2),"released lane")
	s=fixture()
	a=s.aid
	var plan=a.space.plan(s,2,true)
	Night.place(s.team[1],plan.dock)
	var fresh=a.space.plan(s,2,true)
	check(fresh.has("reason") or fresh.dock!=plan.dock,"blocked side replans")
	s=fixture()
	a=s.aid
	check(a.request(s,2),"takeover setup")
	for j in 1100:
		s.tick(STEP)
		if a.elapsed>=1.77:break
	var doc=s.team[3]
	check(doc.slot==-1 and s.seat_open(1,0,1),"home seat actually released")
	check(s.assign(1,0,"",1),"real replacement")
	for j in 1700:
		s.tick(STEP)
		if a.patient<0 and not doc.moving and not s.team[2].moving and not s.team[2].has("resume_post"):break
	check(s.team[1].station==0 and s.team[1].slot==1 and doc.station>=0 and doc.station!=0 and s.team[2].station==2 and s.team[2].slot==0 and armed(s),"home taken fallback")
	print("COVER replacement ",doc.station," ",doc.slot)

func moving_hit():
	var s=Night.new()
	s.setup_drill(true)
	s.toggle()
	s.practice_stairs(false)
	for j in 88:s.tick(STEP)
	s.team[2].gait="crouch"
	s.assign(2,3)
	var m=s.team[2]
	for j in 8:
		s.tick(STEP)
		if m.hp<100:break
	check(m.moving and m.hp==76. and m.has("wound"),"live midroute hit")
	print("COVER moving hit ",s.time," ",m.hp," ",m.point)
	s.halt(2)
	check(m.station==-1 and not s.aid.request(s,2),"reacting guard cannot dress")

func run():
	AudioServer.set_bus_mute(0,true)
	for reason in ["enroute","patient","sealed","opened","hit","medic","dead","floor","halt"]:cancel(reason)
	threats()
	moving_hit()
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	for tag in ["hall","up","down","swap"]:complete(tag)
	var lit=complete("left")
	var dark=complete("blackout")
	check(lit!=null and lit==dark,"power and ordinary battle")
	print("SHELTER: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(int(failures>0))
