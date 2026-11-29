# yourfossiltest.gd
# Checks your last run's fossil (rooms/YourFossil.gd, Main.place_your_fossil):
# a death in era 2 puts the fossil in one fight room of era 2 only; it can't
# be dug mid-fight; standing on it in a clear room digs it up, gives
# elements and marks the run on the past-runs page; it never comes back.
# Backs up and restores the real progress save.
# With SHOT_DIR (xvfb) it takes pictures before and after digging.
#   godot --headless --path . -s res://tools/yourfossiltest.gd
extends SceneTree
var fails := 0
var out := OS.get_environment("SHOT_DIR")
const P = preload("res://data/Progress.gd")
func check(ok: bool, what: String):
	print("  ", "ok   " if ok else "FAIL ", what)
	if not ok:
		fails += 1
func snap(n: String):
	if out == "":
		return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("SHOT ", n)

func fossil_rooms(main) -> Array:
	var out_rooms: Array = []
	for pos in main.dungeon_rooms:
		if not main.dungeon_rooms[pos].your_fossil.is_empty():
			out_rooms.append(pos)
	return out_rooms

func _initialize():
	var path = ProjectSettings.globalize_path(P.SAVE_PATH)
	var backup = FileAccess.get_file_as_bytes(P.SAVE_PATH) if FileAccess.file_exists(P.SAVE_PATH) else PackedByteArray()
	if FileAccess.file_exists(P.SAVE_PATH):
		DirAccess.remove_absolute(path)
	P.record_run(2, "HORSESHOE CRAB", false, {"path": ["ancestral_collar_cell", "early_arthropod", "chelicerate", "horseshoe_crab"], "world_era": 2, "killer": "Anomalocaris", "kills": 31, "parts": 3})

	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 40: await process_frame
	if main.hud.is_card_up():
		main.hud.dismiss_card()
	var p = main.player
	check(fossil_rooms(main).is_empty(), "no fossil on floor 1 for an era-2 death")
	main.floor_number = 2
	main.generate_floor()
	for i in 5: await process_frame
	if main.hud.is_card_up():
		main.hud.dismiss_card()
	var spots = fossil_rooms(main)
	check(spots.size() == 1, "exactly one fossil room on floor 2 (%d)" % spots.size())
	if spots.is_empty():
		_finish(backup, path)
		return
	var pos = spots[0]
	var data = main.dungeon_rooms[pos]
	check(data.type == 1 and data.special == "" and data.lair == "", "it is a plain fight room")
	data.hazards_rolled = true
	data.hazards = []
	main.current_room_pos = pos
	main.load_room(pos)
	var room = main.current_room_node
	main.get_node("VisionFog").set_vision(10, true)
	await physics_frame
	var f = room.get_node_or_null("YourFossil")
	check(f != null, "the room holds the fossil")
	if f == null:
		_finish(backup, path)
		return
	# Mid-fight: standing on it does nothing
	data.waves_left = 0
	for i in 90:
		p.global_position = f.global_position
		p.health = p.max_health
		p.invincibility_time = 9.0
		await physics_frame
	check(not f.dug, "can't dig it while the room is still a fight (cleared=%s)" % data.cleared)
	for e in get_nodes_in_group("enemies"):
		room.active_enemies.erase(e)
		e.queue_free()
	room.clear_room()
	for i in 10: await physics_frame
	p.global_position = f.global_position + Vector2(-260, 40)
	await snap("1_fossil_waiting")
	var ca_before = float(p.elements.get("Ca", 0.0)) + float(p.elements.get("P", 0.0))
	for i in 30:
		p.global_position = f.global_position + Vector2(20, 10)
		p.velocity = Vector2.ZERO
		await physics_frame
	await snap("2_fossil_digging")
	for i in 60:
		p.global_position = f.global_position + Vector2(20, 10)
		p.velocity = Vector2.ZERO
		await physics_frame
	check(f.dug and data.fossil_dug, "standing on it digs it up")
	# The orbs fly to the player
	for i in 120:
		p.global_position = f.global_position + Vector2(20, 10)
		await physics_frame
	var ca_after = float(p.elements.get("Ca", 0.0)) + float(p.elements.get("P", 0.0))
	check(ca_after > ca_before + 1.5, "its Ca and P are taken in (%.1f -> %.1f)" % [ca_before, ca_after])
	check(P.history()[-1].get("fossil_found", false), "the past run is marked as found")
	p.global_position = f.global_position + Vector2(-300, 60)
	await snap("3_fossil_dug")
	# Same floor again: it's gone for good
	main.generate_floor()
	for i in 5: await process_frame
	check(fossil_rooms(main).is_empty(), "a found fossil isn't placed again")
	check(preload("res://rooms/YourFossil.gd").elements_for("ancestral_collar_cell") == ["P", "S"], "a cell leaves organic P and S")
	_finish(backup, path)

func _finish(backup: PackedByteArray, path: String):
	if backup.is_empty():
		if FileAccess.file_exists(P.SAVE_PATH):
			DirAccess.remove_absolute(path)
	else:
		var fa = FileAccess.open(P.SAVE_PATH, FileAccess.WRITE)
		fa.store_buffer(backup)
		fa.close()
	print("YOURFOSSIL done, %d failures" % fails)
	quit(1 if fails > 0 else 0)
