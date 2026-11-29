# inktest.gd
# Checks coleoid inking (rooms/InkCloud.gd, Enemy.squirt_ink): a hurt
# Syllipsimopodi squirts a cloud and jets away from you; aim assist won't
# lock onto it while it's in the ink; it can't ink again straight away; a
# hunter after it loses it. Other animals don't ink.
# With SHOT_DIR (xvfb) it takes a picture of the cloud.
#   godot --headless --path . -s res://tools/inktest.gd
extends SceneTree
var fails := 0
var out := OS.get_environment("SHOT_DIR")
func check(ok: bool, what: String):
	print("  ", "ok   " if ok else "FAIL ", what)
	if not ok:
		fails += 1
func snap(n: String):
	if out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("SHOT ", n)

func _initialize():
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 40: await process_frame
	if main.hud.is_card_up():
		main.hud.dismiss_card()
	var p = main.player
	preload("res://data/Worlds.gd").sea = true
	main.floor_number = 4
	main.generate_floor()
	for i in 5: await process_frame
	if main.hud.is_card_up():
		main.hud.dismiss_card()
	var room = main.current_room_node
	main.get_node("VisionFog").set_vision(10, true)
	for e in get_nodes_in_group("enemies"):
		room.active_enemies.erase(e)
		e.queue_free()
	await physics_frame
	p.global_position = room.global_position + Vector2(700, 540)
	room.spawn_enemy(Vector2(1050, 540), "fly@Syllipsimopodi", 4)
	room.spawn_enemy(Vector2(1050, 800), "fly@Syllipsimopodi", 4)
	var sq = room.active_enemies[0]
	var other = room.active_enemies[1]
	check(sq.fauna_name == "Syllipsimopodi", "spawned Syllipsimopodi (%s)" % sq.fauna_name)
	await physics_frame
	sq.health = 999.0
	sq.max_health = 999.0
	sq.global_position = room.global_position + Vector2(1050, 540)
	var at = sq.global_position
	var aim_before = p.aim_assist(Vector2.RIGHT.rotated(0.15))
	check(aim_before.angle_to(at - p.global_position) < 0.05, "aim assist locks on before it inks")
	other.hunt_target = sq # pretend another animal is hunting it
	sq.take_damage(1.0)
	var clouds = get_nodes_in_group("ink_clouds")
	check(clouds.size() == 1, "one ink cloud squirted (%d)" % clouds.size())
	check(other.hunt_target == null, "a hunter after it loses it")
	check(not sq.can_be_caught(), "it can't be caught while inked")
	for i in 20:
		p.health = p.max_health
		p.invincibility_time = 9.0
		await physics_frame
	var moved = sq.global_position - at
	check(moved.length() > 120.0 and moved.dot(at - p.global_position) > 0.0, "it jets away from you (%.0f px)" % moved.length())
	# Put it back in the middle of the cloud: aim assist can't see it
	sq.global_position = clouds[0].global_position
	var aim_in = p.aim_assist(Vector2.RIGHT.rotated(0.15))
	check(aim_in.is_equal_approx(Vector2.RIGHT.rotated(0.15)), "aim assist ignores it inside the ink")
	await snap("ink_cloud")
	sq.take_damage(1.0)
	check(get_nodes_in_group("ink_clouds").size() == 1, "no second cloud straight away")
	# Not every animal inks
	var before = get_nodes_in_group("ink_clouds").size()
	room.spawn_enemy(Vector2(800, 300), "pacer", 4)
	var pacer = room.active_enemies[-1]
	await physics_frame
	pacer.health = 999.0
	pacer.take_damage(1.0)
	check(get_nodes_in_group("ink_clouds").size() == before, "a %s doesn't ink" % pacer.fauna_name)
	# The cloud thins away
	for i in 260:
		p.health = p.max_health
		p.invincibility_time = 9.0
		await physics_frame
	check(get_nodes_in_group("ink_clouds").size() == 0, "the cloud is gone after a few seconds")
	# Your own ink (sea hare escape) draws the same way but doesn't hide animals
	p.squirt_ink(2.0)
	await process_frame
	var mine = get_nodes_in_group("ink_clouds")
	check(mine.size() == 1 and not mine[0].hides_animals, "your own ink cloud is drawn and lets you aim")
	print("INKTEST done, %d failures" % fails)
	quit(1 if fails > 0 else 0)
