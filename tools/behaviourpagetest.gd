# behaviourpagetest.gd
# The BEHAVIOUR page of the fossil record (MainMenu.show_behaviours): every
# behaviour in data/Behaviours.gd has a picture and a row, seen ones are
# kept by Codex.note_behaviour. SHOT_DIR (xvfb) saves a picture.
#   godot --headless --path . -s res://tools/behaviourpagetest.gd
extends SceneTree
var fails := 0
func check(ok: bool, what: String):
	print("BEHAVIOURPAGE %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		fails += 1

func _initialize():
	var B = load("res://data/Behaviours.gd")
	var codex = load("res://data/Codex.gd")
	check(B.ORDER.size() == B.ALL.size() and B.ALL.keys().all(func(k): return B.ORDER.has(k)), "every behaviour is in the page order")
	for id in B.ORDER:
		check(ResourceLoader.exists(B.sheet(id)), "%s has a picture (%s)" % [id, B.sheet(id)])
	# Every id the game notes is a real entry
	var used := {}
	var rx = RegEx.new()
	rx.compile("note_behaviour\\(\"([a-z_]+)\"")
	for path in ["res://Enemy.gd", "res://Player.gd", "res://Cover.gd", "res://Tear.gd", "res://bosses/BossBase.gd"] + Array(DirAccess.get_files_at("res://rooms")).filter(func(f): return f.ends_with(".gd")).map(func(f): return "res://rooms/" + f):
		var text = FileAccess.get_file_as_string(path)
		for m in rx.search_all(text):
			used[m.get_string(1)] = path
	check(used.size() >= 10, "found the noted behaviours (%d)" % used.size())
	for id in used:
		check(B.ALL.has(id), "%s (noted in %s) has an entry" % [id, used[id]])
	for id in ["many_eyes", "flash", "cover", "lurk", "ambush", "rush"]:
		codex.note_behaviour(id)
	check(not codex.note_behaviour("flash"), "each is kept once")
	var menu = load("res://MainMenu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	for i in 10: await process_frame
	menu.show_behaviours()
	for i in 5: await process_frame
	var rows = menu.overlay.find_children("*", "PanelContainer", true, false)
	check(rows.size() >= B.ORDER.size(), "a row per behaviour (%d)" % rows.size())
	var out = OS.get_environment("SHOT_DIR")
	if out != "":
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/behaviour_page.png")
		menu.show_fossils()
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/fossils_header.png")
	# PLACES: every special room kind has a picture and a row
	var SR = load("res://data/SpecialRooms.gd")
	for k in SR.KINDS:
		check(ResourceLoader.exists(SR.pic(k)), "place %s has a picture (%s)" % [k, SR.pic(k)])
	codex.note_place("mat")
	check(not codex.note_place("mat") and codex.load_places().has("mat"), "each place is kept once")
	menu.show_places()
	for i in 5: await process_frame
	var prow = menu.overlay.find_children("*", "PanelContainer", true, false)
	check(prow.size() >= SR.KINDS.size(), "a row per place (%d)" % prow.size())
	if out != "":
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/places_page.png")
	print("BEHAVIOURPAGE DONE failures=%d" % fails)
	quit(1 if fails > 0 else 0)
