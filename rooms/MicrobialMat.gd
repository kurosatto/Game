# MicrobialMat.gd
# A microbial mat (data/SpecialRooms.gd "mat", Ediacaran): before animals
# burrowed, the sea floor was carpeted with bacterial mats, wrinkled like
# elephant skin. Dickinsonia lay on the mat and digested it through its
# underside, then glided on, leaving a faint oval scar each time: chains of
# these feeding traces (Epibaion) end at a Dickinsonia fossil.
# Here mat patches cover the floor. Rest on one and you graze it, a little
# phosphorus and sulphur at a time (a collar cell lives on bacteria). The
# Dickinsonia are grazing the same patches, and a Kimberella scrapes at them
# with its proboscis, leaving fans of paired scratches (Kimberichnus): get to
# the good ones first.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const MAT = Color(0.22, 0.24, 0.12)
const PATCHES := 7
const GRAZERS := 3
const GRAZE := 0.14       # of a patch per second, you
const DICK_GRAZE := 0.07  # of a patch per second, a Dickinsonia
const BITE := 0.14        # each this much grazed drops an orb
const GLIDE := 38.0       # px/s Dickinsonia between patches
const REST := 4.0         # seconds a Dickinsonia lies on a patch

var floor_num: int = 1
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var patches: Array = []   # {pos, r, left, seed, owed}
var scars: Array = []     # [pos, angle, kind] Epibaion ovals, Kimberichnus fans
var grazers: Array = []   # {e, target, rest}
var pen = preload("res://InkBatch.gd").new()
var bite_n: int = 0

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	if not state.has("patches"):
		state["patches"] = _lay()
		state["scars"] = []
	patches = state.patches
	scars = state.scars
	for c in room.get_children():
		if c.is_in_group("obstacles") and c is Node2D and patches.any(func(q): return q.pos.distance_to(c.position) < q.r + 40.0):
			c.queue_free()
	var Special = preload("res://rooms/SpecialRoom.gd")
	for i in GRAZERS:
		var q = patches[(i * 3) % patches.size()]
		var kim = i == GRAZERS - 1
		var e = Special.make_puppet(room, floor_num, "Kimberella" if kim else "Dickinsonia", "pacer" if kim else "tank", q.pos + Vector2(randf_range(-30, 30), randf_range(-30, 30)))
		grazers.append({"e": e, "target": -1, "rest": randf_range(0.5, 2.0), "fan": kim})

func _lay() -> Array:
	var out: Array = []
	var area = room.interior_rect(150.0)
	for attempt in 80:
		if out.size() >= PATCHES:
			break
		var p = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
		var r = randf_range(85.0, 125.0)
		if out.any(func(q): return q.pos.distance_to(p) < q.r + r + 30.0):
			continue
		out.append({"pos": p, "r": r, "left": 1.0, "seed": randi() % 10000, "owed": 0.0})
	return out

func _process(delta: float):
	time += delta
	_graze_player(delta)
	for g in grazers:
		_graze_dick(g, delta)
	queue_redraw()

func patch_at(p: Vector2) -> int:
	for i in patches.size():
		var q = patches[i]
		if q.left > 0.05 and p.distance_to(q.pos) < q.r * (0.45 + 0.45 * q.left):
			return i
	return -1

func _graze_player(delta: float):
	if player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var i = patch_at(player.global_position - room.global_position)
	if i < 0:
		return
	var q = patches[i]
	var take = min(q.left, GRAZE * delta)
	q.left -= take
	q.owed += take
	if q.owed >= BITE:
		q.owed -= BITE
		var orb = load("res://BiomassOrb.gd").new()
		orb.value = 0.03
		orb.element = "P" if bite_n % 2 == 0 else "S"
		bite_n += 1
		orb.position = player.global_position - room.global_position + Vector2.from_angle(randf() * TAU) * 20.0
		room.add_child(orb)
		var main = get_tree().get_first_node_in_group("main")
		if main and main.has_method("note_behaviour"):
			main.note_behaviour("mat_grazing")

func _graze_dick(g: Dictionary, delta: float):
	var e = g.e
	if not is_instance_valid(e):
		return
	e.anim_timer += delta
	if g.target < 0 or patches[g.target].left <= 0.05:
		# Pick the fullest patch nobody else is heading to
		var best = -1
		var best_v = 0.1
		for i in patches.size():
			if grazers.any(func(o): return o != g and o.target == i):
				continue
			var v = patches[i].left - e.position.distance_to(patches[i].pos) / 4000.0
			if v > best_v:
				best_v = v
				best = i
		g.target = best
		g.rest = 0.0
		if best < 0:
			return
	var q = patches[g.target]
	var to = q.pos - e.position
	if to.length() > 12.0 and g.rest <= 0.0:
		e.position += to.normalized() * min(to.length(), GLIDE * delta)
		e.get_node("Sprite2D").rotation = lerp_angle(e.get_node("Sprite2D").rotation, to.angle() + PI / 2, delta * 2.0)
		return
	if g.rest <= 0.0:
		g.rest = REST
	g.rest -= delta
	var take = min(q.left, DICK_GRAZE * delta)
	q.left -= take
	if g.rest <= 0.0 or q.left <= 0.05:
		# Glide on, leaving the oval scar where it lay
		scars.append([e.position, e.get_node("Sprite2D").rotation, "fan" if g.get("fan", false) else "oval"])
		state["scars"] = scars
		g.rest = 0.0
		g.target = -1
		e.position += Vector2.from_angle(randf() * TAU) * 40.0

func _draw():
	for q in patches:
		_draw_patch(q)
	pen.begin(self)
	for s in scars:
		var p: Vector2 = s[0]
		var ax = Vector2.from_angle(s[1] - PI / 2)
		if s.size() > 2 and s[2] == "fan":
			# Kimberichnus: paired scratches fanning out ahead of where it sat
			for k in 9:
				var a = s[1] - PI / 2 + lerp(-0.9, 0.9, k / 8.0)
				var d = Vector2.from_angle(a)
				for side in [-2.5, 2.5]:
					var o = d.orthogonal() * side
					pen.draw_line(p + d * 16.0 + o, p + d * 46.0 + o, Color(INK, 0.45), 1.2, true)
			continue
		var outline := PackedVector2Array()
		for k in 21:
			var a = TAU * k / 20.0
			outline.append(p + ax * cos(a) * 34.0 + ax.orthogonal() * sin(a) * 24.0)
		pen.draw_polyline(outline, Color(INK, 0.45), 1.6, true)
		for k in 7:
			var u = lerp(-0.8, 0.8, k / 6.0)
			pen.draw_line(p + ax * 34.0 * u - ax.orthogonal() * 20.0 * sqrt(1.0 - u * u), p + ax * 34.0 * u + ax.orthogonal() * 20.0 * sqrt(1.0 - u * u), Color(INK, 0.2), 1.0, true)
	pen.flush()

# A wrinkled mat seen from above: an irregular sheet with "elephant skin"
# ridges, shrinking and thinning as it is grazed
func _draw_patch(q: Dictionary):
	if q.left <= 0.02:
		return
	var rng = RandomNumberGenerator.new()
	rng.seed = int(q.seed)
	var r = q.r * (0.45 + 0.55 * q.left)
	var p: Vector2 = q.pos
	var pts := PackedVector2Array()
	for k in 18:
		var a = TAU * k / 18.0
		pts.append(p + Vector2.from_angle(a) * r * rng.randf_range(0.8, 1.1))
	pen.begin(self)
	pen.draw_colored_polygon(pts, Color(MAT, 0.18 + 0.32 * q.left))
	pts.append(pts[0])
	pen.draw_polyline(pts, Color(INK, 0.55), 1.8, true)
	# Elephant-skin ridges: short wavy strokes in a net
	var n = int(14 * q.left) + 4
	for k in n:
		var c = p + Vector2.from_angle(rng.randf() * TAU) * r * sqrt(rng.randf()) * 0.85
		var a = rng.randf() * TAU
		var l = rng.randf_range(10.0, 22.0)
		pen.draw_polyline(PackedVector2Array([c - Vector2.from_angle(a) * l, c + Vector2.from_angle(a + 0.6) * l * 0.2, c + Vector2.from_angle(a) * l]), Color(INK, 0.4), 1.3, true)
	pen.flush()
