# jettest.gd
# Shelled cephalopods jet backwards when hit (Enemy.JETTERS); Euchambersia's bite is venomous.
# Run: godot --headless --path . -s res://tools/jettest.gd
extends SceneTree
var failures := 0

func check(ok: bool, what: String):
	print("JET %s: %s" % ["ok" if ok else "FAIL", what])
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
	main.floor_number = 3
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
	room.spawn_enemy(Vector2(1000, 540), "charger@Orthoceras", 3)
	var o = room.active_enemies.back()
	p.invincibility_time = 99.0
	p.global_position = room.global_position + Vector2(800, 540)
	await physics_frame
	var x0 = o.global_position.x
	main.behaviour_quiet_until = 0
	o.take_damage(0.5)
	for i in 20:
		p.global_position = room.global_position + Vector2(800, 540)
		await physics_frame
	check(o.global_position.x - x0 > 80.0, "a hit Orthoceras jets away from you (%.0f px)" % (o.global_position.x - x0))
	check(main.behaviours_seen.has("jet"), "the jet goes in the journal")
	var x1 = o.global_position.x
	o.take_damage(0.5)
	for i in 10: await physics_frame
	check(absf(o.global_position.x - x1) < 60.0 or o.charge_state != "", "not again straight away")
	check("Euchambersia" in o.VENOM_BITERS, "Euchambersia's bite is venomous")
	# A horseshoe crab hit from behind can be flipped
	room.spawn_enemy(Vector2(1200, 700), "armoured@Lunataspis", 3)
	var hc = room.active_enemies.back()
	await physics_frame
	var got := false
	for k in 30:
		hc.health = hc.max_health
		hc.flip_cd = 0.0
		hc.flipped = 0.0
		p.global_position = hc.global_position + Vector2(-150, 0)
		hc.facing = Vector2.RIGHT # shield faces away from you
		hc.take_damage(0.2)
		if hc.flipped > 0.0:
			got = true
			break
	check(got, "a horseshoe crab hit from behind flips over")
	var h0 = hc.health
	hc.take_damage(1.0)
	check(h0 - hc.health > 1.2, "upside down it takes more (%.2f)" % (h0 - hc.health))
	for i in 130: await physics_frame
	check(hc.flipped <= 0.0 and hc.get_node("Sprite2D").scale.y > 0.0, "it rights itself")
	print("JET done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
