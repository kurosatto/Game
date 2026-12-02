# rushtest.gd
# Feeding rush (rooms/FeedingRush.gd): small prey caught one after another
# build an ink tally over your head, and from the third catch on each one
# spills extra elements. A pause longer than the window ends it.
# Run: godot --headless --path . -s res://tools/rushtest.gd
# Shot: SHOT_DIR=dir xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/rushtest.gd
extends SceneTree
var failures := 0
var out := OS.get_environment("SHOT_DIR")

func check(ok: bool, what: String):
	print("RUSH %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failures += 1

func orbs(room) -> int:
	return room.get_children().filter(func(c): return c.get_script() == preload("res://BiomassOrb.gd")).size()

func _initialize():
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20: await process_frame
	var p = main.player
	main.floor_number = 2
	main.generate_floor()
	await process_frame
	var target = null
	for pos in main.dungeon_rooms:
		var d = main.dungeon_rooms[pos]
		if d.type == 1 and d.special == "" and d.lair == "":
			target = pos
			break
	main.load_room(target)
	for i in 3: await physics_frame
	var room = main.current_room_node
	for c in room.get_children():
		if c.is_in_group("enemies"):
			c.queue_free()
	room.active_enemies.clear()
	await physics_frame
	main.hud.item_banner.visible = false
	p.global_position = room.global_position + Vector2(960, 600)
	var prey: Array = []
	for i in 7:
		room.spawn_enemy(Vector2(700 + i * 80, 380), "skittish@Marrella", 2)
		var e = room.active_enemies.back()
		room.active_enemies.erase(e)
		prey.append(e)
	await physics_frame
	var counts: Array = []
	for i in 6:
		var before = orbs(room)
		prey[i].take_damage(9999.0)
		await physics_frame
		await physics_frame
		counts.append(orbs(room) - before)
		for k in 20: await physics_frame
	var rush = p.get_node_or_null("FeedingRush")
	check(rush != null and rush.streak == 6, "six quick catches make a rush of %d" % (rush.streak if rush else -1))
	check(counts[3] > counts[0] and counts[5] > counts[0], "from the third catch on, extra elements spill (%s)" % str(counts))
	if out != "":
		for i in 3: await process_frame
		root.get_texture().get_image().save_png(out + "/feeding_rush.png")
	for i in 230: await physics_frame
	check(rush.streak == 0, "a pause ends the rush")
	prey[6].take_damage(9999.0)
	await physics_frame
	check(rush.streak == 1, "the next catch starts again at one")
	# A dragonfly-line form catching prey at speed gets extra
	var was_form = p.current_character_id
	p.current_character_id = "dragonfly_line"
	room.spawn_enemy(Vector2(1300, 380), "skittish@Marrella", 2)
	var fly_prey = room.active_enemies.back()
	room.active_enemies.erase(fly_prey)
	await physics_frame
	var before = orbs(room)
	p.velocity = Vector2(400, 0)
	fly_prey.take_damage(9999.0)
	await physics_frame
	await physics_frame
	var got = orbs(room) - before
	p.current_character_id = was_form
	check(got >= 2, "a dragonfly catching prey at speed gets an extra orb (%d)" % got)
	print("RUSH DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
