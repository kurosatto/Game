# windtest.gd
# Roaches feel the air (Enemy.WIND_SENSERS): creep up slowly and they stay
# calm; rush at them and they run from further off.
# Run: godot --headless --path . -s res://tools/windtest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("WIND %s: %s" % ["ok" if ok else "FAIL", what])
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
	preload("res://data/Worlds.gd").sea = false
	main.floor_number = 4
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
	room.spawn_enemy(Vector2(1100, 540), "swarm@Archimylacris", 4)
	var r = room.active_enemies.back()
	r.mood = "calm"
	p.stealth = 1.0
	p.invincibility_time = 99.0
	var reach = r.aggro_radius
	# Creeping: stand at 60% of its normal reach, barely moving
	p.velocity = Vector2(20, 0)
	var slow = r.wind_sense()
	p.velocity = Vector2(300, 0)
	var fast = r.wind_sense()
	check(slow < 0.5 and fast > 1.0, "a creep barely stirs the air, a rush does (%.2f, %.2f)" % [slow, fast])
	main.behaviour_quiet_until = 0
	var noted := false
	for i in 40:
		var at = r.global_position + Vector2(-reach * 0.7, 0)
		p.global_position = at
		p.velocity = Vector2(300, 0)
		await physics_frame
		if main.behaviours_seen.has("wind_sense"):
			noted = true
			break
	check(noted, "rushing at a roach goes in the journal")
	print("WIND done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
