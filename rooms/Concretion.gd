# Concretion.gd
# An ironstone nodule from Mazon Creek (data/SpecialRooms.gd "concretions",
# Carboniferous sea). In the Pennsylvanian estuary of Illinois, animals
# buried in fast mud were sealed inside lumps of siderite (iron carbonate)
# that grew around them. Collectors split the nodules along the fossil, and
# each half holds one face of it: part and counterpart.
# Attack one a few times (it's an obstacle with take_damage) and it splits
# in two on whatever it holds. Iron spills out of the siderite.
extends StaticBody2D

const HitFX = preload("res://HitFX.gd")
var INK: Color = preload("res://data/EraLook.gd").room_ink()
const HITS := 3
const RX := 58.0
const RY := 42.0
# What Mazon Creek nodules hold: [name, what it is]
const FINDS = {
	"essexella": ["ESSEXELLA", "a jellyfish: most nodules hold nothing but its blob"],
	"euproops": ["EUPROOPS", "a little horseshoe crab"],
	"pohlsepia": ["POHLSEPIA", "a soft, octopus-like cephalopod"],
	"bandringa": ["BANDRINGA", "a young shark with a long snout"],
	"pecopteris": ["PECOPTERIS", "a fern frond washed in from the swamps"],
	"belotelson": ["BELOTELSON", "a shrimp-like crustacean"],
	"esconites": ["ESCONITES", "a bristle worm with its jaws"],
}

var floor_num: int = 6
var idx: int = 0
var find: String = "essexella"
var angle: float = 0.0
var broken: bool = false
var on_broken: Callable = Callable()
var hits: int = 0
var time: float = 0.0
var shake: float = 0.0
var opened: float = 1.0 # 0..1 while the halves fall apart
var jitter: Array = []
var col: CollisionShape2D
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	add_to_group("obstacles")
	collision_layer = 4
	collision_mask = 0
	col = CollisionShape2D.new()
	var shape = CircleShape2D.new()
	shape.radius = RY
	col.shape = shape
	add_child(col)
	col.disabled = broken
	opened = 1.0 if broken else 0.0
	var rng = RandomNumberGenerator.new()
	rng.seed = idx * 7919 + floor_num
	for i in 16:
		jitter.append(rng.randf_range(0.9, 1.06))

func take_damage(_amount: float):
	if broken:
		return
	hits += 1
	shake = 1.0
	SoundManager.play_hit("shell")
	HitFX.pop(get_parent(), global_position + Vector2(randf_range(-20, 20), randf_range(-14, 14)), Color(0.72, 0.5, 0.32), 10.0, 100.0, 0.25)
	if hits >= HITS:
		split_open()

func split_open():
	broken = true
	opened = 0.0
	col.set_deferred("disabled", true)
	preload("res://data/SpecialRooms.gd").spill(get_parent(), position, ["Fe", "Fe", "S"], 1.6, 3)
	SoundManager.play_sfx("hit_glance", 0.7, -2.0)
	HitFX.pop(get_parent(), global_position, Color(0.7, 0.48, 0.3), 26.0, 180.0, 0.35)
	var p = get_tree().get_first_node_in_group("player")
	if p and p.has_method("popup_text"):
		p.popup_text(global_position + Vector2(0, -50), FINDS[find][0], Color(0.95, 0.85, 0.6))
	if on_broken.is_valid():
		on_broken.call(idx)

func _process(delta: float):
	time += delta
	shake = max(0.0, shake - delta * 5.0)
	if broken and opened < 1.0:
		opened = min(1.0, opened + delta * 3.0)
	queue_redraw()

# A rusty-brown lump of siderite with a weathered rind; half = 1 or -1 is
# one split half, its flat face along the long axis's middle
func _edge(a: float) -> Vector2:
	var j = jitter[int(round(fposmod(a, TAU) / TAU * 16.0)) % 16]
	return Vector2(cos(a) * RX, sin(a) * RY) * j

func _nodule(off: Vector2, half: int):
	var pts := PackedVector2Array()
	if half == 0:
		for i in 24:
			pts.append(_edge(TAU * i / 24.0).rotated(angle) + off)
	else:
		var start = -PI * 0.5 if half > 0 else PI * 0.5
		for i in 13:
			var q = _edge(start + PI * i / 12.0)
			if i == 0 or i == 12:
				q.x = 0.0
			pts.append(q.rotated(angle) + off)
	var fill = Color(0.48, 0.31, 0.18, 0.97) if half == 0 else Color(0.84, 0.72, 0.54, 0.95)
	pen.draw_colored_polygon(pts, fill)
	var closed = PackedVector2Array(pts)
	closed.append(pts[0])
	pen.draw_polyline(closed, Color(INK, 0.95), 2.0, true)
	if half != 0:
		# the rusty rind round the pale broken face
		var rind = PackedVector2Array(pts)
		pen.draw_polyline(rind, Color(0.55, 0.35, 0.2, 0.9), 5.0, true)
	if half == 0:
		# weathered bands of the rind, then speckles
		var band := PackedVector2Array()
		for i in 25:
			band.append((_edge(TAU * i / 24.0) * 0.72).rotated(angle) + off)
		pen.draw_polyline(band, Color(INK, 0.45), 1.3, true)
		# rind speckles and a few cracks from the hits
		for k in 6:
			var sp = Vector2(cos(k * 2.1) * RX * 0.55, sin(k * 1.7) * RY * 0.5).rotated(angle) + off
			pen.draw_circle(sp, 2.0, Color(INK, 0.35))
		for k in hits:
			var c0 = Vector2.from_angle(k * 2.3 + angle) * 6.0 + off
			pen.draw_polyline(PackedVector2Array([c0, c0 + Vector2.from_angle(k * 2.3) * 16.0, c0 + Vector2.from_angle(k * 2.3 + 0.5) * 30.0]), Color(INK, 0.8), 1.4, true)

# The fossil on a split face, small and dark: part (mirror = 1) or counterpart (-1)
func _fossil(c: Vector2, mirror: float):
	var ink = Color(0.22, 0.13, 0.07, 0.9)
	var s = Vector2(mirror, 1.0)
	var t = Transform2D(angle, c)
	var P = func(v: Vector2) -> Vector2: return t * (v * s)
	match find:
		"essexella":
			var bell := PackedVector2Array()
			for i in 12:
				var a = PI + PI * i / 11.0
				bell.append(P.call(Vector2(cos(a) * 18.0, sin(a) * 12.0 + 4.0)))
			pen.draw_colored_polygon(bell, Color(ink, 0.45))
			for k in 5:
				var x = -12.0 + k * 6.0
				pen.draw_line(P.call(Vector2(x, 4)), P.call(Vector2(x * 1.1, 20)), Color(ink, 0.5), 1.0, true)
		"euproops":
			var shield := PackedVector2Array()
			for i in 12:
				var a = PI + PI * i / 11.0
				shield.append(P.call(Vector2(cos(a) * 18.0, sin(a) * 13.0)))
			pen.draw_polyline(shield, ink, 1.6, true)
			pen.draw_line(P.call(Vector2(-18, 0)), P.call(Vector2(18, 0)), ink, 1.4, true)
			pen.draw_colored_polygon(PackedVector2Array([P.call(Vector2(-11, 0)), P.call(Vector2(11, 0)), P.call(Vector2(0, 10))]), Color(ink, 0.5))
			pen.draw_line(P.call(Vector2(0, 10)), P.call(Vector2(0, 24)), ink, 1.4, true)
			for side in [-1.0, 1.0]:
				pen.draw_line(P.call(Vector2(side * 18, 0)), P.call(Vector2(side * 22, 8)), ink, 1.2, true)
		"pohlsepia":
			pen.draw_circle(P.call(Vector2(0, -6)), 9.0, Color(ink, 0.45))
			for k in 8:
				var a = PI * 0.25 + PI * 0.5 * k / 7.0
				var root = P.call(Vector2(0, 0))
				pen.draw_polyline(PackedVector2Array([root, P.call(Vector2.from_angle(a) * 12.0), P.call(Vector2.from_angle(a + 0.2) * 22.0)]), Color(ink, 0.7), 1.1, true)
		"bandringa":
			var body := PackedVector2Array([P.call(Vector2(-26, 0)), P.call(Vector2(-10, -5)), P.call(Vector2(14, -4)), P.call(Vector2(24, -9)), P.call(Vector2(22, 0)), P.call(Vector2(24, 8)), P.call(Vector2(14, 4)), P.call(Vector2(-10, 5))])
			pen.draw_colored_polygon(body, Color(ink, 0.4))
			body.append(body[0])
			pen.draw_polyline(body, ink, 1.2, true)
		"pecopteris":
			pen.draw_line(P.call(Vector2(0, 20)), P.call(Vector2(0, -22)), ink, 1.4, true)
			for k in 7:
				var y = 16.0 - k * 5.6
				var w = 12.0 - k * 1.2
				for side in [-1.0, 1.0]:
					pen.draw_line(P.call(Vector2(0, y)), P.call(Vector2(side * w, y - 3.0)), Color(ink, 0.8), 1.6, true)
		"belotelson":
			var pts := PackedVector2Array()
			for k in 8:
				var a = PI * 0.15 + PI * 1.1 * k / 7.0
				pts.append(P.call(Vector2(cos(a) * 16.0, sin(a) * 12.0)))
			pen.draw_polyline(pts, Color(ink, 0.85), 4.0, true)
			for k in range(1, 7):
				pen.draw_line(pts[k], pts[k] + (pts[k] - P.call(Vector2.ZERO)).normalized() * 5.0, Color(ink, 0.6), 1.0, true)
		_:
			var pts := PackedVector2Array()
			for k in 10:
				pts.append(P.call(Vector2(-22.0 + k * 4.8, sin(k * 0.9) * 6.0)))
			pen.draw_polyline(pts, Color(ink, 0.85), 3.0, true)
			for k in range(1, 9):
				for side in [-1.0, 1.0]:
					pen.draw_line(pts[k], pts[k] + Vector2(0, side * 5.0).rotated(angle), Color(ink, 0.5), 0.9, true)

func _draw():
	pen.begin(self)
	var off = Vector2(sin(time * 60.0), cos(time * 47.0)) * 3.0 * shake
	if not broken:
		_nodule(off, 0)
	else:
		# Two halves fall apart: the fossil on one, its mould on the other
		var gap = Vector2.RIGHT.rotated(angle) * (10.0 + 24.0 * opened)
		_nodule(gap, 1)
		_nodule(-gap, -1)
		_fossil(gap + Vector2(RX * 0.45, 0).rotated(angle), 1.0)
		_fossil(-gap - Vector2(RX * 0.45, 0).rotated(angle), -1.0)
	pen.flush()
