# InkCloud.gd
# A cloud of cephalopod ink, drawn in pen and wash like the rest of the
# game (it is, after all, sepia: the pigment is named after the cuttlefish
# Sepia). It bursts out, hangs in the water and thins away. Anything inside
# it is hidden: aim assist won't lock onto an animal in ink (Player.aim_assist)
# and hunters lose an inked animal (Enemy.can_be_caught). Squirted by inking
# animals when hurt (Enemy.squirt_ink) and by inking forms you play
# (Player.squirt_ink, Player.spawn_dash_smoke_cloud).
extends Node2D

const INK = Color(0.17, 0.1, 0.05)
const GROW := 0.35 # seconds to billow out

var radius: float = 130.0
var life: float = 2.6 # seconds before it starts to thin
var fade: float = 1.0
var hides_animals: bool = true # false for your own ink: you can still aim out of it
var drift: Vector2 = Vector2.ZERO # carried a little by the jet that made it
var time: float = 0.0
var puffs: Array = [] # [offset, r, phase]
var wisps: Array = [] # [start, angle, length, curl]

static func covering(tree: SceneTree, pos: Vector2) -> bool:
	for c in tree.get_nodes_in_group("ink_clouds"):
		if is_instance_valid(c) and c.hides_animals and c.covers(pos):
			return true
	return false

func _ready():
	add_to_group("ink_clouds")
	z_index = 6 # over the animals: you really can't see what's inside
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	for i in 9:
		var a = rng.randf() * TAU
		var d = rng.randf_range(0.0, 0.55) * radius
		puffs.append([Vector2.from_angle(a) * d, rng.randf_range(0.35, 0.6) * radius, rng.randf() * TAU])
	for i in 7:
		wisps.append([Vector2.from_angle(TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)) * radius * 0.7,
			TAU * i / 7.0 + rng.randf_range(-0.4, 0.4), rng.randf_range(0.35, 0.6) * radius, rng.randf_range(-2.2, 2.2)])

func strength() -> float:
	if time < life:
		return 1.0
	return clampf(1.0 - (time - life) / fade, 0.0, 1.0)

func size_now() -> float:
	return radius * (1.0 - pow(1.0 - clampf(time / GROW, 0.0, 1.0), 3.0)) * (1.0 + 0.12 * time / (life + fade))

# Thick enough to hide in: the middle, while it hasn't thinned much
func covers(pos: Vector2) -> bool:
	return strength() > 0.35 and global_position.distance_to(pos) < size_now() * 0.8

func _process(delta: float):
	time += delta
	position += drift * delta
	drift = drift.move_toward(Vector2.ZERO, delta * 300.0)
	if time > life + fade:
		queue_free()
		return
	queue_redraw()

func _draw():
	var s = strength()
	var k = size_now() / radius
	# Wash: overlapping soft blobs, darkest in the middle
	for p in puffs:
		var wob = 1.0 + 0.06 * sin(time * 1.7 + p[2])
		var at: Vector2 = p[0] * k + Vector2(sin(time * 0.8 + p[2]), cos(time * 0.6 + p[2])) * 4.0
		draw_circle(at, p[1] * k * wob, Color(INK, 0.38 * s))
		draw_circle(at, p[1] * k * wob * 0.6, Color(INK, 0.3 * s))
	# Pen: ragged outline curls and wisps trailing off the edge
	for w in wisps:
		var pts := PackedVector2Array()
		var a: float = w[1]
		var p: Vector2 = w[0] * k
		for i in 8:
			pts.append(p)
			a += w[3] * 0.12
			p += Vector2.from_angle(a) * w[2] * k / 8.0
		draw_polyline(pts, Color(INK, 0.7 * s), 2.0, true)
