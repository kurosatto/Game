# shelltest.gd
# Empty cephalopod shells (rooms/EmptyConch.gd): a dead Orthoceras leaves its
# shell as cover; you can hide in it, and it stays on a revisit.
# Run: godot --headless --path . -s res://tools/shelltest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("SHELL %s: %s" % ["ok" if ok else "FAIL", what])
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
	room.spawn_enemy(Vector2(960, 540), "charger@Orthoceras", 3)
	var o = room.active_enemies.back()
	var n0 = room.room_data.covers.size()
	p.invincibility_time = 99.0
	p.global_position = room.global_position + Vector2(400, 900)
	o.take_damage(9999)
	for i in 40: await physics_frame
	var shells = room.get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("EmptyConch.gd") and not c.is_queued_for_deletion())
	check(shells.size() == 1 and room.room_data.covers.size() == n0 + 1, "a dead Orthoceras leaves its empty shell (%d)" % shells.size())
	if shells.size() > 0:
		var s = shells[0]
		check(not s.coiled and s.is_in_group("covers"), "a straight shell, used as cover")
		main.behaviour_quiet_until = 0
		for i in 60:
			p.global_position = s.global_position
			p.velocity = Vector2.ZERO
			await physics_frame
		check(p.cover_time > 0.0, "you can hide in it")
		check(main.behaviours_seen.has("shell_shelter"), "hiding in shells goes in the journal")
		var dir = OS.get_environment("SHOT_DIR")
		if dir != "":
			p.global_position = s.global_position + Vector2(0, 160)
			main.hud.item_banner.visible = false
			for i in 10: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(dir.path_join("empty_shell.png"))
		main.load_room(main.current_room_pos)
		for i in 10: await physics_frame
		room = main.current_room_node
		var again = room.get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("EmptyConch.gd"))
		check(again.size() >= 1, "the shell is still there on a revisit")
	print("SHELL done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
