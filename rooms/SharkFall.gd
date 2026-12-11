# SharkFall.gd
# A dead giant on the sea floor (data/SpecialRooms.gd "fall", sea eras 6-7).
# When a big animal dies its body sinks and feeds a crowd for weeks: small
# fish and crustaceans first, then sharks drawn in by the smell. Hagfish
# were already at it in the Carboniferous (Myxinikela, Mazon Creek).
# Here an eugeneodont lies in the middle of the room: Edestus with its
# shear-like tooth rows in the Carboniferous, Helicoprion with its tooth
# whorl in the Permian. It is in the "carcasses" group, so the room's
# scavengers and hunters feed on it like any kill (Enemy.process_scavenge,
# process_carrion). Rest on it and you feed too, a scrap of P or Ca at a
# time; but every few scraps the scent carries, and a big shark comes in.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const LENGTH := 330.0
const BITES := 70.0 # seconds of nibbling it can feed
const PLAYER_BITE := 1.1
const NEAR := 46.0 # how close to the body counts as on it
const SCRAP_CAP := 8
const CALL_AT := [3, 6] # scraps taken when a shark follows the scent in
const FALL_FACT = "When a big animal dies, its body sinks and feeds a crowd for weeks: small fish and crustaceans first, then sharks drawn in by the smell, and in the end worms and bacteria on the bones. Hagfish were already at it in the Carboniferous: Myxinikela, from Mazon Creek in Illinois, is a hagfish 300 million years old. Hunters still come to carrion today, and some sharks follow its scent for kilometres."

var floor_num: int = 6
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var radius: float = 120.0 # for scavengers (Enemy.is_feeding_on_carcass)
var left: float = BITES
var bite_t: float = 0.0
var axis := Vector2.RIGHT
var whorl := false # Helicoprion (Permian) or Edestus
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	add_to_group("carcasses")
	player = get_tree().get_first_node_in_group("player")
	if not state.has("fall"):
		state["fall"] = {"pos": room.free_spot(Vector2(960, 560), 160.0), "angle": randf_range(-0.35, 0.35), "left": BITES, "scraps": 0, "called": 0}
	var s: Dictionary = state.fall
	position = s.pos
	axis = Vector2.RIGHT.rotated(s.angle)
	left = s.left
	whorl = preload("res://data/Worlds.gd").era(floor_num) == 7

func alive() -> bool:
	return left > 0.0

func nibble(delta: float) -> bool:
	if left <= 0.0:
		return false
	left -= delta
	state.fall.left = left
	return true

# Distance from a point (room coords) to the body's long axis
func body_gap(p: Vector2) -> float:
	var l = p - position
	var t = clamp(l.dot(axis), -LENGTH * 0.5, LENGTH * 0.5)
	return (l - axis * t).length()

func _physics_process(delta: float):
	time += delta
	state.fall.left = left # hunters tear at it too (Enemy.process_carrion)
	_player_feeds(delta)
	queue_redraw()

func _player_feeds(delta: float):
	var s: Dictionary = state.fall
	if player == null or not is_instance_valid(player) or player.health <= 0 or left <= 0.0:
		bite_t = 0.0
		return
	var carrion = preload("res://rooms/Carcass.gd").is_carrion_feeder(player)
	var cap = SCRAP_CAP + (3 if carrion else 0)
	if int(s.scraps) >= cap or player.velocity.length() > 90.0 \
			or body_gap(player.global_position - get_parent().global_position) > NEAR:
		bite_t = 0.0
		return
	var rate = 2.5 if carrion else 1.0
	bite_t += delta * rate
	if carrion:
		var m = get_tree().get_first_node_in_group("main")
		if m and m.has_method("note_behaviour"):
			m.note_behaviour("carrion_feeder", global_position)
	if bite_t < PLAYER_BITE:
		return
	bite_t = 0.0
	s.scraps = int(s.scraps) + 1
	left = max(0.0, left - 4.0)
	s.left = left
	var orb = load("res://BiomassOrb.gd").new()
	orb.value = 0.06
	orb.element = "P" if randf() < 0.65 else "Ca"
	orb.position = player.global_position - get_parent().global_position + Vector2.from_angle(randf() * TAU) * 30.0
	get_parent().add_child(orb)
	SoundManager.play_sfx("atk_bite", randf_range(0.9, 1.1), -8.0)
	if int(s.scraps) == 1:
		var main = get_tree().get_first_node_in_group("main")
		if main and main.get("hud") and main.hud.has_method("note_journal"):
			main.hud.note_journal("FALLEN GIANT", FALL_FACT, "res://assets/lineages/atlantic_hagfish_sheet.png")
	if int(s.called) < CALL_AT.size() and int(s.scraps) >= CALL_AT[int(s.called)]:
		s.called = int(s.called) + 1
		_call_shark()

# The scent carries: a big shark comes in from the side farthest from you
func _call_shark():
	var ppos = player.global_position - room.global_position
	var r = room.interior_rect(110.0)
	var spot = Vector2(r.end.x if ppos.x < r.get_center().x else r.position.x, clamp(ppos.y + randf_range(-200, 200), r.position.y, r.end.y))
	spot = room.free_spot(spot)
	room.room_data.waves_left = 0 # just the shark, no "more are coming"
	room.begin_fight()
	room.wave_pending = true # holds the doors shut until it's in
	player.popup_text(player.global_position + Vector2(0, -80), "SCENT!", Color(1.0, 0.6, 0.4))
	preload("res://HitFX.gd").pop(room, spot, Color(0.75, 0.62, 0.5), 34.0, 200.0, 0.45)
	await get_tree().create_timer(0.9, false).timeout
	room.wave_pending = false
	if not is_inside_tree() or player.health <= 0:
		return
	var who = "charger@Xenacanthus" if whorl else "charger@Orthacanthus"
	room.spawn_enemy(spot, who, floor_num)
	var e = room.active_enemies.back()
	e.become_hostile()
	SoundManager.play_sfx("enemy_lunge", 0.7, -4.0)

func _draw():
	pen.begin(self)
	var ate = clamp(left / BITES, 0.0, 1.0)
	var ink = Color(INK, 0.9)
	var half = LENGTH * 0.5
	var n = axis.orthogonal()
	# Flesh: a spindle, shrinking and thinning as it is eaten
	var body := PackedVector2Array()
	var w = 46.0 * (0.45 + 0.55 * ate)
	for k in 15:
		var t = k / 14.0
		body.append(axis * (t - 0.5) * LENGTH + n * w * sin(pow(t, 0.8) * PI))
	for k in range(14, -1, -1):
		var t = k / 14.0
		body.append(axis * (t - 0.5) * LENGTH - n * w * sin(pow(t, 0.8) * PI) * 0.85)
	pen.draw_colored_polygon(body, Color(0.5, 0.34, 0.24, 0.2 + 0.25 * ate))
	pen.draw_circle(Vector2.ZERO, half * 0.9, Color(0.45, 0.32, 0.2, 0.08))
	# Torn outline: drawn in broken runs, more broken the more is gone
	var runs = body.size() - 1
	for i in runs:
		if fmod(i * 0.618, 1.0) > 0.35 + 0.55 * ate:
			continue
		pen.draw_line(body[i], body[i + 1], Color(INK, 0.75), 1.8, true)
	pen.flush()
	# Backbone: a chain of cartilage blocks, showing more as the flesh goes
	var spine = Color(INK, 0.45 + 0.45 * (1.0 - ate))
	for k in 22:
		var t = (k + 0.5) / 22.0 - 0.5
		var c = axis * t * LENGTH * 0.92
		var bw = 5.0 * (1.0 - absf(t) * 1.2)
		pen.draw_line(c - n * bw, c + n * bw, spine, 2.0, true)
		if k % 2 == 0:
			pen.draw_circle(c, 1.6, spine)
	# Cartilage rods (radials) fanning into the fins
	var fin_root = axis * -half * 0.1
	for side in [1.0, -1.0]:
		var tip = fin_root + n * side * 70.0 - axis * 30.0
		pen.draw_line(fin_root + n * side * w * 0.8, tip, ink, 1.8, true)
		pen.draw_line(tip, fin_root + n * side * w * 0.8 - axis * 40.0, Color(INK, 0.6), 1.4, true)
		for j in 4:
			var a = fin_root + n * side * w * 0.8 - axis * (8.0 + j * 8.0)
			pen.draw_line(a, a.lerp(tip, 0.75), Color(INK, 0.4), 1.0, true)
	# Tail: the upper lobe longer, as in sharks
	var tail = axis * -half
	pen.draw_line(tail, tail - axis * 70.0 + n * 46.0, ink, 2.0, true)
	pen.draw_line(tail, tail - axis * 44.0 - n * 30.0, ink, 2.0, true)
	pen.draw_line(tail - axis * 70.0 + n * 46.0, tail - axis * 44.0 - n * 30.0, Color(INK, 0.4), 1.2, true)
	pen.flush()
	# Head and jaws
	var head = axis * half
	pen.draw_arc(head - axis * 22.0, 26.0, axis.angle() - 1.4, axis.angle() + 1.4, 10, ink, 2.2, true)
	pen.draw_circle(head - axis * 30.0 + n * 12.0, 4.0, Color(INK, 0.5))
	if whorl:
		# Helicoprion: a spiral of teeth in the lower jaw
		var c = head - axis * 16.0 - n * 30.0
		var spiral := PackedVector2Array()
		for k in 40:
			var a = k * 0.34
			spiral.append(c + Vector2.from_angle(a + axis.angle()) * (3.0 + k * 0.62))
		pen.draw_polyline(spiral, ink, 1.8, true)
		for k in range(8, 40, 3):
			var a = k * 0.34 + axis.angle()
			var p = c + Vector2.from_angle(a) * (3.0 + k * 0.62)
			pen.draw_line(p, p + Vector2.from_angle(a) * 6.0, ink, 1.6, true)
	else:
		# Edestus: a curved row of teeth jutting from each jaw, like shears
		for side in [1.0, -1.0]:
			var row := PackedVector2Array()
			for k in 9:
				var t = k / 8.0
				row.append(head - axis * 34.0 + axis * t * 52.0 + n * side * (10.0 + 10.0 * sin(t * PI * 0.6)))
			pen.draw_polyline(row, ink, 1.8, true)
			for k in range(1, 9, 2):
				var p = row[k]
				pen.draw_line(p, p - n * side * 7.0 + axis * 2.0, ink, 1.5, true)
	# Bite marks along the flanks: little crescents, more as it is eaten
	for k in int(4 + 10 * (1.0 - ate)):
		var t = fmod(k * 0.381 + 0.13, 0.86) - 0.43
		var side = 1.0 if k % 2 == 0 else -0.85
		var at = axis * t * LENGTH + n * side * w * sin((t + 0.5) * PI) * 0.92
		var a0 = (n * side).angle()
		pen.draw_arc(at, 7.0, a0 + 0.9, a0 + PI * 2.0 - 0.9 - PI, 6, Color(INK, 0.7), 1.4, true)
	# Scent rising off it while there is anything left
	if left > 0.0:
		for k in 4:
			var x0 = (k - 1.5) * 60.0
			var pts := PackedVector2Array()
			var t = fmod(time * 0.5 + k * 0.27, 1.0)
			for j in 8:
				var y = -40.0 - j * 10.0 - t * 22.0
				pts.append(Vector2(x0 + sin(time * 2.2 + j * 0.9 + k) * 6.0, y))
			pen.draw_polyline(pts, Color(INK, 0.32 * (1.0 - t * 0.6) * (0.4 + 0.6 * ate)), 1.6, true)
	pen.flush()
