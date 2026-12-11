# WormBurrows.gd
# Worms moving under the sea floor (Room.spawn_worm_burrows, Cambrian and
# Ordovician fight rooms): priapulid worms like Ottoia lived in burrows in
# the Burgess Shale mud. Each worm shows as a wavering line of disturbed mud
# with a moving head. Stand still on the head and you dig the worm out. The
# trilobites hunt them too: in Cambrian rocks in Sweden and elsewhere, the
# resting marks trilobites dug (Rusophycus) sit right on top of worm burrows,
# the oldest record of a hunter digging up its prey. A trilobite that finds a
# worm digs it out and leaves that two-lobed mark behind.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const WORMS := 3
const CRAWL := 14.0       # px/s the head moves underground
const LENGTH := 26        # points kept in each trail
const STEP := 9.0         # px between trail points
const DIG_R := 34.0
const DIG_TIME := 0.6
const HUNTERS = ["Olenoides", "Isotelus", "Phillipsia", "Ditomopyge"]
const TRILO_SEEK := 170.0
const TRILO_DIG := 2.0

var floor_num: int = 2
var room: Node2D = null
var state: Dictionary = {} # {"worms": [{trail, dir, alive}], "marks": [[pos, angle]]}
var player: Node2D = null
var time: float = 0.0
var area: Rect2
var dig_t: float = 0.0
var trilo_dig: Dictionary = {} # enemy instance id -> [worm index, seconds]
var scan: float = 0.0
var pen = preload("res://InkBatch.gd").new()

static func roll(rng: RandomNumberGenerator, area: Rect2) -> Dictionary:
	var worms: Array = []
	for i in WORMS:
		var head = Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		var dir = rng.randf() * TAU
		var trail: Array = []
		var p = head
		for k in LENGTH:
			trail.push_front(p)
			p -= Vector2.from_angle(dir + sin(k * 0.6) * 0.5) * STEP
		worms.append({"trail": trail, "dir": dir, "alive": true})
	return {"worms": worms, "marks": []}

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	area = room.interior_rect(120.0)

func _process(delta: float):
	time += delta
	var worms: Array = state.worms
	for w in worms:
		if w.alive:
			_crawl(w, delta)
	_player_dig(delta)
	_trilobites(delta)
	queue_redraw()

func head(w: Dictionary) -> Vector2:
	return w.trail[w.trail.size() - 1]

func _crawl(w: Dictionary, delta: float):
	var h = head(w)
	w.dir += sin(time * 0.7 + h.x * 0.01) * 0.9 * delta
	# Turn back from the room's edge
	if not area.has_point(h + Vector2.from_angle(w.dir) * 40.0):
		w.dir += 2.4 * delta
	var last: Vector2 = w.trail[w.trail.size() - 1]
	var nxt = last + Vector2.from_angle(w.dir) * CRAWL * delta
	if nxt.distance_to(w.trail[w.trail.size() - 2]) >= STEP:
		w.trail.append(nxt)
		if w.trail.size() > LENGTH:
			w.trail.pop_front()
	else:
		w.trail[w.trail.size() - 1] = nxt

func _player_dig(delta: float):
	if player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var pp = player.global_position - room.global_position
	var worms: Array = state.worms
	var hit = -1
	for i in worms.size():
		if worms[i].alive and pp.distance_to(head(worms[i])) < DIG_R:
			hit = i
			break
	if hit < 0 or player.velocity.length() > 40.0:
		dig_t = 0.0
		return
	dig_t += delta
	if dig_t < DIG_TIME:
		return
	dig_t = 0.0
	worms[hit].alive = false
	var at = head(worms[hit])
	var orb_script = load("res://BiomassOrb.gd")
	for el in ["P", "S"]:
		var orb = orb_script.new()
		orb.value = 0.04
		orb.element = el
		orb.position = at + Vector2.from_angle(randf() * TAU) * 12.0
		room.add_child(orb)
	SoundManager.play_sfx("hit_soft", 1.1, -4.0)
	player.popup_text(player.global_position + Vector2(0, -50), "OTTOIA" if floor_num <= 2 else "WORM", Color(0.98, 0.82, 0.5))
	var main = get_tree().get_first_node_in_group("main")
	if main and main.has_method("note_behaviour"):
		main.note_behaviour("worm_hunt")

# Calm trilobites nearby walk to a worm's head, dig, and eat it
func _trilobites(delta: float):
	var worms: Array = state.worms
	scan -= delta
	var foes: Array = room.active_enemies
	for e in foes:
		if not is_instance_valid(e) or e.dead or e.get("fauna_name") not in HUNTERS or e.mood != "calm":
			continue
		var key = e.get_instance_id()
		if trilo_dig.has(key):
			var job = trilo_dig[key]
			var w = worms[job[0]]
			if not w.alive:
				trilo_dig.erase(key)
				continue
			var to = head(w) + room.global_position - e.global_position
			if to.length() > 16.0:
				e.home_pos = head(w) + room.global_position
				e.global_position += to.normalized() * min(to.length(), 45.0 * delta)
				continue
			job[1] += delta
			e.velocity = Vector2.ZERO
			e.get_node("Sprite2D").rotation += sin(time * 14.0) * 0.6 * delta
			if job[1] >= TRILO_DIG:
				w.alive = false
				state.marks.append([head(w), e.get_node("Sprite2D").rotation])
				trilo_dig.erase(key)
				if e.has_method("note_behaviour"):
					e.note_behaviour("worm_hunt")
			continue
		if scan > 0.0:
			continue
		var taken: Array = []
		for j in trilo_dig.values():
			taken.append(j[0])
		for i in worms.size():
			if worms[i].alive and not taken.has(i) and (head(worms[i]) + room.global_position).distance_to(e.global_position) < TRILO_SEEK:
				trilo_dig[key] = [i, 0.0]
				e.home_pos = head(worms[i]) + room.global_position
				break
	if scan <= 0.0:
		scan = 0.5

func _draw():
	pen.begin(self)
	for w in state.worms:
		var t: Array = w.trail
		if not w.alive:
			# An empty burrow: a faint line
			pen.draw_polyline(PackedVector2Array(t), Color(INK, 0.18), 2.0, true)
			continue
		# Disturbed mud along the burrow: a doubled wavering line, darker
		# towards the head, with the head a little mound that heaves
		var pts := PackedVector2Array(t)
		pen.draw_polyline(pts, Color(INK, 0.32), 5.0, true)
		for k in range(1, t.size()):
			var a = float(k) / t.size()
			pen.draw_line(t[k - 1], t[k], Color(INK, 0.25 + 0.5 * a), 1.6, true)
		var h: Vector2 = t[t.size() - 1]
		var heave = 1.0 + 0.25 * sin(time * 5.0 + h.x)
		pen.draw_circle(h, 7.0 * heave, Color(INK, 0.35), true, -1.0, true)
		pen.draw_arc(h, 9.0 * heave, 0.0, TAU, 12, Color(INK, 0.7), 1.4, true)
		if dig_t > 0.0:
			pen.draw_arc(h, 16.0, -PI / 2, -PI / 2 + TAU * clamp(dig_t / DIG_TIME, 0.0, 1.0), 16, Color(0.98, 0.82, 0.5, 0.9), 2.5, true)
	# Rusophycus: two side-by-side lobes scored with leg scratches
	for m in state.marks:
		var p: Vector2 = m[0]
		var ax = Vector2.from_angle(float(m[1]) - PI / 2)
		var nx = ax.orthogonal()
		for s in [-1.0, 1.0]:
			var c = p + nx * 8.0 * s
			var lobe := PackedVector2Array()
			for k in 13:
				var a = TAU * k / 12.0
				lobe.append(c + ax * cos(a) * 16.0 + nx * sin(a) * 7.0)
			pen.draw_polyline(lobe, Color(INK, 0.6), 1.4, true)
			for k in 5:
				var u = lerp(-0.7, 0.7, k / 4.0)
				pen.draw_line(c + ax * 16.0 * u, c + ax * 16.0 * u + nx * 6.0 * s + ax * 3.0, Color(INK, 0.45), 1.0, true)
	pen.flush()
