# Upwelling.gd
# Upwelling (data/SpecialRooms.gd "upwelling", Permian sea): along the
# Phosphoria Sea of Idaho and Wyoming, cold deep water rich in phosphate rose
# to the surface, the plankton bloomed, and fish crowded in to feed. The
# phosphate settled out on the floor as the biggest phosphorite deposit in
# the United States, still mined for fertiliser.
# Here plumes of rising water drift slowly round the room, each ringed with
# plankton. Stand in one and it showers you with phosphorus. A shoal of
# Palaeoniscum follows the richest plume.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const PLUMES := 3
const RADIUS := 110.0
const DRIFT := 22.0      # px/s
const GIVE_EVERY := 1.6  # seconds standing in a plume per P orb
const GIVES := 5         # orbs per plume
const SHOAL := 10

var floor_num: int = 5
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var area: Rect2
var plumes: Array = []   # {pos, dir, left}
var shoal: Array = []
var give_t: float = 0.0
var specks: Array = []   # [plume index, angle, dist, speed]
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	area = room.interior_rect(170.0)
	if not state.has("plumes"):
		var ps: Array = []
		for i in PLUMES:
			ps.append({"pos": Vector2(lerp(area.position.x, area.end.x, (i + 0.5) / PLUMES), randf_range(area.position.y, area.end.y)), "dir": randf() * TAU, "left": GIVES})
		state["plumes"] = ps
	plumes = state.plumes
	for i in plumes.size():
		for k in 14:
			specks.append([i, randf() * TAU, randf_range(0.2, 1.0), randf_range(14.0, 30.0)])
	var n = int(state.get("fish", SHOAL))
	state["fish"] = n
	for i in n:
		var at = room.free_spot(plumes[0].pos + Vector2.from_angle(TAU * i / max(1, n)) * 120.0, 24.0)
		room.spawn_enemy(at, "skittish@Palaeoniscum", floor_num)
		var e = room.active_enemies.back()
		room.active_enemies.erase(e)
		e.damage = 0
		e.worth_override = 1.4
		e.enemy_died.connect(func(): state["fish"] = max(0, int(state.get("fish", 0)) - 1))
		shoal.append(e)

# The plume with the most left to give: the bloom the fish follow
func richest() -> int:
	var best = 0
	for i in plumes.size():
		if plumes[i].left > plumes[best].left:
			best = i
	return best

func _process(delta: float):
	time += delta
	for q in plumes:
		q.dir += sin(time * 0.4 + q.pos.y * 0.01) * 0.5 * delta
		var nxt = q.pos + Vector2.from_angle(q.dir) * DRIFT * delta
		if not area.has_point(nxt):
			q.dir += PI * 0.5
		else:
			q.pos = nxt
	var r = richest()
	for e in shoal:
		if is_instance_valid(e) and not e.dead and e.mood == "calm":
			e.mill_centre = room.global_position + plumes[r].pos
	_give(delta)
	for s in specks:
		s[1] += delta * s[3] / (RADIUS * s[2])
	queue_redraw()

func plume_at(p: Vector2) -> int:
	for i in plumes.size():
		if plumes[i].left > 0 and p.distance_to(plumes[i].pos) < RADIUS:
			return i
	return -1

func _give(delta: float):
	if player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var i = plume_at(player.global_position - room.global_position)
	if i < 0:
		give_t = 0.0
		return
	give_t += delta
	if give_t < GIVE_EVERY:
		return
	give_t = 0.0
	plumes[i].left -= 1
	state["plumes"] = plumes
	var orb = load("res://BiomassOrb.gd").new()
	orb.value = 0.035
	orb.element = "P"
	orb.position = player.global_position - room.global_position + Vector2.from_angle(randf() * TAU) * 24.0
	room.add_child(orb)
	SoundManager.play_sfx("hit_soft", 1.4, -8.0)

func _draw():
	pen.begin(self)
	for i in plumes.size():
		var q = plumes[i]
		var strength = float(q.left) / GIVES
		var c: Vector2 = q.pos
		# Rising water spreading out: rings that grow and fade
		for k in 3:
			var f = fmod(time * 0.35 + k / 3.0, 1.0)
			var rr = RADIUS * (0.25 + 0.8 * f)
			var a = (1.0 - f) * (0.45 + 0.5 * strength)
			var segs = 18
			for sgm in segs:
				if sgm % 2 == 0:
					var a0 = TAU * sgm / segs + time * 0.2
					pen.draw_arc(c, rr, a0, a0 + TAU / segs, 4, Color(INK, a), 2.6, true)
		pen.draw_circle(c, 6.0 + 4.0 * strength, Color(INK, 0.3 + 0.3 * strength), true, -1.0, true)
	# Plankton: specks swirling outward in each plume
	for s in specks:
		var q = plumes[s[0]]
		if q.left <= 0:
			continue
		var p = q.pos + Vector2.from_angle(s[1]) * RADIUS * s[2]
		pen.draw_circle(p, 2.4, Color(INK, 0.7), true, -1.0, true)
	pen.flush()
