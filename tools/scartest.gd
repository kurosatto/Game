# scartest.gd
# Healed bites on trilobites (Enemy.SCAR_HEALERS, rooms/BiteScar.gd): some
# start scarred; one that is hurt and left alone heals half and keeps a notch.
# Run: godot --headless --path . -s res://tools/scartest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("SCAR %s: %s" % ["ok" if ok else "FAIL", what])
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
	var ts: Array = []
	for i in 24:
		room.spawn_enemy(Vector2(700 + (i % 6) * 110, 330 + (i / 6) * 120), "pacer@Olenoides", 2)
		ts.append(room.active_enemies.back())
	for i in 3: await physics_frame
	var scarred = ts.filter(func(e): return e.scar_node != null)
	check(scarred.size() >= 1 and scarred.size() <= 16, "some trilobites start scarred (%d of 24)" % scarred.size())
	for e in ts:
		e.stun_timer = 99.0
	p.invincibility_time = 99.0
	p.stealth = 1.0
	var t = ts.filter(func(e): return e.scar_node == null)[0]
	var hp0 = t.max_health
	t.take_damage(hp0 * 0.6)
	var hurt = t.health
	main.behaviour_quiet_until = 0
	for i in int(t.HEAL_WAIT * 60) + 30:
		p.global_position = t.global_position + Vector2(-200, 0)
		await physics_frame
	check(t.health > hurt + 0.1, "left alone, a hurt trilobite heals (%.1f -> %.1f)" % [hurt, t.health])
	check(t.scar_node != null, "and keeps the scar")
	check(main.behaviours_seen.has("healed_bite"), "healed bites go in the journal")
	var dir = OS.get_environment("SHOT_DIR")
	if dir != "":
		main.hud.item_banner.visible = false
		p.global_position = t.global_position + Vector2(0, 110)
		print("healed at ", t.global_position - room.global_position, " rot ", t.get_node("Sprite2D").rotation)
		var cam = main.get_viewport().get_camera_2d()
		if cam:
			cam.zoom = Vector2(2.5, 2.5)
		for i in 10: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir.path_join("healed_bite.png"))
	print("SCAR done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
