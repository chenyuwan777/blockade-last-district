extends SceneTree
const Sim=preload("res://scripts/simulation.gd")
const Rules=preload("res://scripts/command_rules.gd")
var failures=0
var checks=0
func _initialize():call_deferred("run")
func check(value,label):
	checks+=1
	if not value:failures+=1;push_error(label)
	else:print("PASS: ",label)
func run():
	var sim=Sim.new();var ids=["alpha","bravo","charlie"]
	var state=sim.to_save()
	for kind in Rules.LABELS:
		if kind!="interact":sim.command_availability(ids,kind)
	check(sim.to_save()==state,"availability is read-only for all command types")
	check(not sim.command_availability(ids,"heal").ok and not sim.issue(ids,"heal").ok,"healthy squads disable healing and reject the same shortcut")
	sim.squads[0].members[3].hp-=45;sim._update_totals(sim.squads[0])
	var available=sim.command_availability(ids,"heal")
	check(available.ok and available.wounded==1 and available.cost==1 and available.rejected.size()==2,"healing preview counts actual living wounded and per-squad kit costs")
	var reply=sim.issue(ids,"heal")
	check(reply.ok and reply.accepted==["alpha"] and reply.rejected.size()==2 and reply.details.size()==3,"mixed eligibility returns per-team acceptance and failure reasons")
	check(not sim.command_availability(["alpha"],"heal").ok,"healing cannot be restarted indefinitely")
	for i in range(30):sim.tick(0.1)
	check(sim.squads[0].medkits==1 and Rules.presentation(sim,sim.squads[0]).event_member=="alpha_3","wound event points to the actual remaining injured member")
	sim.squads[0].members[3].hp=sim.squads[0].members[3].max_hp;sim._update_totals(sim.squads[0])
	check(Rules.presentation(sim,sim.squads[0]).event=="","wound event disappears after health is restored")
	sim.reset()
	var deploy=sim.issue_floor(ids,"apartments",1)
	check(deploy.accepted.size()==2 and deploy.rejected==["charlie"] and "窗位" in deploy.message,"floor reservations produce explicit partial success without overbooking")
	sim.reset();var squad=sim.squads[0]
	sim.issue(["alpha"],"move",Vector2(32,44));sim.issue(["alpha"],"move",Vector2(64,44),"",true)
	sim.issue(["alpha"],"face",Vector2(32,20),"",true)
	check(squad.queue.size()==2 and squad.order=="move","Shift-facing appends without clearing active movement or earlier queue")
	var order=squad.order;var path=squad.members[0].path.duplicate();var queued=squad.queue.duplicate(true)
	check(not sim.cancel_queued("alpha",0).ok and squad.queue==queued,"queue cancellation requires a pause")
	sim.paused=true
	check(sim.cancel_queued("alpha",0).ok and squad.queue.size()==1 and squad.queue[0].kind=="face" and squad.order==order and squad.members[0].path==path,"cancel removes exactly the chosen queued item and preserves active paths")
	var bad=sim.building_by_id("apartments").pos
	check(not sim.issue(["alpha"],"move",bad).ok and squad.queue.size()==1,"a rejected replacement cannot erase existing queued orders")
	sim.reset();squad=sim.squads[0]
	sim.issue(["alpha"],"move",Vector2(32,44));sim.issue_floor(["alpha"],"apartments",1,true)
	sim.issue(["alpha"],"move",Vector2(64,44),"",true)
	sim.issue_floor(["bravo","charlie"],"apartments",1)
	sim._complete_order(squad)
	check(squad.order=="move" and squad.target==Vector2(64,44) and sim.log.any(func(t):return "窗位" in t and "取消" in t),"queued capacity is rechecked on execution; invalid order is explained and next valid order continues")
	sim.reset();squad=sim.squads[0]
	sim.issue(["alpha"],"move",Vector2(32,44));sim.issue(["alpha"],"repair",Vector2.ZERO,"power",true)
	sim.resources.parts=0;sim._complete_order(squad)
	check(squad.order=="hold" and Rules.presentation(sim,squad).action.begins_with("中断"),"last queued failure remains visible in the squad card")
	sim.reset();squad=sim.squads[0]
	sim.issue_floor(["alpha"],"apartments",1)
	var stair_seen=false
	for i in range(1000):
		sim.tick(0.1)
		if Rules.presentation(sim,squad).action.begins_with("正在上楼"):stair_seen=true
		if squad.order=="hold":break
	var presentation=Rules.presentation(sim,squad)
	check(stair_seen and presentation.action=="4 人已驻窗" and "2F" in presentation.location,"card follows real transit, stair travel and four completed window positions")
	print("Native command feedback: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
