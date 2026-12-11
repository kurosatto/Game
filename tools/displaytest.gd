# displaytest.gd
# Threat display (Enemy.THREATENERS): a scorpion rears up when you come near;
# back off and it settles, stay and it attacks.
# Run: godot --headless --path . -s res://tools/displaytest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("DISPLAY %s: %s" % ["ok" if ok else "FAIL", what])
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
	for trial in 2:
		room.spawn_enemy(Vector2(960, 540), "pacer@Pulmonoscorpius", 4)
		var e = room.active_enemies.back()
		e.mood = "calm"
		e.lurk_in = null
		e.lurk_settled = false
		e.set_meta("no_lurk", true)
		p.invincibility_time = 99.0
		main.behaviour_quiet_until = 0
		p.stealth = 1.0
		var near = e.global_position + Vector2(-e.aggro_radius * 0.3, 0)
		var started := false
		for i in 30:
			p.global_position = near
			p.velocity = Vector2.ZERO
			await physics_frame
			if e.display_time > 0.0:
				started = true
				break
		check(started and e.mood == "calm", "trial %d: it rears up in warning, still calm (%s)" % [trial, e.mood])
		var stay = trial == 1
		for i in int(e.DISPLAY_TIME * 60) + 20:
			p.global_position = near if stay else e.global_position + Vector2(-e.aggro_radius * 2.5, 0)
			p.velocity = Vector2.ZERO
			await physics_frame
		if stay:
			check(e.mood != "calm", "stay, and it attacks (%s)" % e.mood)
		else:
			check(e.mood == "calm", "back off, and it settles (%s)" % e.mood)
			check(main.behaviours_seen.has("threat_display"), "the display goes in the journal")
		room.active_enemies.erase(e)
		e.queue_free()
		await physics_frame
	print("DISPLAY done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
