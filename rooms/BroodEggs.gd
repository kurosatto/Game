# BroodEggs.gd
# A clutch of eggs carried under the shell (Enemy.BROODERS). Waptia fossils
# from the Burgess Shale hold up to about two dozen eggs, tucked under the
# front of the carapace between the legs: the oldest known brood care.
# Hangs on the animal's drawing (PlayerBody space: the head points +X).
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
var eggs: Array = []
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = 1
	z_as_relative = true
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	# Two bunches, one each side of the body, just behind the head
	for side in [-1.0, 1.0]:
		for i in 7:
			eggs.append(Vector2(rng.randf_range(6.0, 22.0), side * rng.randf_range(8.0, 16.0)))

func _draw():
	pen.begin(self)
	for e in eggs:
		pen.draw_circle(e, 5.2, Color(0.95, 0.9, 0.72, 0.95))
		pen.draw_arc(e, 5.2, 0.0, TAU, 10, Color(INK, 0.95), 1.4, true)
		pen.draw_circle(e + Vector2(0.9, -0.9), 1.3, Color(INK, 0.6))
	pen.flush()
