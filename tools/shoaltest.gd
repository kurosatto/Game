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
		if c.is_in_group("enemies"):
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
	room.spawn_enemy(Vector2(500, 260), "skittish@Marrella", 2)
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
	room.spawn_enemy(Vector2(500, 540), "skittish@Marrella", 2)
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
	check(not hider.can_be_caught() and p.aim_assist(Vector2.RIGHT) == Vector2.RIGHT, "hidden: hunters can't catch it, aim assist can't see it")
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
	print("SHOAL DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
