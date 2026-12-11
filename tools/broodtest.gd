# broodtest.gd
# Waptia carrying eggs (Enemy.BROODERS): the clutch shows under the shell and
# spills as food when it dies. With SHOT_DIR (and xvfb) it saves a picture.
# Run: godot --headless --path . -s res://tools/broodtest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("BROOD %s: %s" % ["ok" if ok else "FAIL", what])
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
	main.floor_number = 2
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
	var ws: Array = []
	for i in 8:
		room.spawn_enemy(Vector2(900 + (i % 4) * 90, 460 + (i / 4) * 140), "fly@Waptia", 2)
		ws.append(room.active_enemies.back())
	for i in 3: await physics_frame
	var with_eggs = ws.filter(func(e): return e.brood != null)
	check(with_eggs.size() > 0 and with_eggs.size() < 8, "some Waptia carry eggs (%d of 8)" % with_eggs.size())
	for e in ws: e.stun_timer = 99.0
	p.invincibility_time = 99.0
	p.global_position = (with_eggs[0].global_position + Vector2(-160, 0)) if with_eggs.size() > 0 else room.global_position + Vector2(700, 540)
	var cam = main.get_viewport().get_camera_2d()
	if cam:
		pass
	for i in 10: await process_frame
	var dir = OS.get_environment("SHOT_DIR")
	if dir != "" and with_eggs.size() > 0:
		var img = root.get_texture().get_image()
		img.save_png(dir.path_join("waptia_brood.png"))
	if with_eggs.size() > 0:
		var orbs0 = get_nodes_in_group("orbs").size()
		var count0 = 0
		for c in room.get_children():
			if c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd"): count0 += 1
		main.behaviour_quiet_until = 0
		with_eggs[0].take_damage(9999)
		for i in 5: await physics_frame
		var count1 = 0
		for c in room.get_children():
			if c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd") and c.get("element") == "P": count1 += 1
		check(count1 >= 3, "its eggs spill as food (%d P orbs)" % count1)
		check(main.behaviours_seen.has("brood"), "the eggs go in the journal")
	print("BROOD done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
