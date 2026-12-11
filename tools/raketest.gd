# raketest.gd
# Hibbertopterus rakes the mud as it forages (Enemy.RAKERS, rooms/RakeMarks.gd).
# Run: godot --headless --path . -s res://tools/raketest.gd (SHOT_DIR + xvfb for a picture)
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("RAKE %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

func _initialize():
	preload("res://data/Worlds.gd").sea = true
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30: await process_frame
	if main.hud.is_card_up():
		main.hud.dismiss_card()
	var p = main.player
	main.floor_number = 4
	main.generate_floor()
	preload("res://data/Worlds.gd").sea = true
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
	room.spawn_enemy(Vector2(960, 540), "tank@Hibbertopterus", 4)
	var h = room.active_enemies.back()
	main.behaviour_quiet_until = 0
	p.invincibility_time = 99.0
	p.stealth = 1.0
	for i in 600:
		p.global_position = h.global_position + Vector2(-380, 160)
		await physics_frame
	var rm = null
	for c in room.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("RakeMarks.gd"):
			rm = c
	check(h.mood != "hostile", "it forages calmly (%s)" % h.mood)
	check(rm != null and rm.marks.size() >= 3, "it leaves rake marks (%d)" % (rm.marks.size() if rm else 0))
	check(main.behaviours_seen.has("sweep_feeding"), "raking goes in the journal")
	var dir = OS.get_environment("SHOT_DIR")
	if dir != "":
		var img = root.get_texture().get_image()
		img.save_png(dir.path_join("hibbertopterus_rake.png"))
	# Janassa crushing shellfish leaves shell hash
	room.spawn_enemy(Vector2(700, 300), "skittish@Janassa", 5)
	var j = room.active_enemies.back()
	var n0 = rm.marks.filter(func(m): return m[4] == "shell").size() if rm else 0
	for i in 400:
		p.global_position = room.global_position + Vector2(1700, 900)
		await physics_frame
	rm = null
	for c in room.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("RakeMarks.gd"):
			rm = c
	var n1 = rm.marks.filter(func(m): return m[4] == "shell").size() if rm else 0
	check(n1 > n0, "Janassa leaves broken shell as it browses (%d)" % n1)
	if dir != "":
		p.global_position = j.global_position + Vector2(-200, 100)
		for i in 8: await process_frame
		root.get_texture().get_image().save_png(dir.path_join("janassa_shells.png"))
	# Campylocephalus, the Permian hibbertopterid, rakes too
	room.spawn_enemy(Vector2(1300, 700), "pacer@Campylocephalus", 5)
	var c5 = room.active_enemies.back()
	var m0 = rm.marks.size() if rm else 0
	for i in 600:
		p.global_position = c5.global_position + Vector2(-380, 160)
		await physics_frame
	for c in room.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("RakeMarks.gd"):
			rm = c
	check(rm != null and rm.marks.size() > m0, "Campylocephalus rakes the mud too (%d -> %d)" % [m0, rm.marks.size() if rm else 0])
	print("RAKE done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
