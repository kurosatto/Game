# migrationtest.gd
# A crowd on the move (Room.spawn_migration): in most eras some fight rooms
# get a column of travelling animals that swims across and leaves; harmless,
# not part of the fight, and it passes only once.
# Run: godot --headless --path . -s res://tools/migrationtest.gd
extends SceneTree
var failures := 0
var out := OS.get_environment("SHOT_DIR")

func check(ok: bool, what: String):
	print("MIGRATION %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

func _initialize():
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20: await process_frame
	var p = main.player
	var found = null
	for attempt in 4:
		main.floor_number = int(OS.get_environment("FLOOR")) if OS.get_environment("FLOOR") != "" else 2
		main.generate_floor()
		await process_frame
		for pos in main.dungeon_rooms:
			var d = main.dungeon_rooms[pos]
			if d.type == 1 and d.special == "" and d.lair == "":
				d.special_state = {}
				d.has_initialized_contents = false
				# Force a roll that has a migration
				d.special_state["migration"] = true
				d.special_state["migration_dir"] = 1.0
				d.special_state["migration_y"] = 540.0
				d.special_state["swarm"] = 0
				found = pos
				break
		if found != null:
			break
	main.current_room_pos = found
	main.load_room(found)
	for i in 3: await physics_frame
	var room = main.current_room_node
	for e in room.active_enemies.duplicate():
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	room.active_enemies.clear()
	var migr = room.get_children().filter(func(c): return c.has_meta("migrant"))
	check(migr.size() >= 10, "a column of %d travellers" % migr.size())
	check(migr.all(func(e): return e.damage == 0 and not room.active_enemies.has(e)), "harmless and not part of the fight")
	var x0 := 0.0
	for e in migr: x0 += e.global_position.x
	x0 /= migr.size()
	for i in 240:
		p.global_position = room.global_position + Vector2(960, 800)
		await physics_frame
	var live = migr.filter(func(e): return is_instance_valid(e) and not e.dead)
	var x1 := 0.0
	for e in live: x1 += e.global_position.x
	x1 /= max(1, live.size())
	check(live.is_empty() or x1 > x0 + 200.0, "they travel across (%.0f -> %.0f)" % [x0, x1])
	if out != "":
		main.get_node("VisionFog").set_vision(10, true)
		main.hud.item_banner.visible = false
		var mid = live[0].global_position if not live.is_empty() else room.global_position + Vector2(960, 540)
		for i in 30:
			p.global_position = live[0].global_position + Vector2(-260, 260) if not live.is_empty() and is_instance_valid(live[0]) else mid
			main.get_node("VisionFog").set_vision(10, true)
			await physics_frame
		root.get_texture().get_image().save_png(out + "/migration.png")
	var gone := false
	for i in 60 * 75:
		p.global_position = room.global_position + Vector2(960, 800)
		await physics_frame
		if migr.all(func(e): return not is_instance_valid(e) or e.dead):
			gone = true
			break
	check(gone, "and then they are gone, out the far side")
	main.load_room(found)
	for i in 3: await physics_frame
	check(main.current_room_node.get_children().filter(func(c): return c.has_meta("migrant")).is_empty(), "it passes only once")
	print("MIGRATION DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
