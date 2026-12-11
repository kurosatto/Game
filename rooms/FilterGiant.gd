# FilterGiant.gd
# A gentle giant (data/SpecialRooms.gd "aegirocassis", Ordovician).
# Aegirocassis, from the Fezouata beds of Morocco, was a radiodont, a kin of
# Anomalocaris, but over 2 m long and no hunter: its head appendages carried
# long combs of fine spines that strained plankton from the water, like a
# baleen whale 480 million years before whales. It swam with two rows of
# flaps down each side.
# Here it cruises slowly through, raking up the drifting plankton ahead of
# it. Eat what you can before its combs take it. Its flaps push you aside;
# it pays you no mind. Swim beside it for a while to watch it feed.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const PLANKTON := 70
const EAT_NEAR := 28.0
const PER_ORB := 8
const SPEED := 70.0
const LENGTH := 330.0
const COMB_REACH := 150.0
const BODY_R := 70.0      # flaps push you out of this
const WATCH_NEAR := 300.0
const WATCH_TIME := 1.6
const GIANT_FACT = "Aegirocassis, from the 480-million-year-old Fezouata beds of Morocco, was a radiodont, a relative of the hunter Anomalocaris, but over 2 metres long and harmless. Its head appendages bore combs of fine spines that strained plankton from the water, the way a baleen whale feeds. It swam with two rows of flaps down each side, and its fossil showed how those flaps became the two branches of arthropod legs."

var floor_num: int = 3
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var area: Rect2
var plankton: Array = [] # {pos, vel, fade}
var pos := Vector2.ZERO   # the giant, room-local
var dir := Vector2.RIGHT
var lane_y: float = 540.0
var away: float = 0.0     # seconds left before it swims back in
var watch: float = 0.0
var eaten_by_giant: int = 0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = 1
	player = get_tree().get_first_node_in_group("player")
	area = room.interior_rect(40.0)
	if not state.has("eaten"):
		state["eaten"] = 0
		state["watched"] = false
	for i in PLANKTON:
		plankton.append(_mote(Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))))
	_enter(randf() < 0.5)
	# Start it already part way across, so it is there when you come in
	pos.x = lerp(area.position.x, area.end.x, 0.3 if dir.x > 0 else 0.7)

func _mote(p: Vector2) -> Dictionary:
	return {"pos": p, "vel": Vector2.from_angle(randf() * TAU) * randf_range(6.0, 18.0), "fade": 0.0}

func _enter(from_left: bool):
	dir = Vector2.RIGHT if from_left else Vector2.LEFT
	lane_y = randf_range(lerp(area.position.y, area.end.y, 0.25), lerp(area.position.y, area.end.y, 0.75))
	pos = Vector2(area.position.x - LENGTH if from_left else area.end.x + LENGTH, lane_y)

func head() -> Vector2:
	return pos

func mouth() -> Vector2:
	return pos + dir * 30.0

func _physics_process(delta: float):
	time += delta
	if away > 0.0:
		away -= delta
		if away <= 0.0:
			_enter(dir.x < 0)
	else:
		# A slow, steady cruise with a gentle weave
		var want = Vector2(dir.x, sin(time * 0.5) * 0.25).normalized()
		pos += want * SPEED * delta
		pos.y = lerp(pos.y, lane_y + sin(time * 0.5) * 40.0, 0.5 * delta)
		if (dir.x > 0 and pos.x > area.end.x + LENGTH + 40.0) or (dir.x < 0 and pos.x < area.position.x - LENGTH - 40.0):
			away = 3.0
	var lp = Vector2(-9999, -9999)
	var alive = player and is_instance_valid(player) and player.health > 0
	if alive:
		lp = player.global_position - room.global_position
	var m = mouth()
	for p in plankton:
		p.fade = min(1.0, p.fade + delta * 0.8)
		p.pos += (p.vel + Vector2(sin(time + p.vel.x), cos(time * 0.8 + p.vel.y)) * 6.0) * delta
		if not area.grow(60.0).has_point(p.pos):
			p.vel = (area.get_center() - p.pos).normalized() * p.vel.length()
		# The combs rake plankton in towards the mouth
		var to = m - p.pos
		if away <= 0.0 and to.length() < COMB_REACH and to.dot(dir) < 0.0:
			p.pos += to.normalized() * 150.0 * delta
			if to.length() < 26.0:
				eaten_by_giant += 1
				_respawn(p)
				continue
		if alive and p.fade > 0.5 and p.pos.distance_to(lp) < EAT_NEAR:
			_eat(p)
	if alive and away <= 0.0:
		_flap_push(lp, delta)
		if not state.watched:
			if lp.distance_to(pos - dir * LENGTH * 0.4) < WATCH_NEAR:
				watch += delta
				if watch >= WATCH_TIME:
					_watched()
			else:
				watch = max(0.0, watch - delta)
	queue_redraw()

# Plankton drifts back in somewhere else
func _respawn(p: Dictionary):
	var q = _mote(Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y)))
	p.pos = q.pos
	p.vel = q.vel
	p.fade = 0.0

func _eat(p: Dictionary):
	state.eaten = int(state.eaten) + 1
	SoundManager.play_sfx("hit_soft", randf_range(1.6, 1.9), -14.0)
	if int(state.eaten) % PER_ORB == 0:
		var orb = load("res://BiomassOrb.gd").new()
		orb.value = 0.04
		orb.element = "P"
		orb.position = p.pos
		room.add_child(orb)
	_respawn(p)

# Its body is no wall, but its beating flaps push you aside
func _flap_push(lp: Vector2, delta: float):
	var tail = pos - dir * LENGTH * 0.85
	var seg = Geometry2D.get_closest_point_to_segment(lp, pos, tail)
	var d = lp.distance_to(seg)
	if d < BODY_R:
		var out = (lp - seg).normalized() if d > 0.5 else dir.orthogonal()
		player.global_position += out * (BODY_R - d) * min(1.0, 6.0 * delta) + dir * SPEED * delta

func _watched():
	state.watched = true
	player.popup_text(player.global_position + Vector2(0, -60), "FILTER FEEDER", Color(0.95, 0.88, 0.7))
	var m = get_tree().get_first_node_in_group("main")
	if m and m.get("hud") and m.hud.has_method("note_journal"):
		m.hud.note_journal("AEGIROCASSIS", GIANT_FACT, "")

# ---- Drawing: seen from above, head first ----
func _giant():
	var n = dir.orthogonal()
	var ink = Color(INK, 0.95)
	var skin = Color(0.88, 0.78, 0.6, 0.95)
	var flap_col = Color(0.84, 0.72, 0.54, 0.85)
	var segs := 11
	var seg_len = (LENGTH - 70.0) / segs
	# Trunk flaps, two rows a side, beating in a wave from head to tail
	for k in segs:
		var c = pos - dir * (60.0 + seg_len * (k + 0.5))
		var w = lerp(44.0, 16.0, k / float(segs - 1))
		var beat = sin(time * 3.0 - k * 0.7)
		for side in [1.0, -1.0]:
			var root = c + n * side * w * 0.8
			var reach = w * 1.25 + 14.0 + beat * 8.0
			var sweep = -dir * beat * 9.0
			var tip = root + n * side * reach + sweep
			var flap := PackedVector2Array([root - dir * seg_len * 0.55, tip - dir * seg_len * 0.35, tip + dir * seg_len * 0.25, root + dir * seg_len * 0.45])
			pen.draw_colored_polygon(flap, flap_col)
			flap.append(flap[0])
			pen.draw_polyline(flap, Color(INK, 0.75), 1.2, true)
			# veins on the flap
			pen.draw_line(root, tip, Color(INK, 0.35), 0.9, true)
	# Trunk body
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for k in segs + 1:
		var c = pos - dir * (50.0 + seg_len * k)
		var w = lerp(40.0, 12.0, k / float(segs))
		left.append(c + n * w)
		right.append(c - n * w)
	var body := PackedVector2Array(left)
	for k in range(segs, -1, -1):
		body.append(right[k])
	pen.draw_colored_polygon(body, skin)
	pen.draw_polyline(left, ink, 1.8, true)
	pen.draw_polyline(right, ink, 1.8, true)
	for k in range(1, segs):
		pen.draw_line(left[k], right[k], Color(INK, 0.45), 1.0, true)
	# Tail fan
	var tail = pos - dir * (50.0 + seg_len * segs)
	for a in [-0.5, 0.0, 0.5]:
		var t2 = tail - dir.rotated(a) * 40.0
		var blade := PackedVector2Array([tail + n * 6.0, t2, tail - n * 6.0])
		pen.draw_colored_polygon(blade, flap_col)
		blade.append(blade[0])
		pen.draw_polyline(blade, Color(INK, 0.7), 1.1, true)
	# Head shield (three plates: one on top, two at the sides)
	var shield := PackedVector2Array()
	for i in 20:
		var a = TAU * i / 20.0
		shield.append(pos + dir * cos(a) * 56.0 + n * sin(a) * 42.0)
	pen.draw_colored_polygon(shield, skin)
	shield.append(shield[0])
	pen.draw_polyline(shield, ink, 2.0, true)
	pen.draw_line(pos + dir * 50.0, pos - dir * 48.0, Color(INK, 0.5), 1.2, true)
	for side in [1.0, -1.0]:
		var pl := PackedVector2Array()
		for i in 9:
			var a = lerp(-1.2, 1.2, i / 8.0)
			pl.append(pos + dir * sin(a) * 44.0 + n * side * (22.0 + cos(a) * 14.0))
		pen.draw_polyline(pl, Color(INK, 0.55), 1.1, true)
		# Eyes on short stalks
		var e = pos + dir * 30.0 + n * side * 44.0
		pen.draw_line(pos + dir * 26.0 + n * side * 34.0, e, ink, 2.0, true)
		pen.draw_circle(e, 7.0, Color(0.15, 0.1, 0.06, 0.95))
		pen.draw_circle(e + dir * 1.5, 1.6, Color(0.95, 0.9, 0.78, 0.9))
	# Frontal appendages: curved arms with long combs of fine spines
	for side in [1.0, -1.0]:
		var sweep = sin(time * 1.6 + side) * 0.18
		var base = pos + dir * 48.0 + n * side * 18.0
		var arm := PackedVector2Array()
		for i in 8:
			var t = i / 7.0
			var a = side * (0.25 - t * 1.25 + sweep)
			arm.append(base + dir.rotated(a) * t * 110.0)
		pen.draw_polyline(arm, ink, 3.0, true)
		for i in range(1, 8):
			var at: Vector2 = arm[i]
			var along = (arm[i] - arm[i - 1]).normalized()
			var inward = along.orthogonal() * -side
			var spine = at + inward * 46.0 + along * 10.0
			pen.draw_line(at, spine, Color(INK, 0.8), 1.4, true)
			# fine setae on each spine: the filter
			for s in 4:
				var q = at.lerp(spine, (s + 1) / 5.0)
				pen.draw_line(q, q + along * 7.0, Color(INK, 0.35), 0.7, true)

func _draw():
	pen.begin(self)
	for p in plankton:
		var a = p.fade
		pen.draw_circle(p.pos, 5.0, Color(0.98, 0.94, 0.8, 0.8 * a))
		pen.draw_arc(p.pos, 5.0, 0.0, TAU, 8, Color(INK, 0.55 * a), 1.0, true)
		pen.draw_line(p.pos + Vector2(-3, 0), p.pos + Vector2(3, 0), Color(INK, 0.4 * a), 0.8, true)
	pen.flush()
	if away <= 0.0:
		_giant()
		pen.flush()
