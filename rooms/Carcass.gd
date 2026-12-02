# Carcass.gd
# What is left after a kill: a little heap of shell, scraps and bone, with a
# scent rising off it in wavy ink lines. Small scavenging prey in the room
# (Marrella, roachoids, little fish: most small animals take carrion) come to
# pick at it, and while they feed they hardly look up, so a kill can be bait:
# wait by it and catch them at the meal. Fed scavengers are fatter, worth
# more when caught. It is eaten away, or fades after LIFE seconds.
# Enemy.die() leaves one for every animal that isn't small prey or a boss.
extends Node2D

const LIFE := 30.0
const BITES := 10.0 # seconds of nibbling before it's picked clean
const INK := Color(0.24, 0.15, 0.08)

var radius: float = 22.0
var left: float = BITES
var age: float = 0.0
var seed_val: int = 0
var pen = preload("res://InkBatch.gd").new()
var bits: Array = [] # [offset, angle, length, kind]

func _ready():
	add_to_group("carcasses")
	z_index = -1
	seed_val = randi()
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in 7:
		var off = Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf()) * 0.8
		bits.append([off, rng.randf() * TAU, rng.randf_range(0.35, 0.8) * radius, rng.randi() % 3])

func alive() -> bool:
	return age < LIFE and left > 0.0

# A scavenger feeding: true while there is anything left
func nibble(delta: float) -> bool:
	if not alive():
		return false
	left -= delta
	return true

func _process(delta: float):
	age += delta
	if age > LIFE + 1.0 or left <= -1.0:
		queue_free()
		return
	if left <= 0.0:
		left -= delta
	queue_redraw()

func _draw():
	var fade = clamp(min(LIFE + 1.0 - age, 1.0 + left), 0.0, 1.0)
	var eaten = clamp(left / BITES, 0.25, 1.0)
	pen.begin(self)
	var ink = Color(INK.r, INK.g, INK.b, 0.85 * fade)
	var wash = Color(0.45, 0.32, 0.2, 0.22 * fade)
	# A pale stain where it lies, shrinking as it's eaten
	pen.draw_circle(Vector2.ZERO, radius * eaten, wash)
	for b in bits:
		var o: Vector2 = b[0] * eaten
		var d = Vector2.from_angle(b[1]) * b[2] * 0.5 * eaten
		match b[3]:
			0: # a shell plate: a curved stroke
				pen.draw_arc(o, b[2] * 0.45 * eaten, b[1], b[1] + 2.2, 8, ink, 2.2, true)
			1: # a bone or spine: a line with knobbed ends
				pen.draw_line(o - d, o + d, ink, 2.4, true)
				pen.draw_circle(o - d, 2.4, ink)
				pen.draw_circle(o + d, 2.4, ink)
			_: # a scrap: a dot
				pen.draw_circle(o, 2.6, ink)
	# Scent rising off it in wavy lines, as long as there is something left
	if left > 0.0:
		var sc = Color(INK.r, INK.g, INK.b, 0.35 * fade)
		for k in 3:
			var x0 = (k - 1) * radius * 0.6
			var pts = PackedVector2Array()
			var t = fmod(age * 0.6 + k * 0.33, 1.0)
			for j in 7:
				var y = -radius * 0.6 - j * 8.0 - t * 16.0
				pts.append(Vector2(x0 + sin(age * 2.5 + j * 0.9 + k) * 5.0, y))
			pen.draw_polyline(pts, Color(sc.r, sc.g, sc.b, sc.a * (1.0 - t * 0.6)), 1.6, true)
	pen.flush()
