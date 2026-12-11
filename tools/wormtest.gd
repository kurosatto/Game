# wormtest.gd
# Worms under the mud (rooms/WormBurrows.gd): their heads move, you dig one
# out by standing still on it, a calm trilobite digs out another and leaves
# a Rusophycus mark, and a revisit keeps what happened.
# Run: godot --headless --path . -s res://tools/wormtest.gd
extends SceneTree
var failures := 0
var out := OS.get_environment("SHOT_DIR")

func check(ok: bool, what: String):
	print("WORMS %s: %s" % ["ok" if ok else "FAIL", what])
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
	var data = main.dungeon_rooms[pick]
	var rng = RandomNumberGenerator.new()
	rng.seed = 7
	data.special_state["worms"] = load("res://rooms/WormBurrows.gd").roll(rng, Rect2(400, 300, 1100, 480))
	main.current_room_pos = pick
	main.load_room(pick)
	main.get_node("VisionFog").set_vision(10, true)
	var room = main.current_room_node
	for e in get_nodes_in_group("enemies"):
		room.active_enemies.erase(e)
		e.queue_free()
	for c in room.get_children():
		if c.is_in_group("obstacles") or c.is_in_group("covers"):
			c.queue_free()
	await physics_frame
	var wb = null
	for c in room.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("WormBurrows.gd"):
			wb = c
	check(wb != null, "worm burrows in the room")
	var w0 = wb.state.worms[0]
	var h0 = wb.head(w0)
	for i in 60:
		p.global_position = room.global_position + Vector2(200, 900)
		await physics_frame
	check(wb.head(w0).distance_to(h0) > 5.0, "a worm's head moves under the mud (%.0f px)" % wb.head(w0).distance_to(h0))
	main.behaviour_quiet_until = 0
	var els0 = 0.0
	for k in p.elements: els0 += p.elements[k]
	for i in 60:
		p.global_position = room.global_position + wb.head(w0)
		p.velocity = Vector2.ZERO
		await physics_frame
	check(not w0.alive, "standing still on the head digs the worm out")
	var orbs = room.get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	var els1 = 0.0
	for k in p.elements: els1 += p.elements[k]
	check(orbs > 0 or els1 > els0, "the worm gives elements")
	check(main.behaviours_seen.has("worm_hunt"), "it goes in the journal")
	if out != "":
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/worms.png")
	# A trilobite finds the next worm
	var w1 = wb.state.worms[1]
	var had = get_nodes_in_group("enemies")
	room.spawn_enemy(wb.head(w1) + Vector2(60, 0), "pacer@Olenoides", 2)
	var tri = get_nodes_in_group("enemies").filter(func(e): return not had.has(e))[0]
	tri.mood = "calm"
	tri.aggro_radius = 0.0
	for i in 60 * 6:
		p.global_position = room.global_position + Vector2(200, 900)
		await physics_frame
	check(not w1.alive and wb.state.marks.size() >= 1, "a trilobite digs a worm out and leaves a Rusophycus mark")
	main.load_room(pick)
	await physics_frame
	var wb2 = null
	for c in main.current_room_node.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("WormBurrows.gd"):
			wb2 = c
	check(wb2 != null and not wb2.state.worms[0].alive and wb2.state.marks.size() >= 1, "a revisit keeps the dug burrows and the mark")
	print("WORMS DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
