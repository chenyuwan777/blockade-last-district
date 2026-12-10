extends SceneTree
const Sim=preload("res://scripts/simulation.gd")
const Escort=preload("res://scripts/escort_scenario.gd")
var failures=0
var checks=0
func _init():call_deferred("run")
func check(value,label):
	checks+=1
	if value:print("PASS: ",label)
	else:failures+=1;push_error(label)
func fixture():
	var sim=Sim.new();Escort.setup(sim);return sim
func run():
	AudioServer.set_bus_mute(0,true)
	var sim=fixture()
	check(sim.squads.all(func(s):return s.members.size()==4 and s.members.all(func(m):return m.hp==m.max_hp)),"new escort begins with exactly four healthy members in every squad")
	check(sim.civilians.size()==3 and sim.civilians.all(func(c):return not c.rescued and sim.is_walkable(c.pos)),"three actual civilians wait at walkable clinic positions")
	var stationary=sim.to_save()
	for i in range(50):sim.tick(0.1)
	check(sim.civilians==stationary.civilians and sim.time==0,"deployment time does not start or move escort civilians")
	sim.start();sim.issue(["alpha"],"move",Vector2(48,44))
	var max_step=0.0;var furthest=0.0;var originals=sim.civilians.map(func(c):return c.pos)
	for frame in range(250):
		var before=sim.civilians.map(func(c):return c.pos)
		sim.tick(0.1)
		for i in range(3):
			max_step=maxf(max_step,before[i].distance_to(sim.civilians[i].pos))
			furthest=maxf(furthest,originals[i].distance_to(sim.civilians[i].pos))
	check(max_step<=0.186 and furthest>5,"civilians actually cross the street at walking speed without teleporting")
	check(sim.mission.escort.spawn_index==1 and sim.wave==1,"the first live infection encounter uses the actual spawn system")
	check(sim.mission.rescued==0 and sim.phase=="combat","arriving early does not fabricate success before the pickup window")
	var restored=Sim.new();check(restored.from_save(sim.to_save()),"escort state restores through the normal validated save path")
	check(restored.mission.escort==sim.mission.escort and restored.civilians==sim.civilians,"load preserves escort timers, spawn index, actual positions and movement paths")
	for i in range(25):sim.tick(0.1);restored.tick(0.1)
	check(restored.to_save()==sim.to_save(),"loaded escort evolves exactly as uninterrupted simulation")
	var original=restored.to_save();var bad=sim.to_save();bad.mission.escort.spawn_index=9
	check(not restored.from_save(bad) and restored.to_save()==original,"bad encounter cursor is rejected without mutating the current action")
	bad=sim.to_save();bad.mission.escort.delivered=3
	check(not restored.from_save(bad) and restored.to_save()==original,"save cannot award unearned civilian arrivals")
	bad=sim.to_save();bad.mission.escort=null
	check(not restored.from_save(bad) and restored.to_save()==original,"truncated escort metadata is rejected atomically")
	# Guarded run: existing combat and orders, no scripted outcome or invulnerability.
	for i in range(1000):
		sim.tick(0.1)
		if sim.phase in ["victory","defeat"]:break
	print("ESCORT RUN ",sim.phase," time=",sim.time," civilians=",sim.civilians.map(func(c):return [c.hp,c.pos,c.task]))
	check(sim.phase=="victory" and sim.mission.rescued==3,"a protected clinic-to-junction run actually delivers all three residents")
	check(sim.time>=90 and sim.time<=120 and sim.civilians.all(func(c):return c.pos.distance_to(Escort.ARRIVAL)<=2.2),"pickup occurs only in the stated window at physical arrival positions")
	var failed=fixture();failed.start()
	failed.civilians[0].hp=0;failed.tick(0.1)
	check(failed.phase=="defeat" and failed.mission.rescued==0,"civilian death fails the escort with no fabricated rescue credit")
	var absent=fixture();absent.start()
	for squad in absent.squads:
		for m in squad.members:m.pos=Vector2(8,8);m.path.clear()
	var initial=absent.civilians.map(func(c):return c.pos)
	for i in range(20):absent.tick(0.1)
	check(absent.civilians.map(func(c):return c.pos)==initial,"civilians wait when no escort is within sight and follow range")
	var legacy=Sim.new();check(legacy.from_save(Sim.new().to_save()) and not legacy.mission.has("escort"),"standard action saves remain compatible and do not acquire trial objectives")
	# Real attack -> casualty -> medical aid. Only encounter positioning is fixed;
	# health loss comes from the ordinary infected attack code.
	var combat=Sim.new();combat.start();combat._wave_at=9999
	var casualty=combat.squads[0].members[0];casualty.pos=Vector2(30,44)
	combat._pending.append({"type":"walker","pos":Vector2(30.8,44),"trait":"none"});combat._spawn_logic(.1)
	combat._tick_enemies(.1)
	check(casualty.hp<casualty.max_hp and combat.enemies[0].target_member==casualty.id,"normal infected contact produces the named casualty, not scripted HP subtraction")
	combat.enemies.clear();combat.squads[2].members[0].pos=Vector2(33,44)
	check(combat.issue_aid(["charlie"],casualty.id).ok,"normal combat casualty can enter the same cross-squad medical flow")
	for i in range(300):
		combat.tick(.05)
		if combat.squads[2].order=="hold":break
	check(casualty.hp==casualty.max_hp and combat.squads[2].medkits==2,"real attack damage is treated through completed care using one provider kit")
	print("Native escort: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
