# Store screenshots: runs evoshots.gd with the music tags hidden (see tools/storeshots.gd).
extends "res://tools/evoshots.gd"
func _process(_d):
	var sm = root.get_node_or_null("SoundManager")
	if sm:
		if sm.music_badge: sm.music_badge.visible = false
		if sm.now_playing_box: sm.now_playing_box.visible = false
	return false
