extends RefCounted
## One step at a time in world space. A boot may be loaded, dragging or
## in flight. Only a new load can transfer water or leave an impression.
const G=preload("res://hold/night/ground.gd")
const S=G.S
const WIDTH=.092
const EDGE=.171
var soles=[Transform3D.IDENTITY,Transform3D.IDENTITY]
var loaded=[true,true]
var scuff=-1
var stepping=0
var time=0.
var duration=0.
var start=Transform3D.IDENTITY
var end=Transform3D.IDENTITY
var clock=0.
var phase=0.
var runner=false
var active=false
var airborne=false
var swing_id=-1
var pivot=0.
var lean=0.
var timed=0
var contacts=[0,0]
var stamp=[-1,-1]
var moving=0.
var drive=0.
var turn=0.
var weak=1
var settling=false
var launch=[]
var landing=[]
var serial=0

func _init(m,before):
	runner=m.kind=="runner"
	weak=m.id%2
	pivot=m.heading
	for j in 2:soles[j]=place(before,pivot,j)

func place(pos,yaw,side):
	var axis=Basis(Vector3.UP,yaw)
	var p=pos+axis.x*WIDTH*(1. if side==0 else -1.)
	if G.on_flight(pos):
		p.x=clampf(p.x,.008,1.522)
		p.z=S.LOWER-G.RUN*G.stair(pos)+EDGE
	elif pos.y<S.H*.5 and p.z<S.LOWER+EDGE and pos.z>=S.LOWER and absf(p.x)<1.75:p.z=S.LOWER+EDGE
	elif pos.y>S.H*.5 and p.z>S.UPPER-EDGE and pos.z<=S.UPPER:p.z=S.UPPER-EDGE
	else:p=G.sole_center(p)
	p.y=G.surface(p)[1]
	return Transform3D(axis,p)

func door_foot(m,side):
	var runner_side=1 if m.slot<-.1 or (m.slot<.1 and runner) else 0
	var lead=side!=runner_side if runner else side==runner_side
	var stance=place(m.point,PI,side)
	stance.origin.z+=(-.155 if runner else -.107) if lead else (.158 if runner else .094)
	stance.origin.x+=.04 if side==1 else -.04
	stance.basis*=Basis(Vector3.UP,(1. if not side else -1.)*(.06 if lead else .23))
	return stance

func record(m,j,tracks,pane):
	loaded[j]=true
	contacts[j]+=1
	stamp[j]=timed
	if m.stage in ["gate","street"]:
		tracks.street_step(1000+m.id,j,soles[j])
		return
	if m.stage not in ["shop","stairs","landing"]:return
	var id=1000+m.id
	var mark={}
	tracks.touch(id,j,soles[j],"runner" if runner else "shamble",mark)
	if not mark.is_empty():
		tracks.state(id).foot=1-j
		serial+=1
		if not pane.chips.is_empty():
			var toe=Vector3.BACK*.108
			pane.kick(soles[j]*toe,(soles[j]*toe-start*toe)/duration,start*toe,id,j)

# Retain a distance coordinate on the approach. Collision, the plant
# preview and the actual root use the same tangent through each corner.
var through=false
var entrance=Vector3.ZERO
var bend=0.
var scan=0.

func approach(m,nav,open):
	if not open:through=false
	elif not through and nav.distance_to(m.route.back())>.91:
		through=true
		entrance=m.route[-2]

func corner(m,point,node=-1):
	if node<0:node=m.node
	for j in [node-1,node]:
		if j<0 or j>=m.route.size():continue
		var outer=j==0 or j==m.route.size()-1
		if outer and not (through and (j==0 and m.stage=="shop" or j>0 and m.stage in ["street","gate"])):continue
		var a=entrance if j==0 else m.route[j-1]
		var b=m.route[j]
		var c=m.route[j+1] if j+1<m.route.size() else Vector3(m.slot,0,6.15)
		if a.y!=b.y or c.y!=b.y:continue
		# Change direction during the loaded part of a running step,
		# with the approach and gaze beginning well ahead of it.
		# A longer cut can bypass the corner of the firing aperture.
		var plant=m.speed*.29*.62 if runner else .77
		var radius=minf(plant if not outer else .81,minf(a.distance_to(b),b.distance_to(c))*.42)
		var d=point.distance_to(b)
		if radius<.03 or d>=radius:continue
		var t=.5+.5*d/radius*(-1. if j==node else 1.)
		# A quadratic already loses 29% speed at a right angle. Sink a
		# little deeper into the load on the faster, tighter running line.
		if runner:t+=.018*sin(TAU*t)*pow(sin(PI*t),2)*clampf(1.-a.direction_to(b).dot(b.direction_to(c)),0.,1.)
		return b.move_toward(a,radius).lerp(b,t).lerp(b.lerp(b.move_toward(c,radius),t),t)
	return point

func preview(m,d):
	var nav=m.rounding[1] if m.has("rounding") and m.rounding[0]==m.point else m.point
	var j=m.node
	if m.stage=="gate" and through:j-=1
	if j>=m.route.size():return m.point
	var b=m.route[j]
	var left=nav.distance_to(b)
	if left>=d:return corner(m,nav.move_toward(b,d),j)
	if j+1<m.route.size():return corner(m,b.move_toward(m.route[j+1],d-left),j+1)
	if not through:return b
	return corner(m,b.move_toward(Vector3(m.slot,0,6.15),d-left),j+1)

func read_turn(m,dt):
	var want=0.
	if m.stage in ["street","shop"] and m.swing==null and not settling:
		var a=preview(m,.06)
		var b=preview(m,1.29 if runner else .77)
		if a.distance_to(b)>.12:
			want=clampf(angle_difference(m.heading,atan2(b.x-a.x,b.z-a.z))*1.72,-1.,1.)
	scan=move_toward(scan,want,dt*7.)
	bend=lerpf(bend,scan,minf(dt*(12. if runner else 8.),1.))

func plan(m,speed):
	var p=m.point
	var s=stepping
	var yaw=m.heading
	var target=m.route[m.node] if m.node<m.route.size() else p
	var left=p.distance_to(target)
	var step_time=.29 if runner else (.267 if weak==s else .341)
	if m.stage!="street":step_time=.299 if runner else .321
	if not active:step_time*=.56
	var crossing=m.stage=="stairs" or m.stage=="shop" and m.node==2 and p.z<3.14
	var lead=.31 if runner else .286
	var flowing=m.stage=="street" and (m.node<m.route.size()-1 or through)
	if not crossing and not flowing and left<step_time*speed+lead:
		step_time=clampf((left-.057)/speed,.125,step_time)
		lean=clampf(lean+.45,0.,1.)
	var support=soles[1-s].origin
	var trail=(p-support).dot(Basis(Vector3.UP,yaw).z)
	if flowing and absf(bend)>.22:step_time*=1.-.21*absf(bend)
	if not crossing and (trail>-.075 or not runner or m.stage!="street"):
		step_time=minf(step_time,maxf(.084,(.375-trail)/speed))
	var walk=speed*step_time+lead
	var goal=p.move_toward(target,walk)
	if walk>left and not crossing and m.node+1<m.route.size() and m.route[m.node+1].y==target.y:
		goal=target.move_toward(m.route[m.node+1],walk-left)
		var axis=target.direction_to(goal)
		yaw=lerp_angle(yaw,atan2(axis.x,axis.z),smoothstep(.04,.55,walk-left))
	if not crossing and m.stage in ["street","shop"]:
		goal=preview(m,walk)
		var tangent=goal-preview(m,maxf(walk-.105,0.))
		if tangent.length()>.012:yaw=atan2(tangent.x,tangent.z)
	if crossing:
		yaw=PI
		var n=0
		var other=soles[1-s].origin
		if G.on_flight(other):n=G.stair(other)
		elif other.y>=S.H:n=S.STEPS
		n=maxi(n,floori((S.LOWER-p.z)/G.RUN+.65))+1
		var rise_speed=1.65*G.RUN/Vector2(G.RUN,G.RISE).length()
		if m.stage=="shop" and p.z>S.LOWER+.37:n=0
		if n==0:
			step_time=maxf(.09,(p.z-S.LOWER-.227)/speed)
			goal=Vector3(target.x,0.,S.LOWER+EDGE)
		elif n<=S.STEPS:
			var when=S.LOWER-(n-.86)*G.RUN
			step_time=maxf(.087,(p.z-when)/rise_speed)
			if p.y==0.:step_time=maxf(.083,(p.z-S.LOWER)/speed+(S.LOWER-when)/rise_speed)
			goal=Vector3(target.x,n*G.RISE,S.LOWER-(n-.5)*G.RUN)
		else:
			step_time=.218
			goal=Vector3(p.x,S.H,S.UPPER-.225)
	end=place(goal,yaw,s)
	if flowing:
		# Widen the outside plant; the planted sole never swivels.
		end.origin-=end.basis.x*bend*(.042 if runner else .018)
	if not through and m.stage=="street" and m.node==m.route.size()-1 and goal==target:
		end=door_foot(m,s)
		end.origin+=target-m.point
	start=soles[s]
	duration=maxf(.067,roundf(step_time*60.)/60.)
	airborne=runner and active and m.stage=="street" and duration>.21 and (flowing or left>speed*duration+.28) and absf(bend)<.49
	time=0.
	active=true
	loaded[s]=false

func arc(a,b,t,height):
	var up=b.origin.y-a.origin.y
	var climb=up>.07
	var u=smoothstep(.22,.96,t) if climb else smoothstep(0.,1.,t)
	var q=a.interpolate_with(b,u)
	var y=smoothstep(0.,.595,t) if climb else u
	var roll=sin(TAU*t)*(.094 if climb else height*1.6)
	q.basis=q.basis*Basis(Vector3.RIGHT,roll)
	q.origin.y=lerpf(a.origin.y,b.origin.y,y)+height*sin(PI*t)
	var foot=q.origin
	if foot.x>-.24 and foot.x<1.77 and foot.z<S.LOWER+.18 and foot.z>S.UPPER-.18:
		var front=foot.z-.154*absf(q.basis.z.z)-.069*absf(q.basis.x.z)-.004
		if front<S.LOWER:
			var top=G.RISE*clampi(ceili((S.LOWER-front)/G.RUN),1,S.STEPS)
			q.origin.y=maxf(q.origin.y,top+.16*absf(sin(roll)))
	if foot.z>5.63 and foot.z<6.81 and absf(foot.x)<1.:
		q.origin.y=maxf(q.origin.y,G.clearance(foot,atan2(q.basis.z.x,q.basis.z.z))+.16*absf(sin(roll)))
	return q

func pounce(m,dt,tracks,pane):
	var hit=m.swing
	var t=hit.elapsed
	if hit.serial!=swing_id:
		swing_id=hit.serial
		launch=soles.duplicate()
		landing=[]
		duration=0.
		active=false
		var near=m.point+hit.forward*(.35 if hit.runner else .295)
		var back=m.point+hit.forward*.056
		stepping=0 if hit.arm=="L" else 1
		var yaw=PI if G.on_flight(m.point) else m.heading
		for j in 2:landing.append(place(near if j==stepping else back,yaw,j))
	var jump=hit.runner
	var u=clampf((t-.20)/(hit.contact_at-.20),0.,1.)
	var support=1-stepping
	for i in 2:
		var climb=not jump and G.on_flight(m.point) and G.stair(m.point)<S.STEPS
		var takeoff=.20 if jump else .288 if climb else .14
		if t<takeoff:
			if not loaded[i] and t<.15:
				var home=place(m.point,PI if G.on_flight(m.point) else m.heading,i)
				soles[i]=arc(launch[i],home,clampf(t/.112,0.,1.),.031)
				if t>=.112:
					launch[i]=home
					start=home
					duration=.112
					record(m,i,tracks,pane)
					duration=0.
			if climb and i==support and t>=.15:
				var prepare=place(m.point+hit.forward*.144,PI,i)
				var swing_time=clampf((t-.15)/.115,0.,1.)
				soles[i]=arc(launch[i],prepare,swing_time,.041)
				if swing_time<1.:loaded[i]=false
				elif not loaded[i]:
					start=launch[i]
					duration=.115
					record(m,i,tracks,pane)
					duration=0.
					launch[i]=prepare
			continue
		if i==support and not jump:continue
		var v=clampf((t-takeoff)/(hit.contact_at-takeoff+(.105 if i==support else 0.)),0.,1.)
		var was=loaded[i]
		loaded[i]=v>=.99999
		soles[i]=arc(launch[i],landing[i],v,.118 if jump else .074)
		if loaded[i]:
			soles[i]=landing[i]
			if not was and (not jump or i==support):
				start=launch[i]
				duration=hit.contact_at-takeoff
				record(m,i,tracks,pane)
				duration=0.
	drive=sin(PI*u)*.074 if jump else 0.
	drive-=hit.crouch*(.091 if jump else .033)
	if jump and hit.due():
		var sole=soles[stepping]
		var at=G.surface(sole.origin)
		hit.landing={"center":sole.origin,"toe":sole*(Vector3.BACK*G.row_z(10)),"side":stepping,"heading":atan2(sole.basis.z.x,sole.basis.z.z),"surface":at[0]}
		contacts[stepping]+=1
		stamp[stepping]=timed

func update(m,before,dt,tracks,pane):
	timed+=1
	read_turn(m,dt)
	var dist=m.point.distance_to(before)
	moving=move_toward(moving,1. if dist>.00001 else 0.,dt*6.)
	var dy=wrapf(m.heading-pivot,-PI,PI)
	turn=lerpf(turn,clampf(dy,-1.,1.),dt*14.)
	pivot=lerp_angle(pivot,m.heading,minf(1.,dt*12.))
	lean=move_toward(lean,0.,dt*2.8)
	scuff=-1
	if m.swing!=null and m.swing.holding():
		pounce(m,dt,tracks,pane)
		return
	var stopped=dist<.00001
	# A short queue at the stair entrance can start on the very frame
	# after the lead foot has accepted weight. Keep that split stance.
	# Re-centering the boot on the flat would lift it off the first riser
	# only to stamp the same tread again when the queue clears.
	if stopped and m.stage=="stairs" and duration==0. and loaded[0] and loaded[1]:
		if G.on_flight(soles[0].origin) or G.on_flight(soles[1].origin):
			drive=move_toward(drive,0.,dt*.35)
			return
	if stopped and not settling:
		# If a closing step is already coming down on this tread, finish
		# that descent. Starting a second arc would pop the knee back up.
		var home=door_foot(m,stepping) if m.stage=="gate" else place(m.point,PI if G.on_flight(m.point) else m.heading,stepping)
		if not active or phase<.60 or home.origin.distance_to(end.origin)>.17:
			duration=0.
		active=false
		settling=true
	if stopped and duration==0.:
		var d=.028
		for idx in 2:
			var desired=door_foot(m,idx) if m.stage=="gate" else place(m.point,PI if G.on_flight(m.point) else m.heading,idx)
			var gap=soles[idx].origin.distance_to(desired.origin)
			if gap>d or not loaded[idx]:
				d=gap
				stepping=idx
				end=desired
				# Never pick up the trailing foot to close a larger gap
				# while the other leg is still unweighted.
				if not loaded[idx]:break
		if d<=.028 and loaded[0] and loaded[1]:
			drive=move_toward(drive,0.,dt*.35)
			return
		start=soles[stepping]
		duration=.14
		time=0.
		loaded[stepping]=false
	if not stopped and settling:
		settling=false
		duration=0.
	if duration==0.:
		var speed=m.speed if m.stage=="street" else 1.65 if m.stage=="stairs" else 2.04
		plan(m,speed)
	time+=dt
	phase=minf(time/duration,1.)
	var j=stepping
	var other=1-j
	var drag=not runner and j==weak and m.stage=="street"
	if drag and phase>.23 and phase<.79:scuff=j
	var height=.013 if drag else .152 if airborne else .077
	soles[j]=arc(start,end,phase,height)
	# Roll the unloaded shoe over its toe on a level street. Ease into
	# contact before dragging it, then release without stamping a print.
	if drag and start.origin.y==0. and end.origin.y==0.:
		var touch=smoothstep(.08,.23,phase)*(1.-smoothstep(.79,.94,phase))
		var pitch=sin(TAU*phase)*height*1.6
		soles[j].basis*=Basis(Vector3.RIGHT,(.057-pitch)*touch)
		soles[j].origin.y=lerpf(soles[j].origin.y,.151*sin(.057)+.0006,touch)
	if airborne and not stopped and phase>.62:
		var t=(phase-.62)/.38
		if loaded[other]:
			loaded[other]=false
			launch=[soles[other]]
		var base=launch[0]
		var forward=base.basis.z
		var q=base
		q.origin+=forward*(.199*t*t)+Vector3.UP*(.228*t)
		q.basis*=Basis(Vector3.RIGHT,.56*t)
		soles[other]=q
	clock=(float(j)+phase)*PI
	drive=((-cos(TAU*(phase-.23))*.033) if airborne else -.018*sin(PI*phase))*moving
	if phase>=.99999:
		soles[j]=end
		record(m,j,tracks,pane)
		stepping=other
		duration=0.
