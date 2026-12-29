extends "res://tests/test_eyes.gd"
const Detail=preload("res://hold/night/field_detail.gd")
func run():
	setup()
	await process_frame
	var detail=hero.detail
	var counts=[]
	var base=detail.heads[0].mesh.get_aabb()
	for head in detail.heads:
		counts.append(head.mesh.surface_get_array_index_len(0)/3)
		check(head.mesh.get_blend_shape_count()==4 and head.material_override==hero.outfit.skin,"expressions and skin")
		check((head.mesh.get_aabb().size-base.size).abs().length()<.007,"same head bounds")
	print("DETAIL head triangles ",counts)
	check(counts[0]>250000 and counts[1]<70000 and counts[2]<18000,"LOD budget")
	check(Detail.level(0,360.)==0 and Detail.level(1,450.)==1 and Detail.level(2,155.)==2,"hysteresis")
	var weather=app.weather
	var rain=weather.street
	var crops=[]
	for i in 150:
		step()
		check(rain.hits+rain.beads.visible_instance_count==36,"hem and ripples")
		check(rain.landings.all(func(p):return absf(p.y-.006)<.0002 and p.z>6.85),"sidewalk receives drops")
		if i%19==0:crops.append(rain.hits)
	var node=app.infected[112]
	var clock=rain.clock
	var before=[man.hp,man.ammo,hero.eye_position(),hero.weapon.transform,node.last_contact.duplicate(true)]
	app.toggle()
	var tiers=[]
	for d in [23.,6.,1.35,6.,23.]:
		app._frame(hero.global_position+Vector3.UP,.2,.17,d,42.)
		tiers.append(detail.tier)
		check(detail.heads.filter(func(h):return h.visible).size()==1,"single scan")
		check(node.enemy_face.faces.filter(func(h):return h.visible).size()==1,"single walker face")
		for j in 4:check(detail.heads[detail.tier].get_blend_shape_value(j)==detail.heads[0].get_blend_shape_value(j),"same expression")
		key(KEY_L)
		app._sync(.23)
		check(rain.clock==clock and rain.wind==app.sim.rain.wind,"street frozen")
		check(before==[man.hp,man.ammo,hero.eye_position(),hero.weapon.transform,node.last_contact],"same contact data")
	print("DETAIL tiers ",tiers," rings ",crops)
	check(tiers==[2,1,0,1,2],"camera distance")
	print("FIELD DETAIL: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
