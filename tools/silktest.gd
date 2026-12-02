# silktest.gd
# Spider silk that misses lies as a trip line (rooms/SilkLine.gd): a silk
# shot that runs out lays one, and an animal running into it is held.
# Run: godot --headless --path . -s res://tools/silktest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("SILK %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

func _initialize():
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20: await process_frame
	var p = main.player
	main.floor_number = 4
	main.generate_floor()
	await process_frame
	var target = null
	for pos in main.dungeon_rooms:
		var d = main.dungeon_rooms[pos]
		if d.type == 1 and d.special == "" and d.lair == "":
			target = pos
			break
	main.current_room_pos = target
	main.load_room(target)
	for i in 3: await physics_frame
	var room = main.current_room_node
	for e in room.active_enemies.duplicate():
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	room.active_enemies.clear()
	# A silk shot running out lays a line
	var tear = load("res://Tear.tscn").instantiate()
	tear.projectile_kind = "silk"
	tear.lifetime = 0.05
	tear.velocity = Vector2(600, 0)
	tear.direction = Vector2.RIGHT
	tear.position = Vector2(900, 400)
	room.add_child(tear)
	for i in 10: await physics_frame
	var lines = get_nodes_in_group("silk_lines")
	check(lines.size() == 1, "a silk shot that misses settles as a trip line (%d)" % lines.size())
	# An animal running across it is held
	var line = load("res://rooms/SilkLine.gd")
	line.lay(room, room.global_position + Vector2(1200, 700), Vector2.DOWN, 140.0)
	room.spawn_enemy(Vector2(1120, 640), "skittish@Archimylacris", 4)
	var e = room.active_enemies.back()
	room.active_enemies.erase(e)
	var held := false
	for i in 90:
		p.global_position = room.global_position + Vector2(1000, 640)
		await physics_frame
		if is_instance_valid(e) and e.stun_timer > 0.0:
			held = true
			break
	check(held, "a fleeing animal runs into it and is held")
	print("SILK DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
