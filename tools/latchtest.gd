# latchtest.gd
# Lampreys latch on (Player.LATCHERS): swim into a bigger animal, hang on its
# flank feeding, out of reach of its jaws, then let go (after a while, or by
# pulling away).
# Run: godot --headless --path . -s res://tools/latchtest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("LATCH %s: %s" % ["ok" if ok else "FAIL", what])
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
	room.spawn_enemy(Vector2(1000, 540), "pacer@Megalograptus", 3)
	var e = room.active_enemies.back()
	e.max_health = 400.0
	e.health = 400.0
	p.current_character_id = "sea_lamprey"
	check(p.is_latcher(), "a sea lamprey is a latcher")
	p.global_position = e.global_position + Vector2(-110, 0)
	main.behaviour_quiet_until = 0
	Input.action_press("move_right")
	var latched := false
	for i in 60:
		await physics_frame
		if p.latch_on == e:
			latched = true
			break
	Input.action_release("move_right")
	check(latched, "swimming into a bigger animal, it latches on")
	var hp0 = e.health
	var php = p.health
	var gap0 = p.global_position - e.global_position
	for i in 90:
		p.invincibility_time = 0.0
		await physics_frame
	check(e.health < hp0, "hanging on, it feeds (%.0f -> %.0f)" % [hp0, e.health])
	check(p.health >= php, "the host can't bite it (%d -> %d)" % [php, p.health])
	check((p.global_position - e.global_position).distance_to(gap0) < 30.0, "it is carried along on the flank")
	check(main.behaviours_seen.has("latch"), "latching goes in the journal")
	for i in int(p.LATCH_TIME * 60):
		await physics_frame
	check(p.latch_on == null, "it lets go after a while")
	# Pulling away lets go at once
	for i in 90: await physics_frame
	p.global_position = e.global_position + Vector2(-110, 0)
	Input.action_press("move_right")
	for i in 60:
		await physics_frame
		if p.latch_on == e:
			break
	Input.action_release("move_right")
	check(p.latch_on == e, "it latches on again")
	Input.action_press("move_left")
	for i in 3: await physics_frame
	Input.action_release("move_left")
	check(p.latch_on == null, "pulling away lets go")
	p.current_character_id = "ancestral_collar_cell"
	check(not p.is_latcher(), "a cell can't latch")
	# Mantis shrimps smash shells (Player.CRUSHERS)
	p.current_character_id = "mantis_shrimp_line"
	check(p.is_crusher(), "a mantis shrimp crushes shells")
	print("LATCH done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
