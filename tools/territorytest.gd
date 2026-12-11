# territorytest.gd
# Rival griffinflies (Enemy.TERRITORIAL): two calm Meganeura that meet spiral
# round each other and part.
# Run: godot --headless --path . -s res://tools/territorytest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("TERRITORY %s: %s" % ["ok" if ok else "FAIL", what])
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
	main.floor_number = 4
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
	room.spawn_enemy(Vector2(900, 540), "fly@Meganeura", 4)
	var a = room.active_enemies.back()
	room.spawn_enemy(Vector2(1060, 540), "fly@Meganeura", 4)
	var b = room.active_enemies.back()
	# Some rooms wake their animals hostile; this test is about calm rivals
	for e in [a, b]:
		e.mood = "calm"
		e.calm_timer = 0.0
	main.behaviour_quiet_until = 0
	p.invincibility_time = 99.0
	p.stealth = 1.0
	var clashed := false
	for i in 400:
		p.global_position = room.global_position + Vector2(520, 900)
		await physics_frame
		if a.clash > 0.0 and b.clash > 0.0:
			clashed = true
			break
	check(clashed, "two calm griffinflies clash (moods %s %s)" % [a.mood, b.mood])
	for i in 240:
		p.global_position = room.global_position + Vector2(520, 900)
		await physics_frame
	check(a.clash <= 0.0 and b.clash <= 0.0 and a.clash_cd > 0.0, "then they part")
	check(main.behaviours_seen.has("territory"), "the clash goes in the journal")
	check("Tyrannophontes" in a.LURKERS, "Tyrannophontes waits in cover")
	print("TERRITORY done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
