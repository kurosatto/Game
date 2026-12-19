# creditsshots.gd
# The MORE page (version line) and the CREDITS page, top and scrolled to the
# Godot licence at the bottom. Needs a window:
#   SHOT_DIR=<folder> xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/creditsshots.gd
extends SceneTree
var out := OS.get_environment("SHOT_DIR")
func snap(name: String):
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	print("SHOT ", name)
func _initialize():
	for i in 5: await process_frame
	var menu = load("res://MainMenu.tscn").instantiate()
	root.add_child(menu)
	for i in 20: await process_frame
	menu.show_more()
	await snap("more")
	menu.show_music_credits()
	await snap("credits_top")
	var scroll: ScrollContainer = null
	for n in menu.find_children("*", "ScrollContainer", true, false):
		if n.is_visible_in_tree():
			scroll = n
	if scroll:
		for i in 4: await process_frame
		scroll.scroll_vertical = 1 << 20
		await snap("credits_bottom")
	print("CREDITS OK")
	quit()
