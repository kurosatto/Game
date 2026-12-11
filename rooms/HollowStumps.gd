# HollowStumps.gd
# Hollow tree stumps (data/SpecialRooms.gd "stumps", land era 4): at Joggins
# in Nova Scotia, scale-tree stumps were buried upright by floods, rotted
# hollow and filled with mud. Inside them are the bones of Hylonomus, the
# oldest known reptile, and of the amphibian Dendrerpeton, the shells of
# Dendropupa, one of the first land snails, and millipedes. Small animals
# sheltered or were trapped in them.
# Here the stumps stand about the room. Stand by one for a moment to look in:
# a Hylonomus may bolt out (catch it), or you find snail shells or old bones
# to dig out for elements, or a millipede curled up inside.
extends Node2D

const INK = Color(0.07, 0.045, 0.02) # darker than most: the coal swamp floor is dark, and the ink pass keys off it
const STUMPS := 6
const STUMP_R := 42.0
const PEEK_R := 92.0     # how close to stand
const PEEK_TIME := 0.8   # seconds standing there
const CONTENTS = ["hylonomus", "hylonomus", "snails", "bones", "millipede", "snails"]

var floor_num: int = 4
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var stumps: Array = []   # {pos, seed, holds, open}
var peek: Array = []     # seconds stood by each
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = 1
	player = get_tree().get_first_node_in_group("player")
	if not state.has("stumps"):
		state["stumps"] = _lay()
	stumps = state.stumps
	for c in room.get_children():
		if c.is_in_group("obstacles") and c is Node2D and stumps.any(func(q): return q.pos.distance_to(c.position) < 120.0):
			c.queue_free()
	for q in stumps:
		var body = StaticBody2D.new()
		body.collision_layer = 4 # with obstacles
		body.collision_mask = 0
		var col = CollisionShape2D.new()
		var shape = CircleShape2D.new()
		shape.radius = STUMP_R * 0.9
		col.shape = shape
		body.add_child(col)
		body.position = q.pos
		add_child(body)
		peek.append(0.0)

func _lay() -> Array:
	var out: Array = []
	var holds = CONTENTS.duplicate()
	holds.shuffle()
	var area = room.interior_rect(170.0)
	for attempt in 120:
		if out.size() >= STUMPS:
			break
		var p = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
		if out.any(func(q): return q.pos.distance_to(p) < 260.0):
			continue
		out.append({"pos": p, "seed": randi() % 10000, "holds": holds[out.size() % holds.size()], "open": false})
	return out

func _process(delta: float):
	time += delta
	if player and is_instance_valid(player) and player.health > 0:
		var pp = player.global_position - room.global_position
		for i in stumps.size():
			var q = stumps[i]
			if q.open:
				continue
			if pp.distance_to(q.pos) < PEEK_R:
				peek[i] += delta
				if peek[i] >= PEEK_TIME:
					_open(i)
			else:
				peek[i] = max(0.0, peek[i] - delta)
	queue_redraw()

func _open(i: int):
	var q = stumps[i]
	q.open = true
	state["stumps"] = stumps
	var out_dir = (q.pos - (player.global_position - room.global_position)).normalized()
	if out_dir == Vector2.ZERO:
		out_dir = Vector2.RIGHT
	var at = q.pos + out_dir * (STUMP_R + 30.0)
	var gp = room.global_position
	var main = get_tree().get_first_node_in_group("main")
	match q.holds:
		"hylonomus":
			room.spawn_enemy(room.free_spot(at, 24.0), "skittish@Hylonomus", floor_num)
			var e = room.active_enemies.back()
			room.active_enemies.erase(e) # prey, not a fight
			e.flee_timer = 1.0
			e.startled = 1.2
			player.popup_text(gp + q.pos + Vector2(0, -60), "HYLONOMUS!", Color(0.98, 0.82, 0.5))
		"snails":
			_orbs(q.pos + out_dir * 20.0, ["Ca", "Ca"])
			player.popup_text(gp + q.pos + Vector2(0, -60), "LAND SNAIL SHELLS", Color(0.98, 0.82, 0.5))
			if main and main.get("hud"):
				main.hud.note_journal("DENDROPUPA", "Tiny snail shells inside a hollow stump: Dendropupa, one of the first snails to live on land, found in the Joggins stumps.")
		"bones":
			_orbs(q.pos + out_dir * 20.0, ["P", "Ca", "P"])
			player.popup_text(gp + q.pos + Vector2(0, -60), "OLD BONES", Color(0.98, 0.82, 0.5))
			if main and main.get("hud"):
				main.hud.note_journal("DENDRERPETON", "Bones in the mud inside a hollow stump: Dendrerpeton, an amphibian of the coal forests, found in the same Joggins stumps as Hylonomus.")
		"millipede":
			room.spawn_enemy(room.free_spot(at, 24.0), "enroll@Euphoberia", floor_num)
			var m = room.active_enemies.back()
			room.active_enemies.erase(m)
			m.enroll_time = 1.5
			player.popup_text(gp + q.pos + Vector2(0, -60), "MILLIPEDE", Color(0.98, 0.82, 0.5))
	SoundManager.play_sfx("hit_soft", 0.9, -4.0)
	if main and main.has_method("note_behaviour"):
		main.note_behaviour("stumps")

func _orbs(at: Vector2, els: Array):
	var orb_script = load("res://BiomassOrb.gd")
	for el in els:
		var orb = orb_script.new()
		orb.value = 0.05
		orb.element = el
		orb.position = at + Vector2.from_angle(randf() * TAU) * 14.0
		room.add_child(orb)

func _draw():
	for i in stumps.size():
		_draw_stump(stumps[i], peek[i] if i < peek.size() else 0.0)

# A scale-tree stump from above: bark patterned with diamond leaf scars,
# Stigmaria roots spreading out, and a dark hollow in the middle
func _draw_stump(q: Dictionary, pk: float):
	var p: Vector2 = q.pos
	var rng = RandomNumberGenerator.new()
	rng.seed = int(q.seed)
	var bark = Color(0.2, 0.14, 0.09)
	for r in 7:
		var a = TAU * r / 7.0 + rng.randf_range(-0.2, 0.2)
		var p1 = p + Vector2.from_angle(a) * (STUMP_R + 26.0) + Vector2.from_angle(a + 1.2) * 8.0
		var p2 = p + Vector2.from_angle(a + 0.1) * (STUMP_R + 52.0)
		draw_polyline(PackedVector2Array([p + Vector2.from_angle(a) * STUMP_R * 0.9, p1, p2]), Color(INK, 0.75), 3.5 - (r % 2), true)
	draw_circle(p, STUMP_R, bark, true, -1.0, true)
	draw_arc(p, STUMP_R, 0.0, TAU, 28, INK, 2.6, true)
	for k in 14:
		var a = TAU * k / 14.0
		var c = p + Vector2.from_angle(a) * STUMP_R * 0.8
		var ax = Vector2.from_angle(a + PI / 2) * 5.0
		var nx = Vector2.from_angle(a) * 3.0
		draw_polyline(PackedVector2Array([c - ax, c + nx, c + ax, c - nx, c - ax]), Color(INK, 0.6), 1.2, true)
	var hollow = STUMP_R * 0.55
	draw_circle(p, hollow, Color(0.12, 0.08, 0.05) if not q.open else Color(0.5, 0.4, 0.28), true, -1.0, true)
	draw_arc(p, hollow, 0.0, TAU, 20, INK, 1.8, true)
	# Looking in: a ring fills as you stand there
	if not q.open and pk > 0.0:
		draw_arc(p, STUMP_R + 10.0, -PI / 2, -PI / 2 + TAU * clamp(pk / PEEK_TIME, 0.0, 1.0), 24, Color(0.98, 0.82, 0.5, 0.9), 3.0, true)
	elif not q.open:
		# Something might be in there: two glints in the dark
		if fmod(time + float(q.seed % 7), 3.0) < 0.25:
			draw_circle(p + Vector2(-5, -2), 2.0, Color(0.95, 0.88, 0.6), true, -1.0, true)
			draw_circle(p + Vector2(5, -2), 2.0, Color(0.95, 0.88, 0.6), true, -1.0, true)
