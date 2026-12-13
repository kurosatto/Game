# roomclip.gd
# Full-screen gameplay clip: the player wanders and shoots in a real fight
# room so whole-scene motion (animals, scenery, water, particles) can be judged.
# Saves frames as frame_<n>.jpg in SHOT_DIR. Needs a window and --fixed-fps 60:
#   SHOT_DIR=<folder> FRAMES=360 FLOOR=1 godot --fixed-fps 60 --path . --rendering-driver opengl3 -s res://tools/roomclip.gd
extends SceneTree
var out := OS.get_environment("SHOT_DIR")
var FRAMES := int(OS.get_environment("FRAMES")) if OS.get_environment("FRAMES") != "" else 360
var FLOOR := int(OS.get_environment("FLOOR")) if OS.get_environment("FLOOR") != "" else 1
var SCALE := float(OS.get_environment("SCALE")) if OS.get_environment("SCALE") != "" else 1.0

func plan(f: int) -> Array:
	var seg := (f / 50) % 6
	var acts := [["move_right"], ["move_down", "shoot_right"], ["move_left"], ["move_up", "shoot_left"], ["shoot_down"], ["move_right", "move_up"]]
	return acts[seg]

func _initialize():
	for i in 5: await process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	for i in 5: await process_frame
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30: await process_frame
	main.floor_number = FLOOR
	main.generate_floor()
	for pos in main.dungeon_rooms:
		var r = main.dungeon_rooms[pos]
		if r.type == 1 and (pos - main.current_room_pos).length() == 1:
			main.current_room_pos = pos
			main.load_room(pos)
			break
	for i in 20: await process_frame
	main.hud.item_banner.visible = false
	var player = main.player
	player.invincibility_time = 9999.0
	if "max_health" in player:
		player.health = player.max_health
	var held := []
	for f in FRAMES:
		var want = plan(f)
		for a in held:
			if not a in want:
				Input.action_release(a)
		for a in want:
			Input.action_press(a)
		held = want
		player.invincibility_time = 9999.0
		await process_frame
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		if SCALE != 1.0:
			img.resize(int(img.get_width() * SCALE), int(img.get_height() * SCALE), Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/frame_%04d.jpg" % [out, f], 0.85)
	quit()
