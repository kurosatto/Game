# ConodontTeeth.gd
# Conodont teeth on the sea floor (data/SpecialRooms.gd "conodont",
# Ordovician). For 130 years conodonts were known only from their teeth:
# tiny combs, cones and blades of calcium phosphate, so common in marine
# rocks that geologists date them by which ones they hold. Nobody knew what
# animal had them until 1983, when whole ones turned up near Edinburgh: an
# eel-like swimmer with big eyes, an early vertebrate. Promissum, from the
# Ordovician Soom Shale of South Africa, was 40 cm long.
# Here the teeth glint on the floor: pick them up (phosphorus). Gather
# enough and the animal that grew them swims in, circles you and goes.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const TEETH := 9
const NEED := 6
const PICK_NEAR := 40.0
const SWIM_TIME := 9.0
const CONODONT_FACT = "For 130 years conodonts were known only from tiny teeth of calcium phosphate, so common in marine rocks that geologists still date rocks by them. Nobody knew what animal grew them until 1983, when whole ones were found near Edinburgh: an eel-like swimmer with big eyes and the teeth in its throat, one of the first vertebrates. Promissum, from the Ordovician of South Africa, was 40 cm long."

var floor_num: int = 3
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var swim: float = -1.0 # seconds the animal has been in view, -1 before
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	if not state.has("teeth"):
		var area = room.interior_rect(140.0)
		var list: Array = []
		for i in TEETH:
			list.append({"pos": room.free_spot(Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y)), 30.0),
				"angle": randf() * TAU, "shape": randi() % 3, "taken": false})
		state["teeth"] = list
		state["found"] = 0
		state["seen"] = false

func _physics_process(delta: float):
	time += delta
	if player and is_instance_valid(player) and player.health > 0:
		var lp = player.global_position - room.global_position
		for t in state.teeth:
			if not t.taken and t.pos.distance_to(lp) < PICK_NEAR:
				_pick(t)
	if swim >= 0.0:
		swim += delta
		if swim > SWIM_TIME:
			swim = -1.0
	queue_redraw()

func _pick(t: Dictionary):
	t.taken = true
	state.found = int(state.found) + 1
	var orb = load("res://BiomassOrb.gd").new()
	orb.value = 0.04
	orb.element = "P"
	orb.position = t.pos
	room.add_child(orb)
	SoundManager.play_sfx("hit_soft", 1.6, -8.0)
	player.popup_text(player.global_position + Vector2(0, -60), "%d/%d" % [min(int(state.found), NEED), NEED], Color(0.95, 0.85, 0.6))
	if int(state.found) >= NEED and not state.seen:
		state.seen = true
		swim = 0.0
		SoundManager.play_sfx("dash", 0.8, -6.0)
		var m = get_tree().get_first_node_in_group("main")
		if m and m.get("hud") and m.hud.has_method("note_journal"):
			m.hud.note_journal("THE ANIMAL BEHIND THE TEETH", CONODONT_FACT, "")

# One conodont element: a little comb, cone or blade, glinting
func _tooth(t: Dictionary):
	var ax = Vector2.from_angle(t.angle)
	var n = ax.orthogonal()
	var p: Vector2 = t.pos
	var ink = Color(INK, 0.95)
	var glint = 0.5 + 0.5 * sin(time * 3.0 + p.x * 0.05)
	pen.draw_circle(p, 20.0, Color(0.95, 0.85, 0.55, 0.12 + 0.12 * glint))
	match int(t.shape):
		0: # a comb: a bar with a row of denticles, one big cusp
			pen.draw_line(p - ax * 12.0, p + ax * 12.0, ink, 2.0, true)
			for k in 6:
				var b = p - ax * 10.0 + ax * k * 4.0
				var h = 9.0 if k == 2 else 5.0
				pen.draw_line(b, b - n * h + ax * 1.5, ink, 1.4, true)
		1: # a cone: a single curved fang
			var pts := PackedVector2Array()
			for k in 6:
				var tt = k / 5.0
				pts.append(p - n * 6.0 + ax * tt * 4.0 + n * tt * 14.0 + ax * tt * tt * 5.0)
			pen.draw_polyline(pts, ink, 2.0, true)
			pen.draw_line(p - n * 6.0 - ax * 4.0, p - n * 6.0 + ax * 4.0, ink, 1.6, true)
		_: # a blade: a platform with ridges
			var blade = PackedVector2Array([p - ax * 12.0, p - n * 5.0, p + ax * 12.0, p + n * 5.0])
			pen.draw_colored_polygon(blade, Color(0.9, 0.82, 0.62, 0.9))
			blade.append(blade[0])
			pen.draw_polyline(blade, ink, 1.6, true)
			for k in 4:
				var c = p - ax * 7.0 + ax * k * 4.5
				pen.draw_line(c - n * 3.5, c + n * 3.5, Color(INK, 0.6), 1.0, true)

# The animal: eel-like, chevron muscle blocks, big eyes, a ray-finned tail
func _animal():
	var lp = player.global_position - room.global_position if player and is_instance_valid(player) else Vector2(960, 540)
	var a = swim / SWIM_TIME
	# It swims in, circles you once and leaves the way it came
	var ang = -PI * 0.5 + a * TAU * 1.1
	var rad = lerp(700.0, 200.0, clamp(a * 4.0, 0.0, 1.0)) if a < 0.75 else lerp(200.0, 900.0, (a - 0.75) * 4.0)
	var at = lp + Vector2.from_angle(ang) * rad
	var dir = Vector2.from_angle(ang + PI * 0.5)
	var n = dir.orthogonal()
	var ink = Color(INK, 0.95)
	var spine: Array = []
	for k in 14:
		var t = k / 13.0
		spine.append(at - dir * t * 210.0 + n * sin(t * PI * 2.0 - time * 9.0) * 11.0 * t)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for k in 14:
		var t = k / 13.0
		var w = 13.0 * (1.0 - t * 0.7)
		left.append(spine[k] + n * w)
		right.append(spine[k] - n * w)
	var body := PackedVector2Array(left)
	for k in range(13, -1, -1):
		body.append(right[k])
	pen.draw_colored_polygon(body, Color(0.86, 0.76, 0.6, 0.92))
	pen.draw_polyline(left, ink, 1.8, true)
	pen.draw_polyline(right, ink, 1.8, true)
	# Chevron muscle blocks (myomeres), as in Amphioxus and fish
	for k in range(2, 12):
		var c: Vector2 = spine[k]
		var w = 12.0 * (1.0 - k / 13.0 * 0.7)
		pen.draw_line(c + n * w, c - dir * 4.0, Color(INK, 0.45), 1.0, true)
		pen.draw_line(c - n * w, c - dir * 4.0, Color(INK, 0.45), 1.0, true)
	# Tail fin with rays
	var tail: Vector2 = spine[13]
	for k in 5:
		var off = (k - 2) * 4.0
		pen.draw_line(spine[11] + n * off * 0.5, tail - dir * 10.0 + n * off * 2.0, Color(INK, 0.6), 1.0, true)
	# Big eyes on the head
	for side in [1.0, -1.0]:
		var e = at - dir * 8.0 + n * side * 9.0
		pen.draw_circle(e, 7.0, Color(0.15, 0.1, 0.06, 0.95))
		pen.draw_circle(e + dir * 1.5, 1.6, Color(0.95, 0.9, 0.78, 0.9))

func _draw():
	pen.begin(self)
	for t in state.teeth:
		if not t.taken:
			_tooth(t)
	pen.flush()
	if swim >= 0.0:
		_animal()
		pen.flush()
