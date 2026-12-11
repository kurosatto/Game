# EggCases.gd
# Palaeoxyris: spindle-shaped shark egg capsules with a spiral of ridges
# round them, a beak at one end and a long stalk at the other that was wound
# round water plants. They are common Carboniferous and Permian fossils, laid
# by hybodont and xenacanth sharks much as horn sharks and Port Jackson sharks
# still lay spiral egg cases today. Rest against a capsule and you tear it
# open for the yolk inside (phosphorus and iron). Opened ones stay split.
# Room.spawn_egg_cases puts a cluster in some sea-world fight rooms.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const OPEN_TIME := 1.3
const REACH := 58.0
const STILL := 90.0

var caps: Array = [] # {pos (local), angle, len, open}
var state: Dictionary = {}
var player: Node2D = null
var pen = preload("res://InkBatch.gd").new()
var opening := -1
var open_t := 0.0
var time := 0.0

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	caps = state.get("caps", [])

static func roll(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var n = rng.randi_range(3, 5)
	for i in n:
		# Stalks wound round one stem, capsules hanging out from it
		var a = -PI / 2 + rng.randf_range(-1.1, 1.1)
		out.append({"pos": Vector2.from_angle(a) * rng.randf_range(104.0, 132.0), "angle": a,
			"len": rng.randf_range(66.0, 84.0), "open": false})
	return out

func left() -> int:
	return caps.filter(func(c): return not c.open).size()

func _process(delta: float):
	time += delta
	if player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var lp = to_local(player.global_position)
	var near := -1
	for i in caps.size():
		if not caps[i].open and lp.distance_to(caps[i].pos) < REACH:
			near = i
			break
	if near >= 0 and player.velocity.length() < STILL:
		if near != opening:
			opening = near
			open_t = 0.0
		open_t += delta
		if open_t >= OPEN_TIME:
			_open(near)
			opening = -1
	else:
		opening = -1
		open_t = 0.0
	queue_redraw()

func _open(i: int):
	var c = caps[i]
	c.open = true
	state["caps"] = caps
	SoundManager.play_sfx("hit_soft", 1.2, -4.0)
	SettingsManager.buzz(25, 0.5)
	var orb_script = load("res://BiomassOrb.gd")
	for el in ["P", "P", "Fe"]:
		var orb = orb_script.new()
		orb.value = 0.06
		orb.element = el
		orb.position = position + c.pos + Vector2.from_angle(randf() * TAU) * 10.0
		get_parent().add_child(orb)
	var m = get_tree().get_first_node_in_group("main")
	if m and m.has_method("note_behaviour"):
		m.note_behaviour("egg_case", global_position)

func _draw():
	pen.begin(self)
	var ink = Color(INK, 0.85)
	# The plant stem the stalks are wound round
	var stem := PackedVector2Array()
	for k in 9:
		var f = k / 8.0
		stem.append(Vector2(sin(f * 3.0 + time * 0.6) * 5.0, 70.0 - f * 150.0))
	pen.draw_polyline(stem, Color(INK, 0.55), 2.6, true)
	for i in caps.size():
		var c = caps[i]
		var dir = Vector2.from_angle(c.angle + sin(time * 0.8 + i) * 0.05)
		var n = dir.orthogonal()
		var base = c.pos - dir * c.len * 0.5
		var tip = c.pos + dir * c.len * 0.5
		# Stalk: from the stem out to the capsule, with a curl round the stem
		var stalk := PackedVector2Array()
		var from = Vector2(0, c.pos.y * 0.3)
		for k in 7:
			var f = k / 6.0
			stalk.append(from.lerp(base, f) + n * sin(f * PI) * 6.0)
		pen.draw_polyline(stalk, Color(INK, 0.6), 1.1, true)
		pen.draw_arc(from, 5.0, 0.0, TAU * 0.8, 10, Color(INK, 0.5), 1.0, true)
		# Spindle body
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		var steps := 16
		for k in steps + 1:
			var f = float(k) / steps
			var w = pow(sin(f * PI), 0.8) * 11.0
			var p = base.lerp(tip, f)
			a.append(p + n * w)
			b.append(p - n * w)
		var gap = 3.5 if c.open else 0.0
		var body := PackedVector2Array(a)
		var rev := b.duplicate()
		rev.reverse()
		body.append_array(rev)
		pen.draw_colored_polygon(body, Color(0.1, 0.06, 0.03, 0.55) if c.open else Color(0.45, 0.32, 0.18, 0.4))
		var off = n * gap
		var a2 := PackedVector2Array()
		var b2 := PackedVector2Array()
		for p in a: a2.append(p + off)
		for p in b: b2.append(p - off)
		pen.draw_polyline(a2, ink, 1.8, true)
		pen.draw_polyline(b2, ink, 1.8, true)
		# The spiral ridges: slanting bands wound round the capsule
		for k in range(1, steps - 2):
			var p0 = a[k] + off
			var p1 = b[k + 2] - off
			if c.open:
				p1 = p0.lerp(p1, 0.35)
			# Each band bows a little, as it wraps round the far side
			var mid = (p0 + p1) * 0.5 + dir * 2.0
			pen.draw_polyline(PackedVector2Array([p0, mid, p1]), Color(INK, 0.75), 1.3, true)
		# The beak at the far end
		pen.draw_line(tip, tip + dir * 11.0, ink, 1.5, true)
		if i == opening and open_t > 0.0:
			pen.draw_arc(c.pos, 15.0, -PI / 2, -PI / 2 + TAU * open_t / OPEN_TIME, 18, Color(INK, 0.9), 2.2, true)
	pen.flush()
