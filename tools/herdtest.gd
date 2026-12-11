# herdtest.gd
# Herds (Enemy.HERDERS): hurt one Lystrosaurus and the herd bolts together,
# all one way, away from you; one on your far side runs you down.
# Run: godot --headless --path . -s res://tools/herdtest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("HERD %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

func _initialize():
	preload("res://data/Worlds.gd").sea = false
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30: await process_frame
	if main.hud.is_card_up():
		main.hud.dismiss_card()
	var p = main.player
	main.floor_number = 5
	main.generate_floor()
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
	var herd: Array = []
	for at in [Vector2(1100, 500), Vector2(1180, 600), Vector2(1150, 420), Vector2(760, 560)]:
		room.spawn_enemy(at, "fly@Lystrosaurus", 5)
		herd.append(room.active_enemies.back())
	await physics_frame
	p.global_position = room.global_position + Vector2(900, 540)
	p.invincibility_time = 0.0
	p.health = p.max_health
	var start = []
	for e in herd: start.append(e.global_position)
	main.behaviour_quiet_until = 0
	herd[0].take_damage(0.5)
	var hit_while := false
	var h0 = p.health
	for i in 40:
		p.global_position = room.global_position + Vector2(900, 540)
		await physics_frame
		if p.health < h0: hit_while = true
	var away := 0
	for k in 3:
		if herd[k].global_position.x - start[k].x > 60.0: away += 1
	check(herd[1].stampede > 0.0 or herd[1].stampede_cd > 0.0, "hurting one sets the herd off")
	check(away == 3, "the herd bolts away from you (%d of 3)" % away)
	check(hit_while, "one on your far side tramples you")
	check(main.behaviours_seen.has("stampede"), "the stampede goes in the journal")
	print("HERD done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
