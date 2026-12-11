# DroppedTail.gd
# A tail shed by a fleeing Captorhinus (Enemy.drop_tail): it thrashes where it
# fell, slower and slower, for a few seconds. Walk over it and you eat it, a
# small meal of phosphorus. Left alone it stops moving and fades.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const LIFE := 8.0
const THRASH := 4.0  # seconds it keeps wriggling
const LENGTH := 46.0
const EAT_R := 34.0

var angle: float = 0.0
var col: Color = Color(0.6, 0.65, 0.4)
var time: float = 0.0
var eaten: bool = false
var pen = preload("res://InkBatch.gd").new()

func _ready():
	add_to_group("dropped_tails")
	z_index = 0

func _process(delta: float):
	time += delta
	if time > LIFE:
		queue_free()
		return
	var p = get_tree().get_first_node_in_group("player")
	if not eaten and p and is_instance_valid(p) and p.global_position.distance_to(global_position) < EAT_R:
		eat()
		return
	queue_redraw()

func eat():
	eaten = true
	var orb = load("res://BiomassOrb.gd").new()
	orb.value = 0.05
	orb.element = "P"
	orb.position = position
	if get_parent():
		get_parent().add_child(orb)
	SoundManager.play_sfx("hit_soft", 1.3, -6.0)
	queue_free()

func _draw():
	var fade = clamp((LIFE - time) / 1.5, 0.0, 1.0)
	var wr = clamp(1.0 - time / THRASH, 0.0, 1.0)
	var pts := PackedVector2Array()
	for i in 9:
		var f = i / 8.0
		var off = sin(time * 18.0 * (0.4 + wr) - f * 4.0) * 9.0 * wr * f
		pts.append(Vector2(f * LENGTH, off).rotated(angle))
	pen.begin(self)
	for i in pts.size() - 1:
		var w = lerp(8.0, 1.5, i / 8.0)
		pen.draw_line(pts[i], pts[i + 1], Color(col.darkened(0.15), fade), w + 2.4, true)
		pen.draw_line(pts[i], pts[i + 1], Color(col, fade), w, true)
	pen.draw_polyline(pts, Color(INK, 0.8 * fade), 1.2, true)
	# Scale rings and the clean break at the root
	for i in range(1, 8):
		var n = (pts[i + 1] - pts[i - 1]).normalized().orthogonal() * lerp(5.0, 1.2, i / 8.0)
		pen.draw_line(pts[i] - n, pts[i] + n, Color(INK, 0.55 * fade), 1.0, true)
	pen.draw_circle(pts[0], 4.0, Color(0.6, 0.25, 0.2, fade), true, -1.0, true)
	pen.flush()
