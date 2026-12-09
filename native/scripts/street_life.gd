extends RefCounted
const City=preload("res://scripts/world_data.gd")

static func create(sim) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var names=["餐车老板","上班族","快递员","药房店员","修车师傅","便利店店员","街坊","餐厅服务员","居民","清洁工","洗衣店顾客","老人"]
	for i in range(City.civilian_spawns().size()):
		var p=sim._nearest_walkable(City.civilian_spawns()[i])
		result.append({"id":"c_%d"%i,"name":names[i],"pos":p,"home":p,"heading":0.0,"hp":60.0,"max_hp":60.0,"building_id":"","floor":0,"elevation":0.0,"path":[],"path_heights":[],"state":"walking","timer":float(i)*0.31,"panic":0.0,"speed":1.05,"run_speed":1.85 if i==11 else 2.8+float(i%3)*0.14,"attack_flash":0.0,"rescued":false,"surface":"sidewalk","task":"街道行人"})
	return result

static func tick(sim,dt):
	for c in sim.civilians:
		if c.hp<=0 or c.rescued:continue
		c.timer-=dt
		c.panic=maxf(0,c.panic-dt)
		c.attack_flash=maxf(0,c.attack_flash-dt)
		var threat={}
		var distance=17.0
		for enemy in sim.enemies:
			if enemy.hp<=0 or enemy.building_id!="":continue
			var gap=c.pos.distance_to(enemy.pos)
			if gap<distance and sim.line_of_sight(c.pos,enemy.pos):
				distance=gap
				threat=enemy
		if not threat.is_empty():
			if c.state=="walking":
				c.state="startled"
				c.path.clear()
				c.timer=0.45+float(int(c.id.trim_prefix("c_"))%4)*0.16
				c.panic=6.0
			elif c.state=="startled" and c.timer<=0:
				c.state="fleeing"
				c.timer=0
			if c.state in ["fleeing","escorted"] and c.timer<=0:
				c.state="fleeing"
				var away=(c.pos-threat.pos).normalized()
				var best=c.pos
				var score=-INF
				for turn in [-1.2,-0.6,0.0,0.6,1.2]:
					var goal=sim._nearest_walkable(c.pos+away.rotated(turn)*12.0)
					var candidate=sim.find_path(c.pos,goal)
					if candidate.is_empty():continue
					var value=goal.distance_to(threat.pos)-candidate.size()*0.08
					if value>score:score=value;best=goal
				c.path=sim.find_path(c.pos,best)
				c.timer=0.9+float(int(c.id.trim_prefix("c_"))%3)*0.2
				c.panic=6
		elif c.state in ["startled","fleeing"] and c.panic<=0:
			c.state="escorted"
			c.path=sim.find_path(c.pos,Vector2(48,44))
			c.timer=3
		elif c.state=="walking" and c.timer<=0:
			var offset=Vector2(0,8 if int(c.id.trim_prefix("c_"))%2==0 else -8)
			var goal=c.home+offset if c.pos.distance_to(c.home)<3 else c.home
			c.path=sim.find_path(c.pos,sim._nearest_walkable(goal))
			c.timer=6+float(int(c.id.trim_prefix("c_"))%3)
		c.speed=c.run_speed if c.state=="fleeing" else 1.8 if c.state=="escorted" else 1.05
		c.task={"walking":"街道行人","startled":"发现感染者","fleeing":"惊慌逃跑","escorted":"前往集合点"}.get(c.state,"")
		if not c.path.is_empty():
			var delta:Vector2=c.path[0]-c.pos
			var travel:float=c.speed*dt*sim._surface_speed(c)
			if delta.length()<=maxf(travel,0.05):c.pos=c.path.pop_front()
			else:
				c.heading=atan2(delta.x,delta.y)
				c.pos+=delta.normalized()*travel
		if c.state=="escorted" and c.pos.distance_to(Vector2(48,44))<3:
			var guarded=false
			for squad in sim.squads:
				for m in squad.members:
					if m.hp>0 and m.building_id=="" and m.pos.distance_to(c.pos)<12:guarded=true
			if guarded:
				c.rescued=true
				c.path.clear()
				sim.mission.street_rescued+=1
				sim._message("%s到达集合点，街道获救 %d 人。"%[c.name,sim.mission.street_rescued])
