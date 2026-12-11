# RakeMarks.gd
# Sweep-feeding scrapes (Enemy.RAKERS). Hibbertopterus raked the mud with
# the comb-like spines of its front legs and sieved out small animals: each
# sweep leaves a fan of fine scratches either side of its path, and now and
# then a morsel it missed. Shell crushers (Janassa) leave little heaps of
# broken shell instead. One layer per room, on the floor under everyone.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const LIFE := 25.0
const MAX_MARKS := 40
var marks: Array = [] # [pos, angle, born, size, kind]
var time := 0.0
var redraw_t := 0.0
var pen = preload("res://InkBatch.gd").new()

static func for_room(room: Node) -> Node2D:
	for c in room.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("RakeMarks.gd"):
			return c
	var n = load("res://rooms/RakeMarks.gd").new()
	room.add_child(n)
	return n

func _ready():
	z_index = -2

func add(pos: Vector2, angle: float, size: float = 1.0, kind: String = "rake"):
	marks.append([pos, angle, time, size, kind])
	if marks.size() > MAX_MARKS:
		marks.pop_front()
	queue_redraw()

func _process(delta: float):
	time += delta
	while marks.size() > 0 and time - marks[0][2] > LIFE:
		marks.pop_front()
	redraw_t -= delta
	if redraw_t <= 0.0:
		redraw_t = 0.5
		queue_redraw()

func _draw():
	pen.begin(self)
	for m in marks:
		var a = 1.0 - (time - m[2]) / LIFE
		var col = Color(INK, 0.65 * a)
		var z: float = m[3]
		var fwd = Vector2.from_angle(m[1])
		if m[4] == "shell":
			# Shell hash: curved shards of a cracked brachiopod or clam
			for k in 6:
				var o: Vector2 = m[0] + Vector2.from_angle(m[1] + k * 1.9) * (4.0 + k * 2.2) * z
				var a0 = m[1] + k * 2.7
				pen.draw_arc(o, 5.0 * z, a0, a0 + 1.6, 6, col, 1.5, true)
				pen.draw_line(o + Vector2.from_angle(a0) * 5.0 * z, o + Vector2.from_angle(a0 + 1.6) * 5.0 * z, Color(col, col.a * 0.7), 1.0, true)
			continue
		var side = fwd.orthogonal()
		# Two fans of comb scratches, swept in arcs out to each side
		for s in [-1.0, 1.0]:
			for k in 4:
				var base: Vector2 = m[0] + (side * s * (14.0 + k * 5.0) + fwd * (k * 4.0 - 8.0)) * z
				var pts := PackedVector2Array()
				for j in 5:
					var t = j / 4.0
					pts.append(base + (side * s * t * 24.0 - fwd * sin(t * PI) * 8.0) * z)
				pen.draw_polyline(pts, col, 1.6, true)
	pen.flush()
