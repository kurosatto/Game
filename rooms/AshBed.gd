# AshBed.gd
# Volcanic ash over a frond forest (data/SpecialRooms.gd "ash", Ediacaran).
# At Mistaken Point in Newfoundland, whole sea floors of rangeomorph fronds,
# Charnia and the spindle-shaped Fractofusus, were smothered where they
# stood by falls of volcanic ash settling through the water: an "Ediacaran
# Pompeii". The ash kept their outlines as imprints on the bedding planes.
# Here ash clouds sink onto the floor one patch at a time: a dashed ring
# shows where the next will settle. Caught under it, you are slowed. Fronds
# under it are buried, and you can study their imprints for P.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const FRONDS := 7
const EVERY := 5.5
const TELL := 2.2
const RADIUS := 135.0
const MAX_FALLS := 9
const STUDY_TIME := 0.8
const STUDY_NEAR := 56.0
const S := 1.5 # frond drawing scale
const POMPEII_FACT = "At Mistaken Point in Newfoundland, 565 million years ago, falls of volcanic ash settling through the sea smothered whole forests of fronds where they stood. The ash kept their outlines as imprints, thousands to a bedding plane: Charnia, the spindle-shaped Fractofusus and many more. Because they were buried alive and in place, the beds show how the first large animals lived side by side, and how Fractofusus spread by runners."

var floor_num: int = 1
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var area: Rect2
var fronds: Array = []   # {pos, kind, buried, dug, angle}
var ash: Array = []      # settled patches [pos, radius]
var falling: Dictionary = {} # the next fall: {pos, t}
var next_fall: float = 3.0
var study_t: float = 0.0
var flecks: Array = []
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	get_parent().move_child.call_deferred(self, -1)
	player = get_tree().get_first_node_in_group("player")
	area = room.interior_rect(70.0)
	if not state.has("fronds"):
		var list: Array = []
		for i in FRONDS:
			var p = room.free_spot(Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y)), 50.0)
			list.append({"pos": p, "kind": "charnia" if randf() < 0.55 else "fractofusus", "buried": false, "dug": false, "angle": randf_range(-0.4, 0.4)})
		state["fronds"] = list
		state["ash"] = []
		state["falls"] = 0
	fronds = state.fronds
	ash = state.ash
	for i in 26:
		flecks.append([randf(), randf() * TAU, randf_range(0.6, 1.4)])

func falls_left() -> int:
	return MAX_FALLS - int(state.get("falls", 0))

func _pick_spot() -> Vector2:
	# Ash settles where it will: most often over standing fronds
	var standing = fronds.filter(func(f): return not f.buried)
	if standing.size() > 0 and randf() < 0.75:
		var f = standing[randi() % standing.size()]
		return f.pos + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 60.0)
	return Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))

func _physics_process(delta: float):
	time += delta
	if falling.is_empty():
		if falls_left() > 0 and fronds.any(func(f): return not f.buried):
			next_fall -= delta
			if next_fall <= 0.0:
				falling = {"pos": _pick_spot(), "t": TELL}
	else:
		falling.t -= delta
		if falling.t <= 0.0:
			_settle(falling.pos)
			falling = {}
			next_fall = EVERY * randf_range(0.8, 1.2)
	_study(delta)
	queue_redraw()

func _settle(at: Vector2):
	ash.append([at, RADIUS * randf_range(0.9, 1.1)])
	state["falls"] = int(state.get("falls", 0)) + 1
	SoundManager.play_sfx("hit_soft", 0.6, -6.0)
	for f in fronds:
		if not f.buried and f.pos.distance_to(at) < RADIUS:
			f.buried = true
	if player and is_instance_valid(player) and (player.global_position - global_position).distance_to(at) < RADIUS:
		if player.has_method("apply_slow"):
			player.apply_slow(2.2, 0.45, "ASH")

# Stand still on a buried frond's imprint to study it
func _study(delta: float):
	if not player or not is_instance_valid(player) or player.health <= 0:
		return
	var lp = player.global_position - global_position
	var near = null
	for f in fronds:
		if f.buried and not f.dug and f.pos.distance_to(lp) < STUDY_NEAR:
			near = f
			break
	if near == null or player.velocity.length() > 40.0:
		study_t = 0.0
		return
	study_t += delta
	if study_t < STUDY_TIME:
		return
	study_t = 0.0
	near.dug = true
	var orb_script = load("res://BiomassOrb.gd")
	for el in ["P", "P"]:
		var orb = orb_script.new()
		orb.value = 0.06
		orb.element = el
		orb.position = position + near.pos + Vector2.from_angle(randf() * TAU) * 14.0
		get_parent().add_child(orb)
	SoundManager.play_sfx("hit_soft", 1.2, -4.0)
	var main = get_tree().get_first_node_in_group("main")
	if main and main.get("hud") and main.hud.has_method("note_journal"):
		main.hud.note_journal("EDIACARAN POMPEII", POMPEII_FACT, "res://assets/fauna/%s_sheet.png" % near.kind)

func _frond(f: Dictionary, col: Color, imprint: bool):
	var p: Vector2 = f.pos
	var sway = 0.0 if imprint else 0.06 * sin(time * 1.2 + p.x * 0.01)
	if f.kind == "charnia":
		# A holdfast disc, a stalk and a leaf-shaped frond of branching ribs
		var up = Vector2.UP.rotated(f.angle + sway)
		pen.draw_arc(p, 9.0 * S, 0.0, TAU, 14, col, 1.6, true)
		var top = p + up * 70.0 * S
		pen.draw_line(p, p + up * 14.0 * S, col, 1.6, true)
		var side = up.orthogonal()
		var outline := PackedVector2Array()
		for k in 9:
			var t = k / 8.0
			outline.append(p + up * (14.0 + t * 56.0) * S + side * sin(t * PI) * 15.0 * S)
		for k in range(8, -1, -1):
			var t = k / 8.0
			outline.append(p + up * (14.0 + t * 56.0) * S - side * sin(t * PI) * 15.0 * S)
		pen.draw_polyline(outline, col, 1.6, true)
		for k in 7:
			var c = p + up * (20.0 + k * 7.5) * S
			var w = sin((k + 0.8) / 8.0 * PI) * 14.0 * S
			pen.draw_line(c, c + side * w + up * 4.0 * S, Color(col, col.a * 0.7), 1.0, true)
			pen.draw_line(c, c - side * w + up * 4.0 * S, Color(col, col.a * 0.7), 1.0, true)
		pen.draw_line(p + up * 14.0 * S, top, Color(col, col.a * 0.8), 1.2, true)
	else:
		# Fractofusus: a spindle lying flat on the sea floor, ribbed both ways
		var ax = Vector2.RIGHT.rotated(f.angle * 2.0)
		var nrm = ax.orthogonal()
		var outline := PackedVector2Array()
		for k in 11:
			var t = k / 10.0
			outline.append(p + ax * (t - 0.5) * 80.0 * S + nrm * sin(t * PI) * 14.0 * S)
		for k in range(10, -1, -1):
			var t = k / 10.0
			outline.append(p + ax * (t - 0.5) * 80.0 * S - nrm * sin(t * PI) * 14.0 * S)
		pen.draw_polyline(outline, col, 1.6, true)
		pen.draw_line(p - ax * 40.0 * S, p + ax * 40.0 * S, Color(col, col.a * 0.8), 1.1, true)
		for k in 8:
			var t = (k + 1) / 9.0
			var c = p + ax * (t - 0.5) * 80.0 * S
			var w = sin(t * PI) * 12.0 * S
			pen.draw_line(c, c + nrm * w - ax * 5.0 * S, Color(col, col.a * 0.6), 1.0, true)
			pen.draw_line(c, c - nrm * w - ax * 5.0 * S, Color(col, col.a * 0.6), 1.0, true)

func _draw():
	pen.begin(self)
	# Settled ash: a pale grey blanket, stippled
	for a in ash:
		var ring := PackedVector2Array()
		for k in 28:
			var ang = TAU * k / 28.0
			ring.append(a[0] + Vector2.from_angle(ang) * a[1] * (0.95 + 0.05 * sin(ang * 5.0 + a[0].x)))
		pen.draw_colored_polygon(ring, Color(0.6, 0.58, 0.55, 0.4))
		ring.append(ring[0])
		pen.draw_polyline(ring, Color(INK, 0.35), 1.2, true)
		for k in 44:
			var d = a[0] + Vector2.from_angle(k * 2.4 + a[0].y) * a[1] * fmod(k * 0.37, 0.92)
			pen.draw_circle(d, 1.4, Color(INK, 0.35))
	pen.flush()
	for f in fronds:
		if f.buried:
			# An imprint in the ash: the outline, dashed; studied ones fainter
			_frond(f, Color(INK, 0.3 if f.dug else 0.65), true)
		else:
			_frond(f, Color(INK, 0.9), false)
	pen.flush()
	# The next fall: a dashed ring and flecks of ash sinking into it
	if not falling.is_empty():
		var k = 1.0 - falling.t / TELL
		var c: Vector2 = falling.pos
		for i in 24:
			if i % 2 == 0:
				var a0 = TAU * i / 24.0 + time * 0.3
				pen.draw_arc(c, RADIUS, a0, a0 + TAU / 24.0, 3, Color(INK, 0.4 + 0.5 * k), 2.0, true)
		for fl in flecks:
			var r = RADIUS * fl[0]
			var drop = fmod(time * 60.0 * fl[2] + fl[1] * 30.0, 90.0)
			var at = c + Vector2.from_angle(fl[1]) * r + Vector2(0.0, -90.0 + drop)
			pen.draw_circle(at, 1.6, Color(INK, 0.25 + 0.5 * k))
	pen.flush()
