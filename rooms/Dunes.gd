# Dunes.gd
# A dune field (data/SpecialRooms.gd "dunes"): the Early Permian had sand
# seas as big as the Sahara, and their dunes are now the Coconino and
# Cornberg sandstones. Their cross-bedded slip faces are covered in
# trackways: Chelichnus, left by synapsids plodding up and down the dunes,
# and the tiny tracks of spiders and scorpions. Here the wind blows one way
# across the room and builds crescent ridges. Each lee slope is a slip face
# of loose sand that slides you (and the animals) downwind; every so often a
# gust of blowing sand sweeps through, and while it lasts animals lose sight
# of you as if you were hidden in growth.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const SLIDE := 120.0        # px/s down a slip face
const SLIP_WIDTH := 90.0    # how far downwind of a crest the slip face runs
const GUST_EVERY := 10.0
const GUST_TIME := 2.6
const GUST_PUSH := 55.0
const STREAKS := 40

var floor_num: int = 5
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var wind: float = 1.0       # +1 blows to the right, -1 to the left
var crests: Array = []      # each a PackedVector2Array, top to bottom (room space)
var gust: float = 0.0       # seconds left of the current gust
var next_gust: float = 5.0
var streaks: Array = []
var area: Rect2
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	# Over the room's ground wash, which is drawn at this depth too
	get_parent().move_child.call_deferred(self, -1)
	player = get_tree().get_first_node_in_group("player")
	area = room.interior_rect(30.0)
	wind = float(state.get("wind", 1.0 if randf() < 0.5 else -1.0))
	state["wind"] = wind
	var seed_val = int(state.get("seed", randi()))
	state["seed"] = seed_val
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	# Three crescent ridges, horns pointing downwind (barchans)
	for i in 3:
		var x = area.position.x + area.size.x * (0.24 + 0.27 * i) + rng.randf_range(-40.0, 40.0)
		var y0 = area.position.y + rng.randf_range(40.0, 160.0)
		var y1 = area.end.y - rng.randf_range(40.0, 160.0)
		var bow = rng.randf_range(70.0, 120.0)
		var pts := PackedVector2Array()
		for k in 15:
			var f = k / 14.0
			pts.append(Vector2(x - wind * sin(f * PI) * bow + rng.randf_range(-4.0, 4.0), lerp(y0, y1, f)))
		crests.append(pts)
	for i in STREAKS:
		streaks.append([_rand_point(), randf_range(30.0, 80.0), randf() * TAU])

func _rand_point() -> Vector2:
	return Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))

# How far downwind of a crest a point is, if it lies on that crest's slip face
func on_slip(p: Vector2) -> bool:
	for c in crests:
		if p.y < c[0].y or p.y > c[c.size() - 1].y:
			continue
		var f = (p.y - c[0].y) / (c[c.size() - 1].y - c[0].y)
		var cx = c[int(round(f * (c.size() - 1)))].x
		var d = (p.x - cx) * wind
		if d > 0.0 and d < SLIP_WIDTH:
			return true
	return false

func gusting() -> bool:
	return gust > 0.0

func _physics_process(delta: float):
	time += delta
	next_gust -= delta
	if next_gust <= 0.0:
		next_gust = GUST_EVERY + randf_range(-2.0, 2.0)
		gust = GUST_TIME
		SoundManager.play_sfx("dash", 0.5, -8.0)
		var main = get_tree().get_first_node_in_group("main")
		if main and main.has_method("note_behaviour"):
			main.note_behaviour("sandstorm")
	gust = max(0.0, gust - delta)
	var push = Vector2(wind, 0.0)
	if player and is_instance_valid(player) and player.health > 0 and player.get("is_dashing") != true:
		var lp = player.global_position - global_position
		var move = Vector2.ZERO
		if on_slip(lp):
			move += push * SLIDE
		if gusting():
			move += push * GUST_PUSH
			# Hidden in blowing sand, as in growth
			player.cover_time = 0.15
		if move != Vector2.ZERO:
			player.move_and_collide(move * delta)
	for e in room.active_enemies:
		if not is_instance_valid(e) or e.dead or not (e is CharacterBody2D) or (e.has_method("is_boss") and e.is_boss()):
			continue
		var move = Vector2.ZERO
		if on_slip(e.global_position - global_position):
			move += push * SLIDE * 0.9
		if gusting():
			move += push * GUST_PUSH
			if e.get("mood") == "hostile" and e.has_method("lose_track") and gust > GUST_TIME - delta * 1.5:
				e.lose_track()
		if move != Vector2.ZERO:
			e.move_and_collide(move * delta)
	var speed = 6.0 if gusting() else 1.6
	for s in streaks:
		s[0].x += wind * 60.0 * speed * delta
		if s[0].x > area.end.x:
			s[0].x = area.position.x
		elif s[0].x < area.position.x:
			s[0].x = area.end.x
		s[2] += delta * 2.0
	queue_redraw()

func _draw():
	var g = clamp(min(gust, GUST_TIME - gust) / 0.6, 0.0, 1.0) if gusting() else 0.0
	if gusting():
		# Blowing sand: a pale wash over the ground, under the dunes' ink
		draw_colored_polygon(PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]), Color(0.86, 0.76, 0.55, 0.12 * g))
	pen.begin(self)
	for c in crests:
		var n: int = c.size()
		# Stoss side: a gentle slope of wind ripples, upwind of the crest
		for k in range(1, n - 1):
			var p: Vector2 = c[k]
			for r in 4:
				var o = p - Vector2(wind * (24.0 + r * 26.0), 0.0)
				pen.draw_polyline(PackedVector2Array([o + Vector2(-wind * 3.0, -10.0), o, o + Vector2(-wind * 3.0, 10.0)]), Color(INK, 0.35), 1.3, true)
		# Slip face: steep loose sand, hatched downwind of the crest
		var lee: PackedVector2Array = PackedVector2Array(c)
		var foot := PackedVector2Array()
		for k in n:
			var f = sin(float(k) / (n - 1) * PI)
			foot.append(c[k] + Vector2(wind * SLIP_WIDTH * (0.4 + 0.6 * f), 0.0))
		var rev: PackedVector2Array = foot.duplicate()
		rev.reverse()
		lee.append_array(rev)
		pen.draw_colored_polygon(lee, Color(0.42, 0.3, 0.16, 0.24))
		for k in range(0, (n - 1) * 3):
			var j = k / 3
			var f = (k % 3) / 3.0
			var a: Vector2 = c[j].lerp(c[j + 1], f)
			var b: Vector2 = foot[j].lerp(foot[j + 1], f)
			pen.draw_line(a, a.lerp(b, 0.6 + 0.3 * sin(k * 1.7)), Color(INK, 0.5), 1.4, true)
		pen.draw_polyline(c, Color(INK, 0.9), 3.2, true)
		pen.draw_polyline(foot, Color(INK, 0.3), 1.2, true)
		# One draw call per ridge: very large batches can fail to show
		pen.flush()
	# Wind streaks, thick in a gust
	for s in streaks:
		var p: Vector2 = s[0] + Vector2(0.0, sin(s[2]) * 4.0)
		var len = s[1] * (1.6 if gusting() else 0.6)
		pen.draw_line(p, p - Vector2(wind * len, 0.0), Color(INK, 0.25 + 0.45 * g), 1.6 + 1.4 * g, true)
	pen.flush()

