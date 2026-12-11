# fintest.gd
# Finless fish (Enemy.FINLESS): Sacabambaspis backing off from you turns in
# a wide arc instead of on the spot.
# Run: godot --headless --path . -s res://tools/fintest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("FIN %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

func _initialize():
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30: await process_frame
	if main.hud.is_card_up():
		main.hud.dismiss_card()
	var p = main.player
	main.floor_number = 3
	main.generate_floor()
	var pick = null
	for pos in main.dungeon_rooms:
		var r = main.dungeon_rooms[pos]
		if r.type == 1 and r.special == "" and r.lair == "" and pos != Vector2i(4, 4):
			pick = pos
			break
	main.current_room_pos = pick
	main.load_room(pick)
	main.get_node("VisionFog").set_vision(10, true)
	var room = main.current_room_node
	room.room_data.waves_left = 0 # an empty room would call a new wave
	for e in get_nodes_in_group("enemies"):
		room.active_enemies.erase(e)
		e.queue_free()
	for c in room.get_children():
		if c.is_in_group("obstacles") or c.is_in_group("covers"):
			c.queue_free()
	await physics_frame
	room.spawn_enemy(Vector2(960, 540), "fly@Sacabambaspis", 3)
	var f = room.active_enemies.back()
	f.mood = "calm"
	p.stealth = 1.0
	p.invincibility_time = 99.0
	main.behaviour_quiet_until = 0
	# Come at it from the left, then swing round to the right side
	for i in 30:
		p.global_position = f.global_position + Vector2(-f.aggro_radius * 0.5, 0)
		await physics_frame
	var v0 = f.velocity.normalized()
	for i in 12:
		p.global_position = f.global_position + Vector2(f.aggro_radius * 0.5, 0)
		await physics_frame
	var v1 = f.velocity.normalized()
	var turned = absf(wrapf(v1.angle() - v0.angle(), -PI, PI))
	check(f.temper == "timid", "Sacabambaspis is timid")
	check(turned < 1.2, "it can't turn on the spot (%.2f rad in 0.2 s)" % turned)
	check(main.behaviours_seen.has("finless"), "finless fish go in the journal")
	print("FIN done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
