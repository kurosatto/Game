# GiantTracks.gd
# A giant's trackway (data/SpecialRooms.gd "trackway", Carboniferous land).
# Arthropleura, a millipede relative up to 2.6 m long, left trackways half a
# metre wide (Diplichnites cuithensis) on the coal-swamp floors of Scotland
# and Nova Scotia: two bands of many small footprints with nothing between
# them. Most of its body fossils are not bodies but shed skins: like every
# arthropod it grew by moulting, and left the old skin behind.
# Here the track is faint until you walk along it and read it. Follow it far
# enough and you find what the giant left at the end: its shed skin. Rest on
# it to eat the mineral-rich cuticle.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const STEP := 30.0       # one row of footprints every STEP px
const HALF_W := 40.0     # the track is 80 px wide
const READ_NEAR := 150.0
const FOLLOW := 0.7      # read this much of the track to find the end
const EAT_NEAR := 80.0
const EAT_TIME := 1.0
const MOULT_LEN := 270.0
const TRACK_FACT = "Arthropleura, a relative of millipedes up to 2.6 m long, the biggest land arthropod ever, walked the coal swamps on dozens of legs. Its trackways, called Diplichnites cuithensis, are up to half a metre wide: two bands of small footprints with no tail drag between them. Most Arthropleura fossils are not bodies at all but shed skins, left behind as it grew."

var floor_num: int = 4
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var eat_t: float = 0.0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	get_parent().move_child.call_deferred(self, -1)
	player = get_tree().get_first_node_in_group("player")
	if not state.has("track"):
		_lay_track()

# A wandering path across the room, sampled every STEP px
func _lay_track():
	var area = room.interior_rect(170.0)
	var from_left = randf() < 0.5
	var ctrl: Array = []
	for i in 5:
		var t = i / 4.0
		var x = lerp(area.position.x, area.end.x, t if from_left else 1.0 - t)
		ctrl.append(room.free_spot(Vector2(x, randf_range(area.position.y, area.end.y)), 130.0 if i == 4 else 70.0))
	var curve = Curve2D.new()
	for i in ctrl.size():
		var c: Vector2 = ctrl[i]
		var tang = Vector2.ZERO
		if i > 0 and i < ctrl.size() - 1:
			tang = (ctrl[i + 1] - ctrl[i - 1]) * 0.25
		curve.add_point(c, -tang, tang)
	curve.bake_interval = 8.0
	var pts: Array = []
	var length = curve.get_baked_length()
	var d = 0.0
	while d < length - MOULT_LEN * 0.6:
		pts.append(curve.sample_baked(d))
		d += STEP
	state["track"] = pts
	state["read"] = pts.map(func(_p): return false)
	var end_at = curve.sample_baked(length - 8.0)
	var before = curve.sample_baked(length - 60.0)
	state["moult"] = {"pos": room.free_spot(curve.sample_baked(length - MOULT_LEN * 0.45), 110.0), "angle": (end_at - before).angle()}
	state["eaten"] = false

func read_fraction() -> float:
	var r: Array = state.read
	if r.is_empty():
		return 1.0
	return r.filter(func(x): return x).size() / float(r.size())

func found() -> bool:
	return read_fraction() >= FOLLOW

func _physics_process(delta: float):
	time += delta
	if not (player and is_instance_valid(player) and player.health > 0):
		return
	var lp = player.global_position - room.global_position
	var was_found = found()
	var pts: Array = state.track
	for i in pts.size():
		if not state.read[i] and pts[i].distance_to(lp) < READ_NEAR:
			state.read[i] = true
	if found() and not was_found:
		player.popup_text(player.global_position + Vector2(0, -60), "THE TRACK ENDS HERE", Color(0.95, 0.88, 0.7))
		SoundManager.play_sfx("hit_soft", 0.8, -6.0)
	if found() and not state.eaten:
		var m: Vector2 = state.moult.pos
		if m.distance_to(lp) < EAT_NEAR and player.velocity.length() < 90.0:
			eat_t += delta
			if eat_t >= EAT_TIME:
				_eat()
		else:
			eat_t = max(0.0, eat_t - delta)
	queue_redraw()

func _eat():
	state.eaten = true
	for i in 3:
		var orb = load("res://BiomassOrb.gd").new()
		orb.value = 0.05
		orb.element = "Ca"
		orb.position = state.moult.pos + Vector2.from_angle(TAU * i / 3.0) * 30.0
		room.add_child(orb)
	SoundManager.play_sfx("hit_glance", 0.8, -4.0)
	player.popup_text(player.global_position + Vector2(0, -60), "SHED SKIN", Color(0.95, 0.88, 0.7))
	var m = get_tree().get_first_node_in_group("main")
	if m and m.get("hud") and m.hud.has_method("note_journal"):
		m.hud.note_journal("GIANT TRACKS", TRACK_FACT, "")

# One row of Diplichnites: a short series of small prints each side
func _prints(i: int):
	var pts: Array = state.track
	var p: Vector2 = pts[i]
	var nxt: Vector2 = pts[min(i + 1, pts.size() - 1)]
	var prv: Vector2 = pts[max(i - 1, 0)]
	var dir = (nxt - prv).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var n = dir.orthogonal()
	var a = 0.85 if state.read[i] else 0.14
	var ink = Color(INK, a)
	for side in [1.0, -1.0]:
		var stagger = 0.0 if side > 0 else STEP * 0.5
		for k in 3:
			# Each print an oblique dash, angled out from the midline
			var c = p + dir * (stagger + k * 9.0 - 9.0) + n * side * (HALF_W - k * 4.0)
			var slant = (dir * 0.5 + n * side).normalized()
			pen.draw_line(c - slant * 4.0, c + slant * 4.0, ink, 2.2, true)

# The shed skin: a long, hollow run of plates, split open behind the head
func _moult():
	var m: Vector2 = state.moult.pos
	var dir = Vector2.from_angle(state.moult.angle)
	var n = dir.orthogonal()
	var fade = 1.0 if not state.eaten else 0.3
	var ink = Color(INK, 0.9 * fade)
	var plates := 14
	var pl = MOULT_LEN / plates
	var half = MOULT_LEN * 0.5
	# Width along the body: rounded head, broad middle, narrow tail
	var width = func(t: float) -> float: return 42.0 * sqrt(clamp(sin(PI * clamp(t * 1.05, 0.0, 1.0)), 0.0, 1.0)) + 6.0
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 29:
		var t = i / 28.0
		var c = m + dir * (half - t * MOULT_LEN)
		# scalloped edge: one side lobe (paranotum) per plate
		var lobe = 6.0 * absf(sin(t * plates * PI))
		left.append(c + n * (width.call(t) + lobe))
		right.append(c - n * (width.call(t) + lobe))
	var outline := PackedVector2Array(left)
	for i in range(28, -1, -1):
		outline.append(right[i])
	pen.draw_colored_polygon(outline, Color(0.9, 0.82, 0.64, 0.6 * fade))
	pen.draw_polyline(left, ink, 1.8, true)
	pen.draw_polyline(right, ink, 1.8, true)
	# Plate boundaries, with two rows of nodes down the back
	for k in range(1, plates):
		var t = k / float(plates)
		var c = m + dir * (half - t * MOULT_LEN)
		var w = width.call(t)
		pen.draw_line(c + n * w, c - n * w, Color(INK, 0.6 * fade), 1.2, true)
		for side in [1.0, -1.0]:
			pen.draw_circle(c + dir * pl * 0.5 + n * side * w * 0.4, 2.2, Color(INK, 0.55 * fade))
	# Empty leg casings along both sides
	for k in range(1, plates - 1):
		var c = m + dir * (half - pl * (k + 0.5))
		for side in [1.0, -1.0]:
			var root = c + n * side * (width.call((k + 0.5) / plates) + 4.0)
			pen.draw_line(root, root + n * side * 16.0 - dir * 5.0, Color(INK, 0.45 * fade), 1.2, true)
	# The split behind the head, where the animal climbed out
	var head = m + dir * half
	pen.draw_line(head - dir * pl * 2.0, head - dir * pl * 0.8 + n * 7.0, ink, 2.2, true)
	pen.draw_line(head - dir * pl * 0.8 + n * 7.0, head - dir * 4.0 - n * 4.0, ink, 2.2, true)

func _draw():
	pen.begin(self)
	for i in state.track.size():
		_prints(i)
	pen.flush()
	if found():
		_moult()
		if eat_t > 0.0 and not state.eaten:
			pen.draw_arc(state.moult.pos, EAT_NEAR, -PI * 0.5, -PI * 0.5 + TAU * eat_t / EAT_TIME, 32, Color(INK, 0.6), 2.0, true)
		pen.flush()
