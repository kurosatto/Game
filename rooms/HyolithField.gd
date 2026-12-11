# HyolithField.gd
# A muddy sea floor of hyoliths and priapulid worms (data/SpecialRooms.gd
# "hyoliths", Cambrian). Haplophrentis, a hyolith, was a little cone-shaped
# shell with a lid and two curved struts (helens) that propped it up on the
# mud. Ottoia, a priapulid worm, lived in a U-shaped burrow and shot out a
# spiny proboscis to seize prey: Burgess Shale Ottoia have hyoliths in
# their guts, swallowed whole, shell first, all pointing the same way.
# Here hyoliths lie about the mud: rest by one to eat it. The worms are
# after them too: a burrow mouth puffs silt, then the proboscis shoots out
# and drags the nearest hyolith in. Caught in its reach, it bites you.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const HYOLITHS := 12
const WORMS := 4
const REACH := 120.0
const TELL := 0.8
const STRIKE := 0.35
const HOLD := 0.5
const EAT_TIME := 0.5
const HS := 1.35 # hyolith drawing scale
const GUT_FACT = "Ottoia, a priapulid worm of the Burgess Shale, lived in a burrow and shot out a proboscis lined with hooks to seize prey. Its fossils have their last meals inside: Haplophrentis hyoliths, swallowed whole and shell first, sometimes six in one gut. Priapulid worms still hunt this way today."

var floor_num: int = 2
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var hyos: Array = []   # {pos, angle, gone}
var worms: Array = []  # {pos, angle, wait, phase, t, aim, prey}
var eat_t: float = 0.0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	if not state.has("hyos"):
		var area = room.interior_rect(150.0)
		var list: Array = []
		var holes: Array = []
		for i in WORMS:
			holes.append({"pos": room.free_spot(Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y)), 50.0), "angle": randf() * TAU})
		for i in HYOLITHS:
			# Most lie near a burrow: the worms sit where the food is
			var h = holes[i % WORMS]
			var at = h.pos + Vector2.from_angle(randf() * TAU) * randf_range(60.0, 220.0)
			at = Vector2(clamp(at.x, area.position.x, area.end.x), clamp(at.y, area.position.y, area.end.y))
			list.append({"pos": at, "angle": randf() * TAU, "gone": false})
		state["hyos"] = list
		state["holes"] = holes
		state["swallowed"] = 0
	hyos = state.hyos
	for h in state.holes:
		worms.append({"pos": h.pos, "angle": h.angle, "wait": randf_range(2.0, 5.0), "phase": "wait", "t": 0.0, "aim": Vector2.RIGHT, "prey": null, "hit": false, "caught": false})

func _physics_process(delta: float):
	time += delta
	for w in worms:
		_worm(w, delta)
	_eat(delta)
	queue_redraw()

func _nearest_hyolith(from: Vector2) -> Variant:
	var best = null
	var best_d := REACH + 20.0
	for h in hyos:
		if not h.gone and h.pos.distance_to(from) < best_d:
			best_d = h.pos.distance_to(from)
			best = h
	return best

func _worm(w: Dictionary, delta: float):
	match w.phase:
		"wait":
			w.wait -= delta
			if w.wait > 0.0:
				return
			# Something to strike at: a hyolith, or you, close by
			var lp = player.global_position - room.global_position if player and is_instance_valid(player) else Vector2.INF
			var prey = _nearest_hyolith(w.pos)
			if prey == null and lp.distance_to(w.pos) > REACH:
				w.wait = randf_range(1.0, 2.0)
				return
			w.phase = "tell"
			w.t = TELL
			# Whichever is nearer: a moving thing over the burrow draws the strike
			if prey != null and lp.distance_to(w.pos) < prey.pos.distance_to(w.pos):
				prey = null
			w.prey = prey
			w.aim = (prey.pos - w.pos).normalized() if prey else (lp - w.pos).normalized()
			preload("res://rooms/SiltPuffs.gd").puff(room.global_position + w.pos, 1.4, Vector2.UP)
		"tell":
			w.t -= delta
			if fmod(w.t, 0.25) < delta:
				preload("res://rooms/SiltPuffs.gd").puff(room.global_position + w.pos + Vector2.from_angle(randf() * TAU) * 14.0, 1.0, Vector2.UP)
			if w.t <= 0.0:
				w.phase = "strike"
				w.t = 0.0
				w.hit = false
				SoundManager.play_sfx("enemy_lunge", 1.5, -10.0)
		"strike":
			w.t += delta
			var k = clamp(w.t / STRIKE, 0.0, 1.0)
			_bite_player(w, k)
			if k >= 1.0:
				if w.prey != null and not w.prey.gone:
					w.prey.gone = true
					w.caught = true
					state.swallowed = int(state.swallowed) + 1
					if player and is_instance_valid(player) and player.global_position.distance_to(room.global_position + w.pos) < 700.0:
						_note()
				w.phase = "hold"
				w.t = HOLD
		"hold":
			w.t -= delta
			_bite_player(w, 1.0)
			if w.t <= 0.0:
				w.phase = "back"
				w.t = 0.0
		"back":
			w.t += delta
			if w.t >= 0.5:
				w.phase = "wait"
				w.wait = randf_range(3.0, 6.0)
				w.prey = null
				w.caught = false

# The proboscis reaches k of the way out: you in its path get bitten and held
func _bite_player(w: Dictionary, k: float):
	if w.hit or player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var lp = player.global_position - room.global_position
	var tip = w.pos + w.aim * REACH * k
	var seg = tip - w.pos
	var t = clamp((lp - w.pos).dot(seg) / max(1.0, seg.length_squared()), 0.0, 1.0)
	if (w.pos + seg * t).distance_to(lp) > 34.0:
		return
	w.hit = true
	player.popup_text(player.global_position + Vector2(0, -60), "SEIZED", Color(1.0, 0.6, 0.4))
	if player.has_method("apply_slow"):
		player.apply_slow(0.8, 0.3, "")
	player.take_damage(1, "Ottoia")

func _eat(delta: float):
	if player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var lp = player.global_position - room.global_position
	var near = null
	for h in hyos:
		if not h.gone and h.pos.distance_to(lp) < 44.0:
			near = h
			break
	if near == null or player.velocity.length() > 70.0:
		eat_t = 0.0
		return
	eat_t += delta
	if eat_t < EAT_TIME:
		return
	eat_t = 0.0
	near.gone = true
	var orb = load("res://BiomassOrb.gd").new()
	orb.value = 0.05
	orb.element = "Ca" if randf() < 0.6 else "P"
	orb.position = near.pos
	room.add_child(orb)
	SoundManager.play_sfx("atk_bite", 1.3, -10.0)

func _note():
	var m = get_tree().get_first_node_in_group("main")
	if m and m.get("hud") and m.hud.has_method("note_journal"):
		m.hud.note_journal("SWALLOWED WHOLE", GUT_FACT, "")

func _hyolith(h: Dictionary):
	var ax = Vector2.from_angle(h.angle)
	var n = ax.orthogonal()
	var p: Vector2 = h.pos
	var ink = Color(INK, 0.9)
	# A slender cone, its open end capped by the lid (operculum)
	var tip = p - ax * 20.0 * HS
	var mouth = p + ax * 14.0 * HS
	var cone = PackedVector2Array([tip, mouth + n * 7.0 * HS, mouth - n * 7.0 * HS])
	pen.draw_colored_polygon(cone, Color(0.88, 0.8, 0.62, 0.9))
	cone.append(cone[0])
	pen.draw_polyline(cone, ink, 1.6, true)
	for k in 3:
		var c = tip.lerp(mouth, 0.3 + k * 0.22)
		var w = 7.0 * HS * (0.3 + k * 0.22)
		pen.draw_line(c + n * w, c - n * w, Color(INK, 0.4), 1.0, true)
	pen.draw_arc(mouth, 7.0 * HS, ax.angle() - PI * 0.5, ax.angle() + PI * 0.5, 8, ink, 1.6, true)
	# The two helens: curved struts that propped it up
	for side in [1.0, -1.0]:
		var pts := PackedVector2Array()
		for k in 6:
			var t = k / 5.0
			pts.append(mouth + (n * side * (6.0 + t * 14.0) - ax * t * t * 22.0) * HS)
		pen.draw_polyline(pts, ink, 1.3, true)

func _draw():
	pen.begin(self)
	for h in hyos:
		if not h.gone:
			_hyolith(h)
	pen.flush()
	for w in worms:
		var p: Vector2 = w.pos
		# The burrow: a dark mouth ringed with scratches, a second opening nearby
		var back = p + Vector2.from_angle(w.angle) * 46.0
		pen.draw_circle(p, 11.0, Color(0.22, 0.15, 0.09, 0.55))
		pen.draw_arc(p, 13.0, 0.0, TAU, 14, Color(INK, 0.85), 1.8, true)
		pen.draw_arc(back, 8.0, 0.0, TAU, 10, Color(INK, 0.45), 1.2, true)
		for k in 8:
			var d = Vector2.from_angle(TAU * k / 8.0 + w.angle)
			pen.draw_line(p + d * 16.0, p + d * 22.0, Color(INK, 0.4), 1.0, true)
		match w.phase:
			"tell":
				# Silt stirring: a dashed ring shows its reach
				var a = 0.35 + 0.5 * (1.0 - w.t / TELL)
				for k in 20:
					if k % 2 == 0:
						var a0 = TAU * k / 20.0 + time * 0.6
						pen.draw_arc(p, REACH, a0, a0 + TAU / 20.0, 3, Color(INK, a), 2.0, true)
			"strike", "hold", "back":
				var k = clamp(w.t / STRIKE, 0.0, 1.0) if w.phase == "strike" else (1.0 if w.phase == "hold" else 1.0 - w.t / 0.5)
				_proboscis(p, w.aim, REACH * k, w)
	pen.flush()

# The everted proboscis: a thick, ringed, hooked tube with a bulb at the end
func _proboscis(from: Vector2, dir: Vector2, length: float, w: Dictionary):
	if length < 4.0:
		return
	var n = dir.orthogonal()
	var ink = Color(INK, 0.95)
	var pts_l := PackedVector2Array()
	var pts_r := PackedVector2Array()
	for k in 9:
		var t = k / 8.0
		var c = from + dir * length * t + n * sin(t * PI * 2.0 + time * 6.0) * 4.0
		var wd = 9.0 - t * 3.0
		pts_l.append(c + n * wd)
		pts_r.append(c - n * wd)
	var body := PackedVector2Array(pts_l)
	for k in range(8, -1, -1):
		body.append(pts_r[k])
	pen.draw_colored_polygon(body, Color(0.86, 0.72, 0.6, 0.95))
	pen.draw_polyline(pts_l, ink, 1.8, true)
	pen.draw_polyline(pts_r, ink, 1.8, true)
	for k in range(1, 9):
		var a: Vector2 = pts_l[k]
		var b: Vector2 = pts_r[k]
		pen.draw_line(a, b, Color(INK, 0.35), 1.0, true)
		pen.draw_line(a, a + n * 4.0 - dir * 4.0, ink, 1.2, true)
		pen.draw_line(b, b - n * 4.0 - dir * 4.0, ink, 1.2, true)
	var tip = from + dir * length
	pen.draw_circle(tip, 8.0, Color(0.86, 0.72, 0.6, 0.95))
	pen.draw_arc(tip, 8.0, 0.0, TAU, 12, ink, 1.8, true)
	# Dragging a hyolith in, once it has it
	if w.caught and w.prey != null:
		var save = w.prey.pos
		w.prey.pos = tip + dir * 6.0
		_hyolith(w.prey)
		w.prey.pos = save
