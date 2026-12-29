extends SceneTree
## World logic only, no rendering, player profile or test wave overrides.
const Night=preload("res://hold/night/watch.gd")
func _initialize():
	AudioServer.set_bus_mute(0,true)
	call_deferred("run")
func run():
	var failures=0
	for period in [90,96,102,108,114,120,126,132,138,144]:
		var battle=Night.new()
		battle.toggle()
		var refused=0
		var reasons={}
		for i in 5400:
			if i%period==0:
				var n=battle.counts()
				if not battle.assign(3,2 if n[2]>0 else 0 if n[0]>n[1] else 1):
					refused+=1
					reasons[battle.last_notice]=reasons.get(battle.last_notice,0)+1
			if i==0:battle.assign(1,0)
			battle.tick(1./60.)
			if battle.finished():break
		print("TEN ",period," ",battle.mode," ",snappedf(battle.time,.001)," spawned=",battle.cursor," stopped=",battle.stopped," breaches=",battle.breaches," shots=",battle.shot_serial," rejects=",refused," reasons=",reasons)
		if battle.mode!="won" or absf(battle.time-90.)>.01 or battle.cursor!=72 or battle.breaches!=0:failures+=1
		if reasons.keys().any(func(msg):return not msg.contains("两个位置都有人")):failures+=1
	print("TEN NIGHTS: 20 checks, ",failures," failures")
	quit(1 if failures else 0)
