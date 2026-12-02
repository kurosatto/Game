# SilkLine.gd
# Spiders' silk that misses doesn't go to waste: the strand settles across
# the ground as a trip line for a few seconds, and an animal running into it
# is tangled and held a moment. Spiders have laid silk lines on the ground
# to feel for prey since long before orb webs; Carboniferous Arthrolycosa
# had spinnerets. Tear.gd lays one where a silk shot runs out.
extends Node2D

const LIFE := 4.0
const HOLD := 1.3      # seconds a tangled animal is held
const REACH := 16.0    # how close to the strand counts as running into it
const INK := Color(0.32, 0.26, 0.2)

var a: Vector2 = Vector2.ZERO # ends, local
var b: Vector2 = Vector2.ZERO
var age: float = 0.0
var catches: int = 0
var scan: float = 0.0
var sag: float = 0.0
var pen = preload("res://InkBatch.gd").new()

static func lay(parent: Node, end_pos: Vector2, dir: Vector2, length: float = 120.0):
	if parent == null:
		return
	var s = load("res://rooms/SilkLine.gd").new()
	parent.add_child(s)
	s.global_position = end_pos
	s.a = -dir.normalized() * length
	s.b = Vector2.ZERO
	s.sag = randf_range(-8.0, 8.0)

func _ready():
	z_index = -1
	add_to_group("silk_lines")

func _process(delta: float):
	age += delta
	if age >= LIFE or catches >= 2:
		queue_free()
		return
	scan -= delta
	if scan <= 0.0:
		scan = 0.1
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.get("dead") or (e.has_method("is_boss") and e.is_boss()):
				continue
			if float(e.get("stun_timer")) > 0.0:
				continue
			var lp = to_local(e.global_position)
			var r = e.get_node("CollisionShape2D").shape.radius if e.has_node("CollisionShape2D") else 20.0
			if Geometry2D.get_closest_point_to_segment(lp, a, b).distance_to(lp) < REACH + r * 0.5:
				e.stun_timer = HOLD
				e.velocity = Vector2.ZERO
				catches += 1
				SoundManager.play_sfx("atk_silk", 1.4, -8.0)
				var m = get_tree().get_first_node_in_group("main")
				if m and m.has_method("note_behaviour"):
					m.note_behaviour("silk", e.global_position)
				if catches >= 2:
					break
	queue_redraw()

func _draw():
	var fade = clamp((LIFE - age) / 0.6, 0.0, 1.0)
	pen.begin(self)
	var pts := PackedVector2Array()
	for k in 9:
		var t = k / 8.0
		pts.append(a.lerp(b, t) + (b - a).orthogonal().normalized() * sin(t * PI) * sag)
	pen.draw_polyline(pts, Color(INK, 0.55 * fade), 1.3, true)
	# Beads of glue along it, as a pen would dot them
	for k in range(1, 8, 2):
		pen.draw_circle(pts[k], 1.6, Color(INK, 0.6 * fade))
	pen.flush()
