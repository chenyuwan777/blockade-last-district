extends RefCounted
## The tactical heading can step between two targets, the carrier cannot.
## Track the lane during gaps and solve the next turn as a finite arc.
var elapsed=0.
var span=0.
var start=Vector2.ZERO
var from_id=-1
var from_station=-1
var lead=Vector2.ZERO
var yaw=0.
var pitch=0.
var active=false
var hold=0.
var point=null
var scene
var follow_through=Vector3.ZERO
var discharge_target=-1

# A person can see someone behind glass and begin following him before
# the shot becomes legal. This is for gaze and posture only. Estimate the
# next short segment from current movement; never read the spawn schedule.
func approach(man):
	if scene==null:return null
	var app=scene.get_ref()
	if app==null:return null
	var g=app.sim
	var reload_time=maxf(man.reload,man.cooldown)
	if reload_time>.39 or man.job!="" or man.station==0 and man.reload<=0.:return null
	# At a closed pane watch the present side of the mullion. A long
	# lookahead can switch to a second pedestrian behind the opposite sash.
	var ahead=minf(.31,maxf(reload_time,(.19 if g.pane.phase<2 else .285) if man.target<0 else 0.))
	var best=INF
	var aim=null
	for m in g.hostiles:
		if m.hp<=0. or m.stage not in ["street","gate","stairs","landing"]:continue
		if man.station==2 and m.stage not in ["stairs","landing"]:continue
		if man.station!=2 and m.stage in ["stairs","landing"]:continue
		var q=m.point
		if ahead>0. and m.stage=="street" and m.has("motion"):
			# Project the same arc the body is following, through the corner.
			# The actual firing decision remains on the current target.
			q=m.motion.preview(m,ahead*m.speed)
		elif m.node<m.route.size():
			q=q.move_toward(m.route[m.node],ahead*(1.65 if man.station==2 else m.speed))
		var probe={"point":q,"stage":m.stage,"hp":m.hp}
		var exposed=g.can_hit(man,probe)
		if not exposed:
			if man.station!=1 or man.target>=0 or g.pane.boarded:continue
			# Only through the glazed aperture, never through timber or plaster.
			if not g.visible_from(man,m):continue
			if g.pane.ray(man.point+Vector3.UP*1.44,m.point+Vector3.UP*1.12)!="glass":continue
		var score=g.priority_score(man,probe)+(0. if exposed else 400.)
		if score<best:
			best=score
			aim=[m.id,q]
	return aim

# At arm's length a knee and the centre of the chest can be 30 degrees
# apart. While the sight closes, follow the live joint relative to the
# previous shoulder pocket rather than reorienting the gun on discharge.
func close_sight(actor,man,id,goal):
	var remaining=maxf(man.cooldown,man.reload)
	if remaining>=.265 or scene==null:return goal
	var app=scene.get_ref()
	if app==null or not app.infected.has(id):return goal
	var actor_hit=app.infected[id]
	if actor_hit._dying or actor_hit.contact_surface==null:return goal
	var parts=app.sim.sight_region(man.name,man.shots+1,id)
	var pt=actor_hit.contact_surface.sight_point(parts[0],parts[1])
	var d=pt-actor.weapon.to_global(Vector3(-.385,.016,0.))
	var reach=Vector2(d.x,d.z).length()
	if reach<.28 or reach>3.8:return goal
	var blend=1.-smoothstep(.023,.265,remaining)
	var bearing=clampf(angle_difference(goal.x,atan2(d.x,d.z)),-.48,.48)
	var height=clampf(atan2(d.y,reach)-goal.y,-.51,.39)
	return goal+Vector2(bearing,height)*blend

func follow(actor,data,dt):
	active=data.get("station",-1) in [0,1,2] and not data.moving and not data.interacting and data.hp>0. and data.get("job","")=="" and data.get("carry",0.)<.01
	lead=Vector2.ZERO
	if not active:
		from_station=-1
		span=0.
		hold=0.
		return
	var post=data.station
	var target=data.get("target",-1)
	var goal=Vector2(data.heading,data.get("pitch",0.))
	if point==null and (post!=0 or data.reload>0.):
		var preview=approach(data)
		if preview!=null and (preview[0]!=target or data.reload>0. or target<0):
			target=preview[0]
			var ray=preview[1]-data.point-Vector3.UP*.32
			goal=Vector2(atan2(ray.x,ray.z),atan2(ray.y,Vector2(ray.x,ray.z).length()))
	var fresh=from_station!=post
	if fresh:
		yaw=actor.rotation.y
		pitch=actor.aim_pitch
		hold=0.
	if target<0:
		# Keep the last sight picture while the next body clears the sash.
		# West faces the mouth of the alley, not the empty wall perpendicular to it.
		if from_id>=0 and not fresh:hold=.23
		if post==0:
			var approach=Vector3(-10.55,1.12,-8.)-data.point
			goal=Vector2(atan2(approach.x,approach.z),atan2(approach.y,Vector2(approach.x,approach.z).length()))
		elif post==2:goal.y=-.51
		elif post==1 and not actor.at_board:
			goal=Vector2(-.78,-.65) if post==1 and data.slot==0 else goal
		if hold>0.:
			hold=maxf(0.,hold-dt)
			goal=Vector2(yaw,pitch)
	else:hold=0.
	if point!=null:
		var d=point-data.point-Vector3.UP*1.44
		goal=Vector2(atan2(d.x,d.z),atan2(d.y,Vector2(d.x,d.z).length()))
	if post==2 and target>=0 and point==null:
		goal=close_sight(actor,data,target,goal)
	var delta=Vector2(angle_difference(yaw,goal.x),goal.y-pitch)
	if target!=from_id or fresh or (span<=0. and delta.length()>.204):
		start=Vector2(yaw,pitch)
		elapsed=0.
		span=clampf(.061+delta.length()*.074,.074,.246)
		if target<0:span=maxf(.21,span)
		var until=maxf(data.cooldown,data.reload)
		if until>dt and target>=0:span=minf(span,maxf(.065,until-.004))
	if hold>0.:span=0.
	from_id=target
	from_station=post
	if point!=null:
		# Contact has been selected on the current skinned mesh. The carrier
		# takes the large component, the wrist/stock solver takes the residual.
		span=0.
		yaw=rotate_toward(yaw,goal.x,dt*11.7)
		pitch=move_toward(pitch,goal.y,dt*6.)
	elif span>0.:
		elapsed+=dt
		var t=smoothstep(0.,span,elapsed)
		yaw=rotate_toward(yaw,lerp_angle(start.x,goal.x,t),dt*13.2)
		pitch=move_toward(pitch,lerpf(start.y,goal.y,t),dt*6.)
		if elapsed>=span:span=0.
	else:
		yaw=rotate_toward(yaw,goal.x,dt*7.)
		pitch=move_toward(pitch,goal.y,dt*4.2)
	var residual=angle_difference(yaw,goal.x)
	lead=Vector2(clampf(residual*.48,-.163,.163),clampf((goal.y-pitch)*.52,-.082,.082))
