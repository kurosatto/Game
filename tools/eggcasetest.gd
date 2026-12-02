# eggcasetest.gd
# Palaeoxyris shark egg cases in sea-world fight rooms (rooms/EggCases.gd):
# rest on a capsule to tear it open for yolk; opened ones stay open on a
# revisit. SHOT_DIR (xvfb) saves a picture.
# Run: godot --headless --path . -s res://tools/eggcasetest.gd
extends SceneTree
var failures := 0
var out := OS.get_environment("SHOT_DIR")

func check(ok: bool, what: String):
	print("EGGCASE %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

var CL
var ORB

func _initialize():
	CL = load("res://rooms/EggCases.gd")
	load("res://data/Worlds.gd").sea = true
	ORB = load("res://BiomassOrb.gd")
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20: await process_frame
	var p = main.player
	var found = null
	var rooms := 0
	for attempt in 6:
		main.floor_number = 4 + attempt % 2
		load("res://data/Worlds.gd").sea = true
		main.generate_floor()
		await process_frame
		for pos in main.dungeon_rooms:
			var d = main.dungeon_rooms[pos]
			if d.type != 1 or d.special != "" or d.lair != "":
				continue
			rooms += 1
			main.current_room_pos = pos
			main.load_room(pos)
			await physics_frame
			var c = main.current_room_node.get_children().filter(func(n): return n.get_script() == CL)
			if not c.is_empty() and found == null:
				found = pos
		if found != null:
			break
	check(found != null, "some sea-world fight rooms have egg cases (%d rooms looked at)" % rooms)
	if found == null:
		quit(1)
		return
	main.load_room(found)
	for i in 3: await physics_frame
	var room = main.current_room_node
	for e in room.active_enemies.duplicate():
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	room.active_enemies.clear()
	var th = room.get_children().filter(func(n): return n.get_script() == CL)[0]
	check(th.caps.size() >= 3, "a cluster of %d capsules" % th.caps.size())
	var t0 = th.caps[0]
	var total_tubes = th.caps.size()
	var ca0 = float(p.elements.get("P", 0.0))
	var orbs0 = room.get_children().filter(func(n): return n.get_script() == ORB).size()
	main.behaviour_quiet_until = 0
	for i in 80:
		p.global_position = th.global_position + t0.pos
		p.velocity = Vector2.ZERO
		await physics_frame
	check(t0.open, "resting on a capsule tears it open")
	var orbs1 = room.get_children().filter(func(n): return n.get_script() == ORB).size()
	check(orbs1 > orbs0 or float(p.elements.get("P", 0.0)) > ca0, "the yolk spills elements")
	check(main.behaviours_seen.has("egg_case"), "the egg case goes in the journal")
	if out != "":
		main.get_node("VisionFog").set_vision(10, true)
		main.hud.item_banner.visible = false
		p.global_position = th.global_position + Vector2(-120, 110)
		th.opening = 1
		th.open_t = 0.6
		for i in 3: await process_frame
		print("EGGCASE at ", th.get_global_transform_with_canvas().origin)
		root.get_texture().get_image().save_png(out + "/egg_cases.png")
	main.load_room(found)
	for i in 3: await physics_frame
	var th2 = main.current_room_node.get_children().filter(func(n): return n.get_script() == CL)
	check(not th2.is_empty() and th2[0].caps[0].open and th2[0].left() == total_tubes - 1, "a revisit keeps them open")
	print("EGGCASE DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
