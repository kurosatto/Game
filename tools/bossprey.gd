# bossprey.gd
# Small prey in the boss room (Room.spawn_boss_prey): they flee the boss,
# and the boss eats any that blunder into it and heals a little
# (BossBase.snap_prey). They are not part of the fight.
#   godot --headless --path . -s res://tools/bossprey.gd
extends SceneTree
var fails := 0
func check(ok: bool, what: String):
	print("BOSSPREY %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		fails += 1

func _initialize():
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30: await process_frame
	var p = main.player
	p.max_health = 999
	p.health = 999
	main.floor_number = 2
	main.generate_floor()
	await process_frame
	var bpos = null
	for pos in main.dungeon_rooms:
		if main.dungeon_rooms[pos].type == 3:
			bpos = pos
	main.current_room_pos = bpos
	main.load_room(bpos)
	for i in 5:
		await physics_frame
	var room = main.current_room_node
	var boss = get_nodes_in_group("bosses")[0]
	var prey = room.get_children().filter(func(c): return c.get("enemy_type") == "skittish" and not c.dead)
	check(prey.size() >= 6, "prey caught in the boss room (%d)" % prey.size())
	for i in 180:
		p.invincibility_time = 9.0
		await physics_frame
	var left = prey.filter(func(e): return is_instance_valid(e) and not e.dead)
	print("BOSSPREY %d of %d still alive after 3 s" % [left.size(), prey.size()])
	prey = left
	check(prey.all(func(e): return not room.active_enemies.has(e)), "not part of the fight")
	var d0 := 0.0
	for e in prey: d0 += e.global_position.distance_to(boss.global_position)
	boss.health = boss.max_health * 0.5
	var h0 = boss.health
	var victim = prey[0]
	for i in 20:
		if not is_instance_valid(victim) or victim.dead:
			break
		victim.global_position = boss.global_position
		p.invincibility_time = 9.0
		await physics_frame
	check(not is_instance_valid(victim) or victim.dead, "the boss snaps up prey that blunders into it")
	check(boss.health > h0, "and the meal heals it (%.1f -> %.1f)" % [h0, boss.health])
	print("BOSSPREY DONE failures=%d" % fails)
	quit(1 if fails > 0 else 0)
