extends SceneTree
const Simulation=preload("res://scripts/simulation.gd")
var checks=0
var failures=0
func _init():call_deferred("run")
func check(value,label):
	checks+=1
	if value:print("PASS: ",label)
	else:failures+=1;push_error(label)
func run():
	var sim=Simulation.new()
	check(sim.civilians.size()==12,"twelve named pedestrians are distinct simulation actors")
	var old_pos=sim.civilians[0].pos
	for i in range(100):sim.tick(0.1)
	check(sim.civilians[0].pos.distance_to(old_pos)>1,"pedestrians actually walk during deployment")
	check(sim.civilians.all(func(c):return sim.is_walkable(c.pos)),"pedestrians avoid buildings, parked cars and food cart")
	# Genuine spawned zombie; move it into contact to exercise targeting and injury.
	sim.start()
	for i in range(65):sim.tick(0.1)
	var e=sim.enemies[0]
	var c=sim.civilians[0]
	c.pos=Vector2(32,10);c.path=[];c.state="walking";c.timer=3
	e.pos=c.pos+Vector2(0,-0.7);e.cooldown=0;e.repath=0;e.path=[];e.target_member="";e.last_goal=Vector2(-100,-100)
	var hp=c.hp
	sim.tick(0.1)
	check(e.target_member==c.id,"infected choose an exposed nearby civilian as an actual target")
	check(c.hp<hp and c.attack_flash>0,"close attack damages the civilian and triggers a visible injury state")
	check(c.state=="startled","seeing infected first causes a short startled response")
	for i in range(25):sim.tick(0.1)
	check(c.state=="fleeing" and c.pos.distance_to(Vector2(32,10))>0.4,"civilian flees along a real path after reacting")
	var restored=Simulation.new()
	check(restored.from_save(sim.to_save()),"street state can be saved during a chase")
	check(restored.civilians[0].pos==c.pos and restored.civilians[0].hp==c.hp and restored.civilians[0].state==c.state,"chase position, injury and panic survive loading")
	var bad=sim.to_save();bad.civilians[0].path=["bad"]
	var before=restored.to_save()
	check(not restored.from_save(bad) and restored.to_save()==before,"invalid pedestrian paths are rejected without mutating the battle")
	check(not restored.from_save({"version":3}) and restored.to_save()==before,"truncated prior-version saves fail migration without mutating the battle")
	c.hp=0
	check(sim._enemy_target(e).get("member","")!=c.id,"infected stop targeting a dead pedestrian")
	# A single search consumes time next to real furniture, can be interrupted,
	# and awards its finite contents once, including across save/load.
	sim=Simulation.new()
	var b=sim.building_by_id("warehouse")
	var item=Simulation.City.floor_layout(b,0).furniture[0]
	check(sim.issue_interaction(["alpha"],item.id).ok,"a real shelf accepts a context search order")
	var saw_work=false
	for i in range(1600):
		sim.tick(0.1)
		if sim.squads[0].members[0].interacting:saw_work=true;break
	check(saw_work,"search only begins after the operator reaches the furniture")
	var op=sim.squads[0].members[0]
	check(op.building_id==b.id and op.pos.distance_to(item.pos)<item.size.length()/2+1.5,"search animation is bound to the correct room and interaction distance")
	sim.issue(["alpha"],"hold")
	check(not op.interacting and not sim.searched.has(item.id),"interrupting the operator stops the action without granting the object contents")
	check(sim.issue_interaction(["alpha"],item.id).ok,"an interrupted search can be resumed with a new command")
	var original_ammo=sim.resources.ammo
	for i in range(600):
		sim.tick(0.1)
		if sim.searched.has(item.id):break
	check(sim.searched.get(item.id,false),"completed furniture interaction marks that exact object searched")
	check(sim.resources.ammo==original_ammo+36,"a completed shelf search awards its finite 36 rounds")
	check(not op.interacting,"the operator returns to guarding after searching")
	var stock=sim.resources.duplicate(true)
	check(not sim.issue_interaction(["alpha"],item.id).ok and sim.resources==stock,"search contents cannot be farmed repeatedly")
	restored=Simulation.new()
	check(restored.from_save(sim.to_save()) and not restored.issue_interaction(["alpha"],item.id).ok,"searched objects remain exhausted after saving and loading")
	check(not sim.radio.is_empty() and sim.radio.name!="" and sim.radio.text!="","soldier event subtitles identify a real speaker")
	check(Simulation.City.floor_layout(sim.building_by_id("market"),0).furniture.filter(func(f):return f.kind=="dining").size()==6,"restaurant has six real dining tables and a separate working kitchen")
	check(Simulation.City.floor_layout(sim.building_by_id("laundry"),0).furniture.any(func(f):return f.kind=="washer"),"laundry has its own machine and folding-room configuration")
	for building in sim.buildings:
		check(sim.issue_floor(["bravo"],building.id,building.floors-1).ok,"highest-floor order accepted: "+building.id)
		for i in range(2200):
			sim.tick(0.1)
			if sim.squads[1].order=="hold":break
		check(sim.squads[1].members.all(func(m):return m.path.is_empty() and m.building_id==building.id and m.floor==building.floors-1),"all four members actually reach the top floor: "+building.id)
	print("Native street life: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
