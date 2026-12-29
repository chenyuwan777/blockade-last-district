extends RefCounted
## The press owns a candidate, never an order. Crossing the slop boundary
## irreversibly cancels that candidate, even if a drag returns to its origin.
var button=0
var origin=Vector2.ZERO
var previous=Vector2.ZERO
var dragging=false
var dismissed=false
var orbit=false
var pending=[]
var peek=false
var saved={}
var floors={}
var last_pinch=-1000
var sensitivity=Vector2(.006,.005)
const PARTS=[
	["Head_2","Head_2",.145],["Torso","Hips",.2],
	["UpperArm.L","UpperArm.R",.145],["UpperArm.L","LowerArm.L",.083],
	["UpperArm.R","LowerArm.R",.083],["LowerArm.R","Index1.R",.067],
	["LowerArm.L","Index1.L",.067],["mixamorig_LeftUpLeg","mixamorig_LeftLeg",.103],
	["mixamorig_RightUpLeg","mixamorig_RightLeg",.103],
	["mixamorig_LeftLeg","mixamorig_LeftFoot",.075],["mixamorig_RightLeg","mixamorig_RightFoot",.075]]

func capture(c):
	return {"center":c.center,"angle":c.angle,"pitch":c.pitch,"distance":c.distance,
		"fov":c.camera.fov,"lower":c.lower,"close":c.closeup,"room":c.room,"deploy":c.deployment_frame}

func restore(c,view):
	c._clear_view()
	c.lower=view.lower
	c.closeup=view.close
	c.room=view.room
	c.deployment_frame=view.deploy and c.sim.mode=="ready"
	c._frame(view.center,view.angle,view.pitch,view.distance,view.fov)

func cancel(c):
	button=0
	dismissed=false
	pending=[]
	dragging=false
	c.orbiting=false
	c.panning=false
	c.preview_post(-1)
	if c.hud!=null:c.hud.highlight(-1)

func behind_ui(c,at):
	if not c.hud.ui.visible:return false
	for region in [c.hud.top,c.hud.bottom,c.hud.briefing,c.hud.extra,c.hud.summary,c.hud.treat,c.hud.names,c.hud.relief.box]:
		if region.visible and region.get_global_rect().has_point(at):return true
	return false

func target(c,at):
	var cam=c.camera
	var people=[]
	var axis=cam.global_basis.x
	for i in c.guards.size():
		var actor=c.guards[i]
		var man=c.sim.team[i]
		if not actor.visible or man.hp<=0 or (not c.lower and man.point.y<.01):continue
		var rig=actor.skeleton
		var depth=INF
		for part in PARTS:
			var j=rig.find_bone(part[0])
			var k=rig.find_bone(part[1])
			if j<0 or k<0:continue
			var a=rig.to_global(rig.get_bone_global_pose(j).origin)
			var b=rig.to_global(rig.get_bone_global_pose(k).origin)
			if cam.is_position_behind(a) or cam.is_position_behind(b):continue
			var p=cam.unproject_position(a)
			var line=cam.unproject_position(b)-p
			var t=clampf((at-p).dot(line)/maxf(.0001,line.length_squared()),0.,1.)
			var q=a.lerp(b,t)
			var span=cam.unproject_position(q).distance_to(cam.unproject_position(q+axis*part[2]))
			if (p+line*t).distance_to(at)>span+5.:continue
			if c.building.screened(cam.position,q):continue
			depth=minf(depth,q.distance_to(cam.position))
		if depth<INF:people.append([depth,i])
	if not people.is_empty():
		people.sort()
		var ids=[]
		for h in people:ids.append(h[1])
		return ["person",ids]
	if c.lower:
		for slot in 2:
			var floor_seat=c.sim.DEST[3][slot]+Vector3.UP*.15
			if cam.is_position_behind(floor_seat) or c.building.screened(cam.position,floor_seat):continue
			if cam.unproject_position(floor_seat).distance_to(at)<15.:return ["post",3,slot]
		var p=Plane(Vector3.UP,1.).intersects_ray(cam.position,cam.project_ray_normal(at))
		if p!=null and absf(p.x)<1.6 and absf(p.z-c.sim.GATE)<1.4:return ["post",3,-1]
		return []
	var best=18.
	var seat=[]
	for post in 3:
		for slot in 2:
			var world=c.sim.DEST[post][slot]+Vector3.UP*.15
			if cam.is_position_behind(world) or c.building.screened(cam.position,world):continue
			var d=cam.unproject_position(world).distance_to(at)
			if d<best:
				best=d
				seat=["post",post,slot]
	return seat

func commit(c,hit,at):
	if hit.is_empty() or c.sim.finished():return
	if hit[0]=="person":
		if hit[1].size()>1:c.hud.choose(hit[1],at)
		else:c.select(hit[1][0])
	elif c.has_selection:c.order(hit[1],hit[2])
	else:c.hud.choose([0,1,2,3],at)

func release(c,e):
	if button!=e.button_index:return
	var click=not dragging and origin.distance_to(e.position)<=6. and not c.confirming and not c.sim.finished() and not e.canceled
	var hit=pending
	var rotate=orbit
	var right=button==MOUSE_BUTTON_RIGHT
	var over_ui=behind_ui(c,e.position) or c.get_viewport().gui_get_hovered_control()!=null
	var preview=dismissed or c.preview>=0
	cancel(c)
	if not click or over_ui:return
	if right:
		if not preview:c.back(false)
	elif not rotate and e.button_index==MOUSE_BUTTON_LEFT and hit==target(c,e.position):
		commit(c,hit,e.position)

func rotate(c,delta):
	c.take_camera()
	c.angle-=delta.x*sensitivity.x
	c.pitch+=delta.y*sensitivity.y
	c._update_camera()

func handle(c,e):
	if e is InputEventMouseButton:
		if not e.pressed:
			release(c,e)
			return
		if behind_ui(c,e.position):return
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if Time.get_ticks_msec()-last_pinch<70:return
			var steps=e.factor if e.factor>0. else 1.
			c.zoom(pow(.89,steps if e.button_index==MOUSE_BUTTON_WHEEL_UP else -steps),e.position)
			return
		if not e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:return
		var preview=c.preview>=0
		cancel(c)
		dismissed=preview
		button=e.button_index
		origin=e.position
		previous=origin
		orbit=button==MOUSE_BUTTON_RIGHT or e.alt_pressed
		if button==MOUSE_BUTTON_LEFT and not orbit:
			pending=target(c,origin)
			if pending.is_empty():return
			if pending[0]=="person":c.hud.highlight(pending[1][0])
			else:c.preview_post(pending[1],pending[2])
	elif e is InputEventMouseMotion:
		if button==0:
			if not c.closeup and not behind_ui(c,e.position):
				var h=target(c,e.position)
				if not h.is_empty() and h[0]=="post":c.preview_post(h[1],h[2])
				elif c.preview>=0:c.preview_post(-1)
			return
		if not dragging:
			if e.position.distance_to(origin)<=6. and not behind_ui(c,e.position):return
			dragging=true
			c.hud.highlight(-1)
			c.preview_post(-1)
		var delta=e.position-previous
		previous=e.position
		if orbit:rotate(c,delta)
		else:c.pan(delta)
	elif e is InputEventMagnifyGesture:
		last_pinch=Time.get_ticks_msec()
		if e.factor>0.:c.zoom(1./e.factor,e.position)
	elif e is InputEventPanGesture:
		if e.shift_pressed:rotate(c,e.delta*6.)
		else:c.pan(e.delta*14.)
