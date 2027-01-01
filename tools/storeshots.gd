# storeshots.gd
# Google Play / store screenshots: one fight per era with an evolved form of
# that era, full sight, a few animals close by and the player attacking the
# nearest one, framed by the form's own sight. No music tags, no hurt flash. Needs a window and --fixed-fps:
#   SHOT_DIR=<folder> xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
#     --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 60 -s res://tools/storeshots.gd
extends SceneTree
var out := OS.get_environment("SHOT_DIR")
# floor, form id
const SHOTS := [
	[1, "ancestral_collar_cell"],
	[2, "early_arthropod"],
	[3, "nautilus"],
	[4, "scorpion"],
	[5, "synapsid"],
]
func form(id: String) -> Dictionary:
	var L = load("res://data/Lineages.gd")
	for p in L.TREE:
		if L.TREE[p].id == id:
			return L.TREE[p]
	return {}
func snap(name: String):
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	print("SHOT ", name)
func _initialize():
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20: await process_frame
	var sm = root.get_node_or_null("SoundManager")
	for s in SHOTS:
		var floor_num: int = s[0]
		main.floor_number = floor_num
		main.generate_floor()
		for pos in main.dungeon_rooms:
			var r = main.dungeon_rooms[pos]
			if r.type == 1 and (pos - main.current_room_pos).length() == 1:
				main.current_room_pos = pos
				main.load_room(pos)
				break
		var p = main.player
		var f := form(s[1])
		if not f.is_empty():
			p.apply_form(f)
			main._on_player_creature_changed(str(f.get("name", "")), "", Color.WHITE)
		# The form's own sight, so the close camera frames it as in play
		main.get_node("VisionFog").set_vision(p.vision, true)
		var c: Vector2 = p.global_position
		# Bring the room's animals into view around the player
		var n := 0
		for e in get_nodes_in_group("enemies"):
			if n >= 5:
				break
			var a := TAU * n / 5.0 + 0.4
			e.global_position = c + Vector2(cos(a), sin(a)) * (230.0 + 60.0 * (n % 2))
			e.reset_physics_interpolation()
			n += 1
		for i in 40:
			p.health = p.max_health
			p.invincibility_time = 5.0
			await process_frame
		for i in 50:
			p.health = p.max_health
			p.invincibility_time = 5.0
			if i == 40:
				var best = null
				for e in get_nodes_in_group("enemies"):
					if best == null or e.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
						best = e
				if best:
					p.shoot_cooldown = 0.0
					p.shoot_tear((best.global_position - p.global_position).normalized())
			await process_frame
		main.hud.item_banner.visible = false
		if main.hud.hurt_vignette:
			main.hud.hurt_vignette.modulate.a = 0.0
		if sm and sm.music_badge:
			sm.music_badge.visible = false
		if sm and sm.now_playing_box:
			sm.now_playing_box.visible = false
		await snap("era%d_%s" % [floor_num, s[1]])
	quit()
