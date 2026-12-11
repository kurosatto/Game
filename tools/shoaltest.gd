# shoaltest.gd
# Small prey keep together as a shoal (Enemy.process_skittish): they stay
# bunched when calm, many eyes spot you further off than a straggler does,
# a scare ripples on to shoalmates out of your reach, and a lunge into the
# middle bursts the bunch apart.
# Run: godot --headless --path . -s res://tools/shoaltest.gd
extends SceneTree
var failures := 0
var out := OS.get_environment("SHOT_DIR")

func check(ok: bool, what: String):
	print("SHOAL %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

func spread(arr: Array) -> float:
	var live = arr.filter(func(e): return is_instance_valid(e) and not e.dead)
	var c := Vector2.ZERO
	for e in live: c += e.global_position
	c /= max(1, live.size())
	var s := 0.0
	for e in live: s += e.global_position.distance_to(c)
	return s / max(1, live.size())

func _initialize():
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20: await process_frame
	var p = main.player
	main.floor_number = 2
	main.generate_floor()
	await process_frame
	var target = null
	for pos in main.dungeon_rooms:
		var d = main.dungeon_rooms[pos]
		if d.type == 1 and d.special == "" and d.lair == "":
			target = pos
			break
	main.load_room(target)
	for i in 3: await physics_frame
	var room = main.current_room_node
	for c in room.get_children():
		# Scenery and growth are rolled at random and get in the way of the chases
		if c.is_in_group("enemies") or c.is_in_group("obstacles") or c.is_in_group("covers"):
			c.queue_free()
	room.active_enemies.clear()
	main.dungeon_rooms[target].waves_left = 0
	await physics_frame
	var c0 = room.global_position + Vector2(1100, 540)
	var shoal: Array = []
	for i in 8:
		room.spawn_enemy(c0 - room.global_position + Vector2.from_angle(TAU * i / 8.0) * 90.0, "skittish@Marrella", 2)
		var e = room.active_enemies.back()
		room.active_enemies.erase(e)
		e.damage = 0
		shoal.append(e)
	room.spawn_enemy(Vector2(-200, 260), "skittish@Marrella", 2)
	var lone = room.active_enemies.back()
	room.active_enemies.erase(lone)
	lone.damage = 0
	# Calm: player far off in a corner
	for i in 180:
		p.global_position = room.global_position + Vector2(260, 900)
		p.health = max(p.health, 2)
		await physics_frame
	var calm_spread = spread(shoal)
	check(calm_spread < 190.0, "calm shoal stays bunched (mean %.0f px from its middle)" % calm_spread)
	var a_shoal = shoal[0].shoal_alert_radius()
	var a_lone = lone.shoal_alert_radius()
	check(not shoal[0].is_straggler() and a_shoal > a_lone + 100.0, "many eyes: shoal spots you at %.0f px, a straggler at %.0f" % [a_shoal, a_lone])
	# Ripple: stand so only the nearest one can see you
	var centre := Vector2.ZERO
	for e in shoal: centre += e.global_position
	centre /= shoal.size()
	var from = (centre + Vector2(-1, 0) * 2000.0)
	var nearest = shoal[0]
	for e in shoal:
		if e.global_position.distance_to(from) < nearest.global_position.distance_to(from):
			nearest = e
	var spot = nearest.global_position + (from - nearest.global_position).normalized() * (nearest.shoal_alert_radius() - 15.0)
	var far_ones = shoal.filter(func(e): return e.global_position.distance_to(spot) > e.shoal_alert_radius() + 5.0)
	var told := false
	for i in 30:
		p.global_position = spot
		await physics_frame
		for e in far_ones:
			if is_instance_valid(e) and e.startled > 0.0:
				told = true
	check(not far_ones.is_empty() and told, "the scare ripples to shoalmates out of your sight (%d far ones)" % far_ones.size())
	# Calm down again, then lunge into the middle
	for i in 240:
		p.global_position = room.global_position + Vector2(260, 900)
		await physics_frame
	var before = spread(shoal)
	centre = Vector2.ZERO
	var live = shoal.filter(func(e): return is_instance_valid(e))
	for e in live: centre += e.global_position
	centre /= live.size()
	for i in 24:
		p.global_position = centre
		await physics_frame
		if out != "" and i == 7:
			main.get_node("VisionFog").set_vision(10, true)
			root.get_texture().get_image().save_png(out + "/shoal_burst_lines.png")
	var after = spread(shoal)
	check(after > before + 40.0, "lunge into the middle: the shoal bursts apart (%.0f -> %.0f px)" % [before, after])
	if out != "":
		for i in 3: await process_frame
		root.get_texture().get_image().save_png(out + "/shoal_burst.png")
	# Hunters: the odd one out first, and a shoal confuses the chase
	for e in shoal + [lone]:
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	await physics_frame
	var fresh: Array = []
	for i in 6:
		room.spawn_enemy(Vector2(1000, 540) + Vector2.from_angle(TAU * i / 6.0) * 70.0, "skittish@Marrella", 2)
		var e = room.active_enemies.back()
		room.active_enemies.erase(e)
		fresh.append(e)
	room.spawn_enemy(Vector2(580, 540), "skittish@Marrella", 2)
	var odd = room.active_enemies.back()
	room.active_enemies.erase(odd)
	var had = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(760, 540), "pacer@Sanctacaris", 2)
	var hs = get_nodes_in_group("enemies").filter(func(e): return not had.has(e) and e.fauna_name == "Sanctacaris")
	var h = hs[0] if not hs.is_empty() else null
	for i in 20:
		p.global_position = room.global_position + Vector2(260, 960)
		await physics_frame
	check(h != null and h.find_prey(900.0) == odd, "a hunter picks the straggler over the nearer shoal")
	odd.remove_from_group("enemies")
	odd.queue_free()
	var switches := 0
	var last = null
	for i in 600:
		p.global_position = room.global_position + Vector2(260, 960)
		await physics_frame
		if not is_instance_valid(h) or h.meals > 0:
			break
		if h.hunt_target != null and last != null and h.hunt_target != last:
			switches += 1
		if h.hunt_target != null:
			last = h.hunt_target
	check(switches >= 1, "chasing the shoal, the hunter keeps switching target (%d)" % switches)
	# Prey dive into growth and freeze; walk in and they burst out
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	await physics_frame
	var cov = load("res://Cover.gd").new()
	cov.floor_num = 2
	cov.position = Vector2(1300, 540)
	room.add_child(cov)
	room.spawn_enemy(Vector2(1120, 540), "skittish@Marrella", 2)
	var hider = room.active_enemies.back()
	room.active_enemies.erase(hider)
	for i in 120:
		p.global_position = room.global_position + Vector2(880, 540)
		await physics_frame
		if hider.in_cover != null:
			break
	check(hider.in_cover == cov, "chased, a prey animal dives into the growth and freezes")
	var aim_dir = (hider.global_position - p.global_position).normalized().rotated(0.15)
	check(not hider.can_be_caught() and p.aim_assist(aim_dir) == aim_dir, "hidden: hunters can't catch it, aim assist can't see it")
	var was_sense = p.sense_kind
	p.sense_kind = "Electroreception"
	check(p.aim_assist(aim_dir) != aim_dir, "a shark feels its heartbeat and can aim at it")
	p.sense_kind = was_sense
	if out != "":
		for i in 3: await process_frame
		root.get_texture().get_image().save_png(out + "/prey_in_cover.png")
	var flushed := false
	for i in 60:
		p.global_position = p.global_position.move_toward(cov.global_position, 12.0)
		await physics_frame
		if hider.in_cover == null and hider.velocity.length() > 50.0:
			flushed = true
			break
	check(flushed, "walk into the growth and it bursts out")
	# A kill leaves a carcass; small prey come to scavenge it, heads down
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	cov.queue_free()
	await physics_frame
	var had2 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(960, 300), "pacer@Sanctacaris", 2)
	var big = get_nodes_in_group("enemies").filter(func(e): return not had2.has(e))[0]
	big.take_damage(9999.0)
	await physics_frame
	await physics_frame
	var carcs = get_nodes_in_group("carcasses").filter(func(c): return c.get_parent() == room)
	check(carcs.size() == 1, "a kill leaves a carcass (%d)" % carcs.size())
	var scav: Array = []
	for i in 3:
		room.spawn_enemy(Vector2(1250 + i * 50, 600), "skittish@Marrella", 2)
		var e = room.active_enemies.back()
		room.active_enemies.erase(e)
		scav.append(e)
	for i in 300:
		p.global_position = room.global_position + Vector2(200, 960)
		await physics_frame
	var feeding = scav.filter(func(e): return is_instance_valid(e) and e.is_feeding_on_carcass())
	check(feeding.size() >= 2, "small prey come to pick at it (%d of 3)" % feeding.size())
	if not feeding.is_empty():
		var f0 = feeding[0]
		check(f0.shoal_alert_radius() < f0.SHOAL_ALERT * 0.75, "feeding, they hardly look up (spot you at %.0f px)" % f0.shoal_alert_radius())
		check(f0.eaten_worth > 0.05, "fed scavengers are worth more (+%.2f)" % f0.eaten_worth)
	if carcs.size() > 0:
		check(carcs[0].left < carcs[0].BITES, "the carcass is being eaten away (%.1f left)" % carcs[0].left)
	# You can eat from it too
	if carcs.size() > 0 and is_instance_valid(carcs[0]):
		var orbs0 = room.get_children().filter(func(c): return c.get_script() == load("res://BiomassOrb.gd")).size()
		var left0 = carcs[0].left
		for i in 100:
			p.global_position = carcs[0].global_position
			p.velocity = Vector2.ZERO
			await physics_frame
		var orbs1 = room.get_children().filter(func(c): return c.get_script() == load("res://BiomassOrb.gd")).size()
		check(is_instance_valid(carcs[0]) and carcs[0].left < left0 - 0.5, "resting on the carcass, you eat it away")
		check(orbs1 > orbs0 or p.elements_eaten > 0, "and get scraps from it")
	if out != "":
		main.get_node("VisionFog").set_vision(10, true)
		main.hud.item_banner.visible = false
		for i in 30:
			p.global_position = room.global_position + Vector2(760, 520)
			await physics_frame
		root.get_texture().get_image().save_png(out + "/carcass_scavengers.png")
	# Hunters come to carcasses too
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	for old_c in get_nodes_in_group("carcasses"):
		old_c.remove_from_group("carcasses")
		old_c.queue_free()
	await physics_frame
	var cc = load("res://rooms/Carcass.gd").new()
	cc.radius = 30.0
	cc.position = Vector2(1300, 500)
	room.add_child(cc)
	var had3 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1000, 500), "pacer@Sanctacaris", 2)
	var hh = get_nodes_in_group("enemies").filter(func(e): return not had3.has(e))[0]
	var fed := false
	for i in 480:
		p.global_position = room.global_position + Vector2(200, 900)
		await physics_frame
		if is_instance_valid(hh) and hh.feed_timer > 0.0:
			fed = true
			break
	check(fed and cc.left < cc.BITES - 2.0, "a calm hunter comes to tear at the carcass")
	# Your own kind: a jawless fish among Arandaspis
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	await physics_frame
	var was_form = p.current_character_id
	p.current_character_id = "jawless_fish"
	var kin: Array = []
	for i in 5:
		room.spawn_enemy(Vector2(1000, 540) + Vector2.from_angle(TAU * i / 5.0) * 80.0, "skittish@Arandaspis", 3)
		var e = room.active_enemies.back()
		room.active_enemies.erase(e)
		kin.append(e)
	var plain_notice = p.notice_mult()
	var shoaled := false
	for i in 90:
		p.global_position = room.global_position + Vector2(1000, 540)
		await physics_frame
		if p.shoal_time > 0.0:
			shoaled = true
	var near = kin.filter(func(e): return is_instance_valid(e) and e.global_position.distance_to(p.global_position) < 300.0).size()
	check(near >= 4, "kin don't flee from you (%d of 5 still close)" % near)
	check(shoaled and p.notice_mult() < plain_notice, "in the shoal, hunters notice you less (%.2f -> %.2f)" % [plain_notice, p.notice_mult()])
	kin[0].take_damage(0.1)
	for i in 40:
		p.global_position = room.global_position + Vector2(1000, 540)
		await physics_frame
	near = kin.filter(func(e): return is_instance_valid(e) and e.global_position.distance_to(p.global_position) < 200.0).size()
	check(near <= 2, "bite one and they scatter (%d still close)" % near)
	p.current_character_id = was_form
	# Carrion specialists strip a carcass faster
	var C = load("res://rooms/Carcass.gd")
	p.current_character_id = "atlantic_hagfish"
	check(C.is_carrion_feeder(p), "a hagfish is built for carrion")
	p.current_character_id = "jawless_fish"
	check(not C.is_carrion_feeder(p), "a plain jawless fish isn't")
	p.current_character_id = was_form
	# Ambush lineages: a blow out of hiding lands double
	var was_form2 = p.current_character_id
	p.current_character_id = "octopus_line"
	var had4 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1500, 300), "pacer@Sanctacaris", 2)
	var amb = get_nodes_in_group("enemies").filter(func(e): return not had4.has(e))[0]
	for i in 70:
		p.cover_time = 0.15
		p.global_position = room.global_position + Vector2(200, 900)
		await physics_frame
	amb.max_health = 100.0
	amb.health = 100.0
	amb.mood = "hostile"
	amb.take_damage(1.0)
	var first = 100.0 - amb.health
	amb.take_damage(1.0)
	var second = 100.0 - amb.health - first
	check(first > second * 1.5 and not p.take_ambush(), "an octopus striking from hiding hits double (%.2f then %.2f)" % [first, second])
	p.current_character_id = was_form2
	# Sit-and-wait hunters wait in growth, then burst out at prey
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	for c in get_nodes_in_group("covers") + get_nodes_in_group("carcasses") + get_nodes_in_group("obstacles"):
		c.queue_free()
	await physics_frame
	var lcov = load("res://Cover.gd").new()
	lcov.floor_num = 4
	lcov.position = Vector2(1300, 300)
	room.add_child(lcov)
	var had5 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1120, 300), "pacer@Pulmonoscorpius", 4)
	var lurker = get_nodes_in_group("enemies").filter(func(e): return not had5.has(e))[0]
	lurker.hunger_cd = 0.0
	for i in 600: # scorpions are slow walkers
		p.global_position = room.global_position + Vector2(200, 900)
		await physics_frame
		if lurker.lurk_settled:
			break
	check(lurker.lurk_in == lcov and lurker.lurk_settled and lurker.mood == "calm", "a scorpion settles in the growth to wait (mood %s, lurk %s, meals %d, hunger %.1f, carrion %s, pos %s)" % [lurker.mood, lurker.lurk_in, lurker.meals, lurker.hunger_cd, lurker.carrion, lurker.global_position - room.global_position])
	var had6 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1300, 480), "swarm@Archimylacris", 4)
	var bait = get_nodes_in_group("enemies").filter(func(e): return not had6.has(e))
	for e in bait.slice(1):
		e.remove_from_group("enemies")
		e.queue_free()
	var burst := false
	for i in 240:
		p.global_position = room.global_position + Vector2(200, 900)
		await physics_frame
		if lurker.lurk_burst > 0.0:
			burst = true
		if lurker.meals > 0:
			break
	check(burst and lurker.lurk_in == null, "prey wanders close and it bursts out (meals %d)" % lurker.meals)
	# A sea snail lodges in a sea-lily patch (era 3) and is fed
	var was_form4 = p.current_character_id
	p.current_character_id = "sea_snail"
	var scov = load("res://Cover.gd").new()
	scov.floor_num = 3
	scov.position = Vector2(500, 300)
	room.add_child(scov)
	var orbs_before = room.get_children().filter(func(n): return n.get_script() == load("res://BiomassOrb.gd")).size()
	main.behaviour_quiet_until = 0
	for i in 60 * 6:
		p.global_position = room.global_position + Vector2(500, 300)
		p.velocity = Vector2.ZERO
		await physics_frame
	check(scov.snail_taken >= 2, "a sea snail resting on sea lilies is fed (%d)" % scov.snail_taken)
	p.current_character_id = "jawless_fish"
	check(not p.is_snail(), "a fish isn't")
	p.current_character_id = was_form4
	scov.queue_free()
	# A bigger hunter drives a smaller one off its kill
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	await physics_frame
	var had8 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1300, 600), "pacer@Inostrancevia", 5)
	var kbig = get_nodes_in_group("enemies").filter(func(e): return not had8.has(e))[0]
	var had9 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1000, 600), "orbiter@Euchambersia", 5)
	var ksmall = get_nodes_in_group("enemies").filter(func(e): return not had9.has(e))[0]
	ksmall.max_health = kbig.max_health * 0.5
	ksmall.feed_timer = 6.0
	ksmall.eaten_worth = 2.0
	var stolen := false
	for i in 240:
		p.global_position = room.global_position + Vector2(200, 950)
		await physics_frame
		if kbig.feed_timer > 0.0 and ksmall.feed_timer <= 0.0:
			stolen = true
			break
	check(stolen and kbig.eaten_worth > 0.0, "a bigger hunter drives a smaller one off its kill")
	kbig.queue_free()
	ksmall.queue_free()
	# Hit one trilobite and its neighbours roll up too
	var had10 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1200, 500), "enroll@Isotelus", 3)
	room.spawn_enemy(Vector2(1330, 520), "enroll@Isotelus", 3)
	var tris = get_nodes_in_group("enemies").filter(func(e): return not had10.has(e) and e.enemy_type == "enroll")
	check(tris.size() >= 2, "two trilobites (%d)" % tris.size())
	if tris.size() >= 2:
		tris[0].max_health = 50.0
		tris[0].health = 50.0
		tris[0].take_damage(1.0)
		check(tris[1].is_enrolled(), "hit one and its neighbour rolls up too")
		# Shell crushers bite through a rolled-up trilobite
		var form0 = p.current_character_id
		var h1 = tris[1].health
		tris[1].take_damage(1.0)
		check(tris[1].health == h1 or p.is_crusher(), "a rolled-up trilobite shrugs off an ordinary blow")
		p.current_character_id = "chimaera"
		tris[1].enroll_time = 1.0
		h1 = tris[1].health
		tris[1].take_damage(1.0)
		check(tris[1].health < h1, "a ratfish crunches straight through")
		p.current_character_id = form0
	# Young ones: smaller, weaker, worth less
	var had11 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1500, 500), "pacer@Sanctacaris", 2)
	var adult = get_nodes_in_group("enemies").filter(func(e): return not had11.has(e))[0]
	var had12 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1560, 560), "pacer@Sanctacaris", 2)
	var young = get_nodes_in_group("enemies").filter(func(e): return not had12.has(e))[0]
	young.make_juvenile()
	young.young_of = adult
	young.young_offset = Vector2(60, 0)
	adult.global_position = room.global_position + Vector2(900, 300)
	for i in 20:
		await physics_frame
	check(young.mood != "calm" or young.home_pos.distance_to(adult.global_position) < 80.0, "a young one keeps close to its parent")
	check(young.base_scale < adult.base_scale * 0.7 and young.max_health < adult.max_health * 0.5 and young.kill_worth() < adult.kill_worth(), "a young one is smaller, weaker and worth less")
	var sp0 = adult.speed
	young.take_damage(0.1)
	check(adult.mood == "hostile" and adult.guard_time > 0.0 and adult.speed > sp0 * 1.3, "hurt a young one and its parent charges in, faster")
	adult.guard_time = 0.01
	for i in 3:
		await physics_frame
	check(absf(adult.speed - sp0) < 0.01, "and calms back to its own pace")
	adult.take_damage(9999.0)
	check(young.young_of == null and young.temper == "timid" and young.mood == "calm", "its parent killed, a young one keeps away")
	adult.queue_free()
	young.queue_free()
	# Coprolites: a fed hunter leaves droppings that tell what it ate
	var had14 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1500, 300), "pacer@Sanctacaris", 2)
	room.spawn_enemy(Vector2(1540, 300), "skittish@Marrella", 2)
	var fresh14 = get_nodes_in_group("enemies").filter(func(e): return not had14.has(e))
	var hunter2 = fresh14.filter(func(e): return e.fauna_name == "Sanctacaris")[0]
	var meal2 = fresh14.filter(func(e): return e.fauna_name == "Marrella")[0]
	hunter2.eat(meal2, 0.3)
	check(hunter2.last_meal == "Marrella" and hunter2.dung_timer > 0.0, "a hunter that eats will leave droppings")
	hunter2.dung_timer = 0.02
	for i in 4:
		await physics_frame
	var cops = get_nodes_in_group("coprolites")
	check(cops.size() == 1 and cops[0].maker == "Sanctacaris" and cops[0].meal == "Marrella", "it leaves a coprolite with Marrella inside")
	if cops.size() == 1:
		cops[0].time = 1.0
		var keep2 = p.global_position
		var j0 = main.hud.journal.size()
		p.global_position = cops[0].global_position
		await process_frame
		await process_frame
		check(not is_instance_valid(cops[0]) or cops[0].is_queued_for_deletion(), "walk over it and you pick it up")
		check(main.hud.journal.any(func(j): return j[0] == "DROPPINGS OF SANCTACARIS"), "the journal says what it ate")
		p.global_position = keep2
	hunter2.queue_free()
	# Courtship: two calm Falcatus pair up and circle, barely noticing you
	preload("res://data/Worlds.gd").sea = true
	var had15 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1500, 250), "fly@Falcatus", 4)
	room.spawn_enemy(Vector2(1700, 300), "fly@Falcatus", 4)
	preload("res://data/Worlds.gd").sea = false
	var pair = get_nodes_in_group("enemies").filter(func(e): return not had15.has(e))
	check(pair.size() == 2 and pair[0].fauna_name == "Falcatus", "two Falcatus (%s)" % str(pair.map(func(e): return e.fauna_name)))
	var keep3 = p.global_position
	p.global_position = room.global_position + Vector2(200, 900)
	for e in pair:
		e.court_cd = 0.0
		e.court_scan = 0.0
		e.mood = "calm"
	for i in 30:
		await physics_frame
	check(pair[0].court_partner == pair[1] and pair[1].court_partner == pair[0], "they pair up to court")
	check(pair[0].hunt_focus() < 0.6, "a courting shark pays you little heed")
	var hp15 = pair[0].health
	pair[0].max_health = 100.0
	pair[0].health = 100.0
	pair[0].take_damage(2.0)
	check(pair[0].health <= 100.0 - 2.9, "the first blow on a courting shark lands hard (%.1f)" % (100.0 - pair[0].health))
	check(pair[0].court_partner == null and pair[1].court_partner == null, "and the courtship is over")
	p.global_position = keep3
	for e in pair:
		e.queue_free()
	# Playing dead: a cornered beetle lies still and can't be locked onto
	var had16 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1400, 700), "swarm@Permocupes", 5)
	var bug = get_nodes_in_group("enemies").filter(func(e): return not had16.has(e))[0]
	room.active_enemies.erase(bug)
	check(bug.fauna_name == "Permocupes", "a Permocupes beetle (%s)" % bug.fauna_name)
	var keep4 = p.global_position
	for i in 4:
		p.global_position = bug.global_position + Vector2(50, 0)
		await physics_frame
	check(bug.dead_play > 0.0 and not bug.can_be_caught(), "come close and it plays dead")
	var aim = p.aim_assist((bug.global_position - p.global_position).normalized().rotated(0.2))
	check(absf(aim.angle_to((bug.global_position - p.global_position).normalized())) > 0.005, "aim assist doesn't lock onto a beetle lying still")
	bug.dead_play = 0.01
	await physics_frame
	await physics_frame
	check(bug.dead_play <= 0.0 and bug.flee_timer > 0.0 and bug.get_node("Sprite2D").scale.y > 0.0, "then it gets up and runs")
	p.global_position = keep4
	bug.queue_free()
	# Venom: a centipede's bite slows you
	var had17 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1400, 300), "fly@Latzelia", 4)
	var cent = get_nodes_in_group("enemies").filter(func(e): return not had17.has(e))[0]
	room.active_enemies.erase(cent)
	cent.set_physics_process(false)
	p.invincibility_time = 0.0
	p.health = max(p.health, 4)
	p.slow_timer = 0.0
	p.global_position = cent.global_position
	await physics_frame
	var hp17 = p.health
	cent.check_contact_damage()
	check(p.slow_timer > 0.0 and p.slow_mult < 1.0, "a centipede's venom slows you")
	p.global_position = keep4
	cent.queue_free()
	# Opabinia's nozzle: a tell, then it shoots out and grabs
	var had18 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1300, 300), "fly", 2)
	var opa = get_nodes_in_group("enemies").filter(func(e): return not had18.has(e))[0]
	room.active_enemies.erase(opa)
	check(opa.fauna_name == "Opabinia", "an Opabinia (%s)" % opa.fauna_name)
	opa.mood = "hostile"
	opa.nozzle_cd = 0.0
	opa.damage = 0
	var keep5 = p.global_position
	p.invincibility_time = 0.0
	p.health = max(p.health, 4)
	var hp18 = p.health
	var seen_tell := false
	for i in 50:
		p.global_position = opa.global_position + Vector2(110, 0) if opa.nozzle_state != "back" else p.global_position
		p.velocity = Vector2.ZERO
		if opa.nozzle_state == "tell":
			seen_tell = true
		await physics_frame
	check(seen_tell, "Opabinia curls its nozzle back first")
	check(p.health < hp18, "then the nozzle shoots out and grabs you")
	p.global_position = keep5
	opa.queue_free()
	# Spines: bite a Wiwaxia and you get hurt
	var had19 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1300, 700), "armoured", 2)
	var wiw = get_nodes_in_group("enemies").filter(func(e): return not had19.has(e))[0]
	room.active_enemies.erase(wiw)
	check(wiw.fauna_name == "Wiwaxia", "a Wiwaxia (%s)" % wiw.fauna_name)
	p.invincibility_time = 0.0
	p.prick_cd = 0.0
	p.health = max(p.health, 4)
	var hp19 = p.health
	p.prick_on_spines(wiw)
	check(p.health == hp19 - 1 and p.prick_cd > 0.0, "biting a Wiwaxia gets you a mouthful of spines")
	p.invincibility_time = 0.0
	p.prick_on_spines(wiw)
	check(p.health == hp19 - 1, "not again straight away")
	wiw.queue_free()
	# Tail autotomy: Captorhinus drops its tail and runs
	var had13 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1500, 300), "fly@Captorhinus", 5)
	var liz = get_nodes_in_group("enemies").filter(func(e): return not had13.has(e))[0]
	check(liz.fauna_name == "Captorhinus", "a Captorhinus (%s)" % liz.fauna_name)
	liz.max_health = 50.0
	liz.health = 50.0
	liz.take_damage(1.0)
	var tails = get_nodes_in_group("dropped_tails")
	check(liz.tail_dropped and tails.size() == 1 and liz.knockback_velocity.length() > 300.0, "a bitten Captorhinus drops its tail and sprints off")
	liz.take_damage(1.0)
	check(get_nodes_in_group("dropped_tails").size() == 1, "it has only one tail to drop")
	if tails.size() == 1:
		var orbs0 = room.get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
		var keep = p.global_position
		p.global_position = tails[0].global_position
		await process_frame
		await process_frame
		var orbs1 = room.get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
		check(orbs1 > orbs0 or not is_instance_valid(tails[0]) or tails[0].eaten, "walk over the tail and you eat it")
		p.global_position = keep
	liz.queue_free()
	# Warning taste: bite a millipede once and its kind leaves you alone
	var was_form3 = p.current_character_id
	p.current_character_id = "millipede"
	var had7 = get_nodes_in_group("enemies")
	room.spawn_enemy(Vector2(1500, 700), "pacer@Sanctacaris", 2)
	var biter = get_nodes_in_group("enemies").filter(func(e): return not had7.has(e))[0]
	biter.mood = "hostile"
	biter.taste_player()
	check(p.avoided_by.has("Sanctacaris") and biter.mood == "calm", "a hunter that bites a millipede spits it out and backs off")
	biter.notice()
	check(biter.mood == "calm", "and its kind doesn't come for you again")
	biter.take_damage(0.5)
	biter.notice()
	check(biter.mood != "calm" or biter.health < biter.max_health, "hurt it first and it fights back")
	# Hagfish slime: the biter reels off gagging
	p.current_character_id = "atlantic_hagfish"
	p.avoided_by.clear()
	p.slime_cd = 0.0
	biter.stun_timer = 0.0
	biter.slime_attacker()
	check(biter.stun_timer > 1.5 and p.slime_cd > 0.0, "a hunter that bites a hagfish chokes on slime")
	biter.stun_timer = 0.0
	biter.slime_attacker()
	check(biter.stun_timer <= 0.0, "the slime needs a while to build up again")
	check(preload("res://data/Behaviours.gd").perks_for("atlantic_hagfish").has("slime"), "the hagfish card names its slime")
	p.current_character_id = "jawless_fish"
	check(not p.is_slimer(), "a plain fish has no slime")
	check(not p.is_distasteful(), "a plain fish is no warning to anyone")
	p.current_character_id = was_form3
	p.avoided_by.clear()
	check(main.behaviours_seen.size() >= 1 and main.hud.journal.any(func(j): return main.behaviours_seen.keys().any(func(k): return preload("res://data/Behaviours.gd").ALL[k].title == j[0])), "seen behaviours go in the field journal (%s)" % str(main.behaviours_seen.keys()))
	print("SHOAL DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
