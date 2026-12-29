extends "res://tests/test_eyes.gd"
## Fixed-clock water, live M drill, no framebuffer or user saves.
const Rain=Night.Rain
const Pane=Night.Pane
const Solids=preload("res://hold/solids.gd")
const Ground=Night.Tracks.Ground
var g
var rain
var view
var shot
var sealed_drops=0
var transfer=[]
var unoccupied

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		printerr("RAIN FAIL ",msg)

func report(label):
	var hits={}
	for key in rain.films:
		var film=rain.films[key]
		hits[key]=[film.hits,film.wet.size()]
	print("RAIN ",label," admitted ",rain.admitted," hits/cells ",hits," boots ",g.tracks.state(1).water)

func geometry():
	var r=Rain.new()
	var probes=[
		[Vector2(4.055,1.17),Vector3(0,-5,-1),"sill",.7865],
		[Vector2(4.055,1.47),Vector3(-.3,-.5,-11.),"table",.853182],
		[Vector2(4.055,1.38),Vector3(.3,-1.,-8.),"chair",.4925],
		# These two trajectories straddle the inside lip at z=5.793.
		[Vector2(4.055,1.17),Vector3(0,-5,-2.4),"sill",.7865],
		[Vector2(4.055,1.17),Vector3(0,-5,-2.5),"wood",.009]]
	for entry in probes:
		var d=r.trace(entry[0],entry[1],false)
		check(d!=null and d.surface==entry[2],"first receiver "+entry[2])
		if d==null:continue
		check(absf(d.end.y-Night.H-entry[3])<.00001,"receiver height")
		check(r.films[entry[2]].area.has_point(Vector2(d.end.x,d.end.z)),"receiver footprint")
		check(Rain.position_at(d.origin,d.velocity,d.duration).distance_to(d.end)<.00001,"ballistic endpoint")
	var seam=r.trace(Vector2(4.112715,1.453746),Vector3(.152741,-3.097028,-1.487901),false)
	check(seam.part=="seam" and seam.end.y<Ground.WOOD_TOP and absf(seam.end.z-5.503)<.00001,"drop meets plank edge below seam")
	var above=Vector2(4.055,1.451)
	check(not Pane.BOARD.has_point(above) and r.trace(above,Vector3(0,-3,-3),true)==null,"crossing 50 mm board edge after clearing glass plane")
	check(r.trace(above,Vector3(0,-.5,-6),true)!=null,"shallower arc clears top")
	check(r.trace(Pane.AIM,Vector3(0,-1.,1.),false)==null,"outward wind")
	var cap=Vector3(above.x,above.y+Pane.H,Pane.Z)
	check(r.wet_board(cap,Vector3(0,-3,-3)),"clip top after passing the glass")
	check(r.timber.spreading.back()[0].y>Rain.Board.HALF.y and r.timber.area.has_point(r.timber.spreading.back()[0]),"unrolled top edge coordinates")
	check(not r.wet_board(cap,Vector3(0,-.5,-6)) and r.timber.hits==1,"miss timber above")
	var face=Vector3(Pane.AIM.x,Pane.H+Pane.AIM.y,Pane.Z)
	check(r.wet_board(face,Vector3(0,-.5,-6)) and r.timber.spreading.back()[0].y<Rain.Board.HALF.y,"wet street face")
	var intact=Pane.new()
	intact.board()
	var covered=Rain.new()
	for i in 90:covered.tick(intact,STEP)
	check(covered.timber.hits==0 and covered.admitted==0,"glass shields the timber")
	var p=Pane.new()
	p.hit(Pane.AIM,"1")
	p.hit(Pane.AIM,"2")
	var left=Rain.new()
	var right=Rain.new()
	left.wind.x=-.77
	right.wind.x=.77
	for i in 180:
		left.tick(p,STEP)
		right.tick(p,STEP)
	check(not left.flights.is_empty() and not right.flights.is_empty(),"two live wind fields")
	check(left.flights.all(func(d):return d.end.x<d.origin.x) and right.flights.all(func(d):return d.end.x>d.origin.x),"wind deflects travel")
	var shut=Rain.new()
	shut.wind=Vector2(.43,1.)
	for i in 120:shut.tick(p,STEP)
	check(shut.admitted==0 and shut.flights.is_empty(),"no ingress into an outward wind")

func one_foot():
	var sim=Night.new()
	var boots=sim.team[1].feet.boots
	var film=sim.rain.films.wood
	var toe=boots[0].frame*Vector3(.027,0.,Ground.row_z(11))
	var at=Vector2(toe.x,toe.z)
	film.land(at)
	film.advance(.1)
	var core=film.wet.size()
	for i in 3:film.advance(.1)
	check(film.wet.size()>core and film.value(at)>.3,"wet patch spreads")
	var airborne=boots[0].frame
	airborne.origin.y+=.027
	sim.tracks.touch(1,0,airborne,"walk",{})
	check(sim.tracks.state(1).water==[0.,0.] and sim.tracks.steps==0,"no hovering transfer")
	sim.tracks.standing(1,boots)
	var wet=sim.tracks.state(1).water
	check(wet[0]>.4 and wet[1]==0. and sim.tracks.prints.is_empty() and sim.tracks.steps==0,"only stationary left forefoot takes up water")
	for side in 2:
		sim.tracks.contact(1,side,Vector3(3.+.25*side,Night.H,4.11),0.,"walk",sim.pane)
	check(sim.tracks.prints.size()==1 and sim.tracks.prints[0].foot==0,"one wet impression, no mirrored stamp")
	var partial=sim.tracks.prints[0].rows
	check(partial.size()>0 and partial.size()<12 and partial.all(func(row):return row[0]>=6),"dry heel does not stamp after touching a wet spot with the toe")
	for i in 8:sim.tracks.contact(1,0,Vector3(2.7,Night.H,3.9),.1,"walk",sim.pane)
	check(wet[0]==0. and wet[1]==0.,"finite transfer")
	var table=sim.rain.films.table
	table.land(Pane.TABLE.get_center())
	table.advance(.1)
	check(table.value(Pane.TABLE.get_center())>.2 and film.value(Pane.TABLE.get_center())==0.,"no rain through the table")
	var load=film.value(at)
	for i in 45:film.advance(.1)
	check(film.value(at)>0. and film.value(at)<load,"gradual evaporation")
	for i in 500:film.advance(.1)
	check(film.wet.is_empty() and film.value(at)==0.,"no permanent wet pixels")

func advance(n):
	for j in n:
		g.tick(STEP)
		if unoccupied!=null:unoccupied.tick(g.pane,STEP)
	app._sync(STEP)

func compare_furniture():
	# Compare the same real arrivals during the low breach. Include drops
	# still travelling to the table or chair when the snapshot is taken.
	var suit=rain.gear[1]
	check(unoccupied.admitted==rain.admitted and unoccupied.cursor==rain.cursor,"same wind and opening")
	for name in ["table","chair"]:
		var totals=[]
		for field in [rain,unoccupied]:
			var count=field.films[name].hits
			for drop in field.flights:
				if drop.surface==name:count+=1
			totals.append(count)
		print("RAIN ",name," occupied/empty ",totals," stopped by guard ",suit.intercepted[name])
		check(suit.intercepted[name]>0 and totals[0]+suit.intercepted[name]==totals[1],"covered "+name+" gets no duplicate water")
	unoccupied=null

func snapshot():
	var result=[g.time,rain.clock,rain.admitted,rain.cursor,rain.flights.duplicate(true),rain.impacts.duplicate(true),
		rain.timber.hits,rain.timber.revision,rain.timber.cells.duplicate(),rain.timber.spreading.duplicate(true),
		g.kits,g.pane.revision,g.tracks.revision,g.tracks.state(1).water.duplicate(),g.tracks.state(1).lugs.duplicate(true),g.tracks.steps,view.last_time,
		view.streaks.visible_instance_count,view.beads.visible_instance_count]
	for film in rain.films.values():
		result.append([film.revision,film.cells.duplicate(),film.spreading.duplicate(true)])
	return result

func pause_and_switch():
	key(KEY_SPACE)
	var frozen=snapshot()
	for code in [KEY_7,KEY_5,KEY_8,KEY_U,KEY_5]:
		key(code)
		for j in 3:
			app._process(.18)
			app._sync(STEP)
		check(snapshot()==frozen,"no water or time changes on cut "+str(code))
		check(view.visible==not app.lower,"rain follows floor visibility")
	key(KEY_SPACE)

func fixed_view(label):
	key(KEY_5)
	check(app.camera.global_transform.is_equal_approx(shot),"fixed 5 "+label)
	for p in [Vector3(4.055,Night.H+1.19,5.97),Vector3(4.28,Night.H+.787,5.84),Vector3(3.948,Night.H+.009,5.54)]:
		check(app.camera.is_position_in_frustum(p),"sash, sill and shoes "+label)
	report(label)

func verify_surfaces():
	check(view.surfaces.size()==9,"wall, floor, seat, linen, sill, metal, chair, woodwork and ceramics bound")
	for label in rain.films:
		var f=rain.films[label]
		if label=="wall":
			var field=Rain.new()
			var drop=field.trace(Vector2(3.11,2.2),Vector3(0.,-.82,-11.),false)
			check(drop.surface=="wall" and absf(drop.end.z-.393)<.00001,"spray reaches crosswall")
			field.flights.append(drop)
			for i in 42:field.tick(Pane.new(),STEP)
			check(field.films.wall.value(Rain.coordinates("wall",drop.end))>.1 and field.films.ware.hits==0,"plaster receives water once")
		elif label=="joinery":
			var field=Rain.new()
			var drop=field.trace(Vector2(4.030916,2.261912),Vector3(1.247713,-.72931,-10.589802),false)
			check(drop.surface=="joinery" and drop.part=="cabinet","sideboard intercepts spray")
			field.flights.append(drop)
			for i in 42:field.tick(Pane.new(),STEP)
			var mark=Rain.coordinates(drop.surface,drop.end)
			check(field.films.joinery.value(mark)>.1 and field.films.ware.hits==0,"wet cabinet, dry tableware")
			check(field.films.joinery.value(mark-Vector2(0,.22))==0.,"vertical cabinet position retained")
		elif label=="ware":
			# A small breach need not expose a particular cup. Check a
			# deterministic arc through the full opening independently.
			var field=Rain.new()
			var drop=field.trace(Vector2(4.,1.57),Vector3(0.,-.56,-11.),false)
			check(drop.surface=="ware","fruit intercepts before linen")
			field.flights.append(drop)
			for i in 42:field.tick(Pane.new(),STEP)
			check(field.films.ware.hits==1 and not field.films.ware.wet.is_empty() and field.films.table.hits==0,"only crockery takes the water")
		else:check(f.hits>0 and not f.wet.is_empty(),label+" catches actual ingress")
		if not view.surfaces.has(label):continue
		var mat=view.surfaces[label]
		check(view.maps[label]==mat.get_shader_parameter("rain_film") and view.revisions[label]==f.revision,"live moisture bound "+label)
		check(absf(mat.get_shader_parameter("rain_band").x-f.height)<.0001 and view.maps[label].get_width()==f.size.x,"correct map and elevation")
		var data=f.image()
		var mismatch=0.
		for index in f.wet:
			var cell=Vector2i(index%f.size.x,index/f.size.x)
			var p=f.area.position+(Vector2(cell)+Vector2(.5,.5))/f.scale
			mismatch=maxf(mismatch,absf(f.value(p)-data.get_pixelv(cell).r))
		check(mismatch<.0041,"contact and uploaded field agree "+label)
	check(view.streaks.visible_instance_count>0 and view.beads.visible_instance_count>0,"visible rain batches")
	check(view.surfaces.wood!=app.weather.finishes[1] and view.surfaces.wood.get_shader_parameter("kind")==1,"private wood material retains original relief")
	for j in 2:
		var boot=hero.outfit.treads[j]
		check(boot!=hero.outfit.treads[1-j] and boot!=app.guards[0].outfit.treads[j],"independent tread materials")
		check(absf(boot.get_shader_parameter("sole_water")-g.tracks.state(1).water[j])<.001 and g.tracks.state(1).water[j]>.35,"rubber wetness "+str(j))
		check(boot.get_shader_parameter("bars")==g.tracks.state(1).lugs[j],"per-bar wetness to visible outsole")
		check(app.guards[0].outfit.treads[j].get_shader_parameter("sole_water")==0.,"west post dry")

func open_ray(slot):
	var from=Night.DEST[1][slot]+Vector3.UP*1.44
	var hole=Vector3(from.x,Night.H+Pane.AIM.y,Pane.Z)
	return g.pane.ray(from,from.lerp(hole,2.))=="open"

func drill():
	key(KEY_M)
	app.toggle()
	g=app.sim
	rain=g.rain
	man=g.team[1]
	hero=app.guards[1]
	view=app.weather.ingress
	key(KEY_F2)
	key(KEY_5)
	shot=app.camera.global_transform
	unoccupied=Rain.new()
	unoccupied.wind=rain.wind
	advance(16*60)
	fixed_view("intact")
	check(g.pane.phase==0 and rain.admitted==0 and rain.flights.is_empty(),"intact glass")
	advance(7*60)
	fixed_view("first crack")
	check(g.pane.phase==1 and rain.admitted==0 and rain.films.values().all(func(f):return f.hits==0),"a crack does not leak")
	advance(2*60)
	fixed_view("opening")
	check(g.pane.phase==2 and rain.admitted>0 and open_ray(0),"drill breach")
	for drop in rain.flights:
		var p=Vector2(drop.origin.x,drop.origin.y-Night.H)
		check(g.pane.material_at(p)=="open","every flight starts in a real missing polygon")
	pause_and_switch()
	advance(5*60)
	verify_surfaces()
	var glass=app.effects.shard_nodes.duplicate()
	var light=app.weather.window_fill.light_energy
	check(rain.timber.hits==0 and app.effects.panel_view.film_map==null,"stored panel dry")
	key(KEY_T)
	for i in range(1,98):
		advance(1)
		if i==37:
			fixed_view("lifting")
			compare_furniture()
		if i<97:check(open_ray(0) and g.kits==2 and not g.pane.boarded,"no early seal "+str(i))
	fixed_view("latched")
	check(g.pane.boarded and g.kits==1 and g.finished_work==1 and not open_ray(0) and open_ray(1),"97th step closes only right aperture")
	check(app.weather.window_fill.light_energy<light and rain.revision==g.pane.revision,"same-step sunlight and ingress")
	check(g.tracks.steps==0 and not rain.films.wood.wet.is_empty(),"standing in rain creates no stamps")
	# Replay identical incoming samples with the same hole, leaving out
	# only the panel. Compare equal windows of simulated time.
	var opening=Pane.new()
	opening.hit(g.pane.point,"first")
	opening.hit(g.pane.point,"second")
	var uncovered=Rain.new()
	uncovered.wind=rain.wind
	uncovered.clock=rain.clock
	uncovered.cursor=rain.cursor
	uncovered.pulses=rain.pulses
	var before=rain.admitted
	var initial=rain.films.wood.cells.duplicate()
	var hits=rain.films.wood.hits
	key(KEY_3)
	key(KEY_U)
	check(app.foot_view and g.selected==1,"F2 returns to the stairs with U")
	for j in 125:
		advance(1)
		uncovered.tick(opening,STEP)
		for d in rain.flights:
			if d.age>STEP*.5:continue
			sealed_drops+=1
			var p=Vector2(d.origin.x,d.origin.y-Night.H)
			check(not Pane.BOARD.has_point(p) and g.pane.material_at(p)=="open" and not Rain.hits_board(d.origin,d.velocity),"no new water through timber")
		if j==21:
			pause_and_switch()
			key(KEY_U)
		if j<50:check(app.camera.is_position_in_frustum(man.feet.boots[0].frame.origin),"U tracks loaded foot")
	var panel=app.effects.panel_view
	var film=rain.timber
	print("RAIN panel intercepted ",film.hits," wet cells ",film.wet.size())
	check(film.hits>0 and not film.wet.is_empty() and film.value(Vector2(.58,0))==0.,"wood only wets below the breach")
	var shared=Solids.surfaces[Solids.WOOD]
	var wood=panel.timber.moving_finishes[shared]
	check(panel.film_map!=null and panel.film_revision==film.revision and wood.get_shader_parameter("rain_film")==panel.film_map,"wood moisture uploaded")
	check(shared.get_shader_parameter("rain_film")==null and panel.timber.moving_finishes[Solids.surfaces[Solids.METAL]].get_shader_parameter("rain_film")==null,"no wet hardware or shared wood")
	var panel_hits=film.hits
	var water=0.
	for v in film.cells:water+=v
	for mark in g.tracks.prints:
		if mark.person==1 and mark.wet>0.:transfer.append([mark.foot,mark.wet])
	check(transfer.size()>=4 and transfer[0][0]!=transfer[1][0] and transfer.back()[1]<transfer.front()[1],"alternating, fading retreat prints")
	check(sealed_drops>0 and sealed_drops==rain.admitted-before and sealed_drops<uncovered.admitted*.6 and uncovered.cursor==rain.cursor,"residual spray only through exposed gap")
	check(glass==app.effects.shard_nodes and g.pane.phase==2 and g.kits==1,"old shards retained and no second charge")
	var drying=0
	for k in initial.size():
		if initial[k]>.14 and initial[k]>rain.films.wood.cells[k]+.028 and rain.films.wood.cells[k]>0.:drying+=1
	check(drying>10 and rain.films.wood.hits>=hits,"old wet cells dry in the rain shadow")
	print("RAIN open/latched admissions ",[uncovered.admitted,sealed_drops]," drying cells ",drying," wet retreat ",transfer)
	rain.wind=Vector2(0.,1.)
	advance(72)
	var count=rain.admitted
	var total=rain.films.wood.hits
	advance(240)
	check(rain.admitted==count and rain.films.wood.hits==total and view.streaks.visible_instance_count==0,"outward wind, flights drained")
	var remaining=0.
	for v in film.cells:remaining+=v
	check(panel_hits==film.hits and remaining>0. and remaining<water,"wet board dries without new exposure")
	app.reset()
	check(app.sim.rain.timber.hits==0 and app.effects.panel_view.film_map==null,"panel reset")
	check(app.sim.rain!=rain and view.source==app.sim.rain and view.beads.visible_instance_count==0 and app.sim.rain.films.values().all(func(f):return f.wet.is_empty()),"new round no ghost water")

func run():
	AudioServer.set_bus_mute(0,true)
	geometry()
	one_foot()
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	drill()
	print("SOUTH RAIN: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
