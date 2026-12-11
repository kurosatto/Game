# Cloudina.gd
# A thicket of Cloudina, one of the very first animals to build a hard
# skeleton: little tubes of stacked calcite cones, like a pile of ice cream
# cones, lying in the Ediacaran sea floor. Some fossil tubes have neat round
# holes bored through them, the oldest evidence of predation, and here you
# make them: rest against a tube and you bore through to the soft animal
# inside, which gives calcium (the tube) and phosphorus (the animal). Each
# bored tube keeps its hole; the first one names the trace Oichnus.
# Room.spawn_cloudina puts one in some Ediacaran fight rooms.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const BORE_TIME := 1.1
const REACH := 46.0
const STILL := 90.0 # px/s: slower than this counts as resting against it

var tubes: Array = [] # {pos (local), len, angle, bend, bored}
var state: Dictionary = {}
var player: Node2D = null
var pen = preload("res://InkBatch.gd").new()
var boring := -1
var bore_t := 0.0
var time := 0.0

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	tubes = state.get("tubes", [])

static func roll(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var n = rng.randi_range(6, 9)
	for i in n:
		var a = TAU * i / n + rng.randf_range(-0.3, 0.3)
		out.append({"pos": Vector2.from_angle(a) * rng.randf_range(20.0, 90.0) * Vector2(1.3, 0.8),
			"len": rng.randf_range(38.0, 62.0), "angle": rng.randf() * TAU,
			"bend": rng.randf_range(-0.25, 0.25), "bored": false})
	return out

func left() -> int:
	return tubes.filter(func(t): return not t.bored).size()

func _process(delta: float):
	time += delta
	if player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var lp = to_local(player.global_position)
	var near := -1
	for i in tubes.size():
		var t = tubes[i]
		if not t.bored and lp.distance_to(t.pos) < REACH:
			near = i
			break
	var resting = player.velocity.length() < STILL
	if near >= 0 and resting:
		if near != boring:
			boring = near
			bore_t = 0.0
		bore_t += delta
		if bore_t >= BORE_TIME:
			_bore(near)
			boring = -1
	else:
		boring = -1
		bore_t = 0.0
	queue_redraw()

func _bore(i: int):
	var t = tubes[i]
	t.bored = true
	state["tubes"] = tubes
	SoundManager.play_sfx("hit_shell", 1.3, -4.0)
	SettingsManager.buzz(25, 0.5)
	var orb_script = load("res://BiomassOrb.gd")
	for el in ["Ca", "Ca", "P"]:
		var orb = orb_script.new()
		orb.value = 0.06
		orb.element = el
		orb.position = position + t.pos + Vector2.from_angle(randf() * TAU) * 10.0
		get_parent().add_child(orb)
	if preload("res://data/Codex.gd").note_trace("oichnus"):
		var m = get_tree().get_first_node_in_group("main")
		if m and m.has_method("note_new_trace"):
			m.note_new_trace("oichnus")

func _draw():
	pen.begin(self)
	var ink = Color(INK, 0.85)
	var shade = Color(0.45, 0.32, 0.18, 0.22)
	for i in tubes.size():
		var t = tubes[i]
		var dir = Vector2.from_angle(t.angle)
		var n = dir.orthogonal()
		var rings = int(t.len / 7.0)
		var side_a := PackedVector2Array()
		var side_b := PackedVector2Array()
		# Stacked cones: each collar flares a little wider than the one below
		for k in rings + 1:
			var f = float(k) / rings
			var c = t.pos + dir * (f - 0.5) * t.len + n * sin(f * PI) * t.bend * t.len * 0.5
			var w = 4.0 + f * 5.0
			side_a.append(c + n * w)
			side_b.append(c - n * w)
		var body := PackedVector2Array(side_a)
		var rev := side_b.duplicate()
		rev.reverse()
		body.append_array(rev)
		pen.draw_colored_polygon(body, shade)
		pen.draw_polyline(side_a, ink, 1.6, true)
		pen.draw_polyline(side_b, ink, 1.6, true)
		for k in range(1, rings + 1):
			# A collar: a shallow arc where one cone sits in the next
			var a = side_a[k]
			var b = side_b[k]
			var mid = (a + b) * 0.5 - dir * 2.5
			pen.draw_polyline(PackedVector2Array([a, mid, b]), Color(INK, 0.6), 1.1, true)
		# The open mouth of the newest cone
		var mouth = (side_a[rings] + side_b[rings]) * 0.5
		pen.draw_arc(mouth, 9.0, t.angle - PI / 2, t.angle + PI / 2, 8, ink, 1.4, true)
		if t.bored:
			var hole = t.pos + n * 1.5
			pen.draw_circle(hole, 4.6, Color(INK, 0.25))
			pen.draw_arc(hole, 4.6, 0.0, TAU, 14, ink, 1.2, true)
			pen.draw_circle(hole, 2.3, Color(0.1, 0.06, 0.03, 0.9))
		elif i == boring and bore_t > 0.0:
			# Boring through: a ring of ink closing round the spot
			pen.draw_arc(t.pos, 12.0, -PI / 2, -PI / 2 + TAU * bore_t / BORE_TIME, 18, Color(INK, 0.9), 2.2, true)
	pen.flush()
