# BiteScar.gd
# A healed bite on a trilobite's shell (Enemy.SCAR_HEALERS): a W-shaped
# notch in the edge, its rim thickened where the shell grew back. Cambrian
# trilobites carry many healed injuries like this, and about 70 % of them
# are on the right side (Babcock 1993): predators struck from one side, or
# the trilobites turned one way to escape. Drawn on the right flank.
# Hangs on the Sprite2D (forward is -Y) or on the drawn body (forward +X,
# set rotation PI/2); scale undoes the parent's so `edge` is in pixels.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
var edge: float = 30.0
var scars: int = 1
var pen = preload("res://InkBatch.gd").new()

func add_scar():
	scars = min(scars + 1, 3)
	queue_redraw()

func _draw():
	pen.begin(self)
	for i in scars:
		# Right flank, one behind the other; the third goes on the left
		var side = -1.0 if i == 2 else 1.0
		var y = -edge * 0.25 + i * edge * 0.32 if i < 2 else edge * 0.1
		var x = side * edge * 0.85
		var d = 9.0 + edge * 0.2
		var pts = PackedVector2Array([
			Vector2(x, y - d), Vector2(x - side * d * 0.7, y - d * 0.45), Vector2(x - side * d * 0.35, y),
			Vector2(x - side * d * 0.7, y + d * 0.45), Vector2(x, y + d)])
		# The bite: a paper-pale gap, then the healed rim in ink
		pen.draw_colored_polygon(pts, Color(0.95, 0.9, 0.78, 1.0))
		pen.draw_polyline(pts, Color(INK, 0.95), 2.6, true)
		pen.draw_line(pts[1] + Vector2(-side * 2.5, 0), pts[3] + Vector2(-side * 2.5, 0), Color(INK, 0.45), 1.2, true)
	pen.flush()
