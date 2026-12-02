# cloudinatest.gd
# Cloudina thickets in Ediacaran fight rooms (rooms/Cloudina.gd): rest on a
# tube to bore through it for calcium and phosphorus; the hole stays, and a
# revisit shows the same thicket with the same holes.
# Run: godot --headless --path . -s res://tools/cloudinatest.gd
extends SceneTree
var failures := 0
var out := OS.get_environment("SHOT_DIR")

func check(ok: bool, what: String):
	print("CLOUDINA %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

var CL
var ORB

func _initialize():
	CL = load("res://rooms/Cloudina.gd")
	ORB = load("res://BiomassOrb.gd")
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20: await process_frame
	var p = main.player
	var found = null
	var rooms := 0
	for attempt in 3:
		main.floor_number = 1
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
	check(found != null, "some Ediacaran fight rooms have a Cloudina thicket (%d rooms looked at)" % rooms)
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
	check(th.tubes.size() >= 6, "a thicket of %d tubes" % th.tubes.size())
	var t0 = th.tubes[0]
	var total_tubes = th.tubes.size()
	var ca0 = float(p.elements.get("Ca", 0.0))
	var orbs0 = room.get_children().filter(func(n): return n.get_script() == ORB).size()
	for i in 80:
		p.global_position = th.global_position + t0.pos
		p.velocity = Vector2.ZERO
		await physics_frame
	check(t0.bored, "resting on a tube bores through it")
	var orbs1 = room.get_children().filter(func(n): return n.get_script() == ORB).size()
	check(orbs1 > orbs0 or float(p.elements.get("Ca", 0.0)) > ca0, "boring spills elements")
	check(preload("res://data/Codex.gd").load_traces().has("oichnus"), "the bore hole is named: Oichnus")
	if out != "":
		main.get_node("VisionFog").set_vision(10, true)
		main.hud.item_banner.visible = false
		p.global_position = th.global_position + Vector2(-150, 120)
		th.boring = 1
		th.bore_t = 0.6
		for i in 3: await process_frame
		root.get_texture().get_image().save_png(out + "/cloudina.png")
	main.load_room(found)
	for i in 3: await physics_frame
	var th2 = main.current_room_node.get_children().filter(func(n): return n.get_script() == CL)
	check(not th2.is_empty() and th2[0].tubes[0].bored and th2[0].left() == total_tubes - 1, "a revisit keeps the holes")
	print("CLOUDINA DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
