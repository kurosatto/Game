# BurstLines.gd
# A shoal bursting apart (flash expansion, Enemy.process_skittish) drawn the
# way a naturalist sketches sudden motion: a ring of short pen strokes
# flicking outward from where the shoal was, gone in a third of a second.
extends Node2D

const LIFE := 0.35
var INK: Color = preload("res://data/EraLook.gd").room_ink()
var radius: float = 70.0
var age: float = 0.0
var angles: Array = []
var pen = preload("res://InkBatch.gd").new()
static var last_at: int = -100000

# One burst at a world position, at most one every 1.2 s
static func burst(parent: Node, world_pos: Vector2, r: float):
	var now = Time.get_ticks_msec()
	if now - last_at < 1200 or parent == null:
		return
	last_at = now
	var b = load("res://rooms/BurstLines.gd").new()
	b.radius = r
	parent.add_child(b)
	b.global_position = world_pos

func _ready():
	z_index = 4
	for i in 12:
		angles.append(TAU * i / 12.0 + randf_range(-0.15, 0.15))

func _process(delta: float):
	age += delta
	if age >= LIFE:
		queue_free()
		return
	queue_redraw()

func _draw():
	var t = age / LIFE
	var a = 1.0 - t
	pen.begin(self)
	for k in angles.size():
		var d = Vector2.from_angle(angles[k])
		var r0 = radius * (0.6 + t * 0.9)
		var r1 = r0 + 26.0 * (1.0 - t * 0.5) * (0.8 + 0.4 * float(k % 2))
		pen.draw_line(d * r0, d * r1, Color(INK, 0.75 * a), 2.4 - t * 1.2, true)
	pen.flush()
