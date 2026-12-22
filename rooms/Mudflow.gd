# Mudflow.gd
# A mudflow off the reef wall (data/SpecialRooms.gd "mudflow", Cambrian):
# the Burgess Shale animals lived at the foot of the Cathedral Escarpment, a
# reef cliff hundreds of metres high. Every so often its muddy slope gave
# way and a cloud of mud slid down over the sea floor, burying everything
# alive. Sealed away from scavengers and oxygen, their soft bodies were
# kept as the finest fossils of the Cambrian.
# A few seconds into the fight the ground rumbles and a dashed line shows how
# far the flow will reach: get beyond it, and leave the animals behind it.
# Whatever the mud overtakes is buried, and lies there as a flattened fossil
# in the settled mud. Stand still on one to dig it out for a little Ca and P.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const MUD = Color(0.36, 0.28, 0.2)
const WAIT := 7.0      # seconds into the fight before it rumbles
const TELL := 3.0      # rumbling, the reach line showing
const SPEED := 300.0   # px/s the front slides
const FRONT := 90.0    # how deep the billowing front is
const BURIAL_FACT = "Most animals rot or are eaten when they die. The Burgess Shale animals were buried alive by mudflows sliding off a reef cliff, sealed away from scavengers and oxygen, so even their guts, gills and legs were kept as dark films on the rock. Geologists call sudden burial like this obrution."

var floor_num: int = 2
var room: Node2D = null
var state: Dictionary = {}
var first: bool = true
var player: Node2D = null
var time: float = 0.0
var t: float = 0.0
var phase: String = "wait" # wait, tell, flow, settled
var side: float = 1.0      # +1 slides in from the left, -1 from the right
var reach: float = 0.0     # x where it stops (room space)
var front: float = 0.0     # x of the front now
var area: Rect2
var buried: Array = []     # [pos, radius, angle, seed] of each fossil
var hurt_player: bool = false
var dig_t: float = 0.0
const DIG_TIME := 1.0   # seconds standing still on a fossil to dig it out
const DIG_R := 40.0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = 1 # over the floor, under the animals still swimming above it
	player = get_tree().get_first_node_in_group("player")
	area = room.interior_rect(30.0)
	side = float(state.get("side", 1.0 if randf() < 0.5 else -1.0))
	state["side"] = side
	var frac = float(state.get("frac", randf_range(0.45, 0.6)))
	state["frac"] = frac
	reach = area.position.x + area.size.x * frac if side > 0.0 else area.end.x - area.size.x * frac
	front = edge()
	if state.get("settled", false):
		phase = "settled"
		front = reach
		buried = state.get("buried", [])

func edge() -> float:
	return area.position.x if side > 0.0 else area.end.x

# Is a room-space point under the mud (behind the front)?
func behind(p: Vector2, margin: float = 0.0) -> bool:
	return (front - p.x) * side > -margin

func _process(delta: float):
	time += delta
	t += delta
	match phase:
		"wait":
			if t >= WAIT and (room.get("room_data") == null or not room.room_data.cleared):
				phase = "tell"
				t = 0.0
				if player and is_instance_valid(player):
					player.popup_text(Vector2(lerp(edge(), reach, 0.5), area.position.y + 120.0) + room.global_position, "RUMBLE...", Color(0.98, 0.82, 0.5))
				_shake(5.0)
				SoundManager.play_sfx("hit_glance", 0.45)
		"tell":
			if fmod(t, 0.8) < delta:
				_shake(3.0)
			if t >= TELL:
				phase = "flow"
				t = 0.0
				_shake(10.0)
				SoundManager.play_sfx("dash", 0.4, -4.0)
		"flow":
			front += side * SPEED * delta
			if (front - reach) * side >= 0.0:
				front = reach
			_bury()
			if front == reach:
				phase = "settled"
				state["settled"] = true
				state["buried"] = buried
		"settled":
			_dig(delta)
	queue_redraw()

# Stand still on a fossil in the settled mud and you dig it out: the shell
# and the phosphate of its body, a little Ca and P
func _dig(delta: float):
	if player == null or not is_instance_valid(player):
		return
	var pp = player.global_position - room.global_position
	var near = -1
	for i in buried.size():
		if buried[i].size() < 5 and pp.distance_to(buried[i][0]) < DIG_R:
			near = i
			break
	if near < 0 or player.velocity.length() > 30.0:
		dig_t = 0.0
		return
	dig_t += delta
	if dig_t < DIG_TIME:
		return
	dig_t = 0.0
	buried[near].append(true) # dug
	state["buried"] = buried
	var orb_script = load("res://BiomassOrb.gd")
	for el in ["Ca", "P"]:
		var orb = orb_script.new()
		orb.value = 0.05
		orb.element = el
		orb.position = buried[near][0] + Vector2.from_angle(randf() * TAU) * 12.0
		room.add_child(orb)
	SoundManager.play_sfx("hit_soft", 0.9, -4.0)
	player.popup_text(player.global_position + Vector2(0, -50), "DUG UP", Color(0.98, 0.82, 0.5))

func _shake(a: float):
	var main = get_tree().get_first_node_in_group("main")
	if main and main.has_method("shake_camera"):
		main.shake_camera(a)

func _bury():
	var gp = room.global_position
	var n := 0
	for e in room.active_enemies.duplicate():
		if not is_instance_valid(e) or e.dead or (e.has_method("is_boss") and e.is_boss()):
			continue
		var lp = e.global_position - gp
		if not behind(lp):
			continue
		var r = 22.0
		var cs = e.get_node_or_null("CollisionShape2D")
		if cs and cs.shape is CircleShape2D:
			r = cs.shape.radius * absf(e.scale.x)
		buried.append([lp, r, randf() * TAU, randi() % 1000])
		if e.get("enroll_time") != null:
			e.enroll_time = 0.0
		e.take_damage(9999.0)
		n += 1
	if n > 0:
		if player and is_instance_valid(player):
			player.popup_text(Vector2(front, area.position.y + 160.0) + gp, "BURIED!", Color(0.98, 0.76, 0.38))
		var main = get_tree().get_first_node_in_group("main")
		if main and main.get("hud") and main.hud.has_method("note_journal"):
			main.hud.note_journal("BURIED ALIVE", BURIAL_FACT, "res://assets/fauna/marrella_sheet.png")
	if player and is_instance_valid(player) and player.health > 0:
		var pp = player.global_position - gp
		if behind(pp, 10.0):
			if not hurt_player:
				hurt_player = true
				player.take_damage(1, "a mudflow")
			# Swept along at the front of the flow
			player.global_position.x = gp.x + front + side * 40.0

func _draw():
	match phase:
		"wait":
			return
		"tell":
			_reach_line(Color(INK, 0.6 + 0.35 * sin(time * 12.0)))
			# Silt already trickling in at the foot of the slope
			var k = t / TELL
			_mud_body(edge() + side * 60.0 * k, 0.25 * k)
		"flow":
			_reach_line(Color(INK, 0.35))
			_mud_body(front, 0.55)
			_billows()
		"settled":
			_mud_body(reach, 0.35)
			_fossils()

func _reach_line(col: Color):
	var y = area.position.y
	while y < area.end.y:
		draw_line(Vector2(reach, y), Vector2(reach, min(y + 24.0, area.end.y)), col, 4.0, true)
		y += 44.0
	# Small arrows pointing the way out
	for k in 3:
		var c = Vector2(reach + side * 34.0, area.position.y + area.size.y * (0.25 + 0.25 * k))
		draw_polyline(PackedVector2Array([c + Vector2(-side * 10.0, -10.0), c, c + Vector2(-side * 10.0, 10.0)]), col, 3.0, true)

# The mud: a wash from the slope's foot to x, with a ragged front edge and
# fine lamination lines, drawn in ink like a section through the bed
func _mud_body(x: float, a: float):
	if absf(x - edge()) < 1.0:
		return
	var pts := PackedVector2Array()
	pts.append(Vector2(edge(), area.position.y))
	var steps = 18
	for i in steps + 1:
		var y = lerp(area.position.y, area.end.y, float(i) / steps)
		var fx = x + side * (sin(y * 0.021 + time * 1.3) * 14.0 + sin(y * 0.05) * 6.0)
		# a thin early trickle must not wave back past the slope's foot, or
		# the outline crosses itself and the mud can't be drawn at all
		if side * (fx - edge()) < 2.0:
			fx = edge() + side * 2.0
		pts.append(Vector2(fx, y))
	pts.append(Vector2(edge(), area.end.y))
	pen.begin(self)
	pen.draw_colored_polygon(pts, Color(MUD, a))
	var front_line := PackedVector2Array()
	for i in range(1, pts.size() - 1):
		front_line.append(pts[i])
	pen.draw_polyline(front_line, Color(INK, 0.85 * min(1.0, a * 2.0)), 3.0, true)
	pen.flush()
	# Laminae: thin wavering lines parallel to the front
	pen.begin(self)
	var gap = 46.0
	var d = gap
	while d < absf(x - edge()) - 10.0:
		var line := PackedVector2Array()
		for i in 10:
			var y = lerp(area.position.y + 20.0, area.end.y - 20.0, i / 9.0)
			line.append(Vector2(x - side * d + sin(y * 0.03 + d) * 5.0, y))
		pen.draw_polyline(line, Color(INK, 0.22 * min(1.0, a * 2.0)), 1.3, true)
		d += gap
	pen.flush()

# Curling clouds of mud rolling along the front
func _billows():
	pen.begin(self)
	for i in 9:
		var y = lerp(area.position.y + 40.0, area.end.y - 40.0, i / 8.0)
		var c = Vector2(front - side * (FRONT * 0.35) + sin(time * 3.0 + i) * 8.0, y + cos(time * 2.0 + i * 1.7) * 10.0)
		var r = 26.0 + 8.0 * sin(i * 2.3 + time)
		pen.draw_arc(c, r, time * 2.0 * side + i, time * 2.0 * side + i + PI * 1.4, 14, Color(INK, 0.55), 2.2, true)
		pen.draw_arc(c + Vector2(side * 8.0, -4.0), r * 0.5, -time * 3.0 + i, -time * 3.0 + i + PI, 10, Color(INK, 0.4), 1.6, true)
	pen.flush()

# Flattened outlines in the settled mud, like Burgess Shale fossils: a body
# outline, a gut line, legs as short ticks
func _fossils():
	pen.begin(self)
	for b in buried:
		if b.size() >= 5:
			continue # dug out: just a scrape left
		var p: Vector2 = b[0]
		var r: float = max(10.0, b[1])
		var ang: float = b[2]
		var s: int = int(b[3])
		var ax = Vector2.from_angle(ang)
		var nx = ax.orthogonal()
		pen.draw_ellipse(p, r * 1.15, r * 0.6, Color(0.3, 0.24, 0.18, 0.3), true)
		var outline := PackedVector2Array()
		for k in 17:
			var a = TAU * k / 16.0
			outline.append(p + ax * cos(a) * r * 1.15 + nx * sin(a) * r * 0.6)
		pen.draw_polyline(outline, Color(INK, 0.7), 1.8, true)
		pen.draw_line(p - ax * r * 0.9, p + ax * r * 0.9, Color(INK, 0.55), 1.4, true)
		var legs = 4 + s % 4
		for k in legs:
			var u = lerp(-0.7, 0.7, float(k) / max(1, legs - 1))
			for sgn in [-1.0, 1.0]:
				var root = p + ax * r * u + nx * r * 0.55 * sgn
				pen.draw_line(root, root + nx * sgn * r * 0.35 + ax * r * 0.1, Color(INK, 0.5), 1.2, true)
	pen.flush()
