# cannibaltest.gd
# Xenacanth sharks eat young of their own kind (Enemy.CANNIBALS).
# Run: godot --headless --path . -s res://tools/cannibaltest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("CANNIBAL %s: %s" % ["ok" if ok else "FAIL", what])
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
	main.floor_number = 5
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
	var room = main.current_room_node
	room.room_data.waves_left = 0 # an empty room would call a new wave
	for e in get_nodes_in_group("enemies"):
		room.active_enemies.erase(e)
		e.queue_free()
	for c in room.get_children():
		if c.is_in_group("obstacles") or c.is_in_group("covers"):
			c.queue_free()
	await physics_frame
	room.spawn_enemy(Vector2(800, 540), "charger@Xenacanthus", 5)
	var adult = room.active_enemies.back()
	room.spawn_enemy(Vector2(1100, 540), "charger@Xenacanthus", 5)
	var young = room.active_enemies.back()
	young.make_juvenile()
	await physics_frame
	check(adult.is_cannibal_meal(young), "a grown Xenacanthus sees a young one as a meal")
	check(not young.is_cannibal_meal(adult), "a young one doesn't eat a grown one")
	young.young_of = adult
	check(not adult.is_cannibal_meal(young), "never its own young")
	print("CANNIBAL done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
