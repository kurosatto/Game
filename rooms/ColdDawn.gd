# ColdDawn.gd
# A cold Permian dawn (data/SpecialRooms.gd "dawn"). Reptiles, amphibians
# and the early synapsids made little heat of their own: after a cold night
# they were slow until the sun warmed them, as lizards and crocodiles are
# today, so they basked in the first light. Here the room starts in shadow
# (hatched ground) and the sunlit patches spread as the sun climbs. Every
# animal starts sluggish and warms up, far faster in the sun; so do you,
# unless your line already makes its own heat (the synapsids, mammal kin).
# Cold animals left in peace creep into the sun to bask. Strike while they
# are cold.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const DAWN_TIME := 40.0     # until the whole room is in sun
const WARM_TIME := 45.0     # in shade, from cold to fully warm
const SUN_WARM := 4.0       # warming this many times faster in the sun
const COLD_PACE := 0.3      # a stone-cold animal moves at this pace
const PLAYER_COLD := 0.72   # and you at this
const PATCHES := 3
const R0 := 120.0
const R1 := 620.0
const HATCH := 44.0

var floor_num: int = 5
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var dawn: float = 0.0       # 0 first light .. 1 full sun
var warmth: Dictionary = {} # enemy instance id -> 0..1
var player_warm: float = 0.0
var warm_blooded: bool = false
var said_cold: bool = false
var said_warm: bool = false
var patches: Array = []     # room-space centres
var area: Rect2
var redraw_t: float = 0.0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	get_parent().move_child.call_deferred(self, -1)
	player = get_tree().get_first_node_in_group("player")
	area = room.interior_rect(20.0)
	if not state.has("patches"):
		var pts: Array = []
		for i in PATCHES:
			var x = area.position.x + area.size.x * (0.2 + 0.3 * i) + randf_range(-60.0, 60.0)
			var y = area.position.y + area.size.y * randf_range(0.25, 0.75)
			pts.append(Vector2(x, y))
		state["patches"] = pts
	patches = state.patches
	# A room already fought in stays in full sun
	if state.get("done", false):
		dawn = 1.0
		player_warm = 1.0
	if player and is_instance_valid(player) and player.get("current_character_id") != null:
		warm_blooded = preload("res://data/Reproduction.gd").ancestry(player.current_character_id).has("synapsid")
	if warm_blooded:
		player_warm = 1.0

func sun_radius() -> float:
	return lerp(R0, R1, smoothstep(0.0, 1.0, dawn))

func in_sun(p: Vector2) -> bool:
	if dawn >= 1.0:
		return true
	var r = sun_radius()
	for c in patches:
		if p.distance_to(c) < r:
			return true
	return false

func pace_for(w: float) -> float:
	return lerp(COLD_PACE, 1.0, w)

func _physics_process(delta: float):
	time += delta
	dawn = min(1.0, dawn + delta / DAWN_TIME)
	var main = get_tree().get_first_node_in_group("main")
	# The animals
	for e in room.active_enemies:
		if not is_instance_valid(e) or e.dead or not (e is CharacterBody2D) or (e.has_method("is_boss") and e.is_boss()):
			continue
		if e.get("chill") == null:
			continue
		var id = e.get_instance_id()
		var w: float = warmth.get(id, 0.0)
		var sunny = in_sun(e.global_position - global_position)
		w = min(1.0, w + delta / WARM_TIME * (SUN_WARM if sunny else 1.0))
		warmth[id] = w
		e.chill = pace_for(w)
		# A cold animal that isn't busy with you creeps off to bask
		if w < 0.8 and e.get("mood") == "calm" and e.get("home_pos") != null:
			var best: Vector2 = patches[0]
			for c in patches:
				if c.distance_to(e.global_position - global_position) < best.distance_to(e.global_position - global_position):
					best = c
			e.home_pos = global_position + best
		if sunny and w < 0.9 and main and main.has_method("note_behaviour"):
			main.note_behaviour("basking", e.global_position)
	# You
	if player and is_instance_valid(player) and player.health > 0:
		var sunny = in_sun(player.global_position - global_position)
		if not warm_blooded:
			player_warm = min(1.0, player_warm + delta / (WARM_TIME * 0.7) * (SUN_WARM if sunny else 1.0))
		if player_warm < 1.0:
			if not said_cold and player.has_method("popup_text"):
				said_cold = true
				player.popup_text(player.global_position, "COLD", Color(0.7, 0.85, 1.0))
			var m = lerp(PLAYER_COLD, 1.0, player_warm)
			if player.slow_timer <= 0.0 or player.slow_mult >= m:
				player.slow_mult = m
				player.slow_timer = 0.1
		elif not said_warm and said_cold and player.has_method("popup_text"):
			said_warm = true
			player.popup_text(player.global_position, "WARM", Color(1.0, 0.85, 0.5))
	if dawn >= 1.0:
		state["done"] = true
	redraw_t -= delta
	if redraw_t <= 0.0:
		redraw_t = 0.1
		queue_redraw()

func _exit_tree():
	for e in room.active_enemies if room else []:
		if is_instance_valid(e) and e.get("chill") != null:
			e.chill = 1.0

func _draw():
	var shade = 1.0 - smoothstep(0.55, 1.0, dawn)
	if shade <= 0.0:
		return
	var r = sun_radius()
	pen.begin(self)
	# Shadow: cold, dewy ground in close diagonal hatching
	var rows = int(area.size.y / HATCH) + 1
	var cols = int(area.size.x / HATCH) + 1
	for j in rows:
		for i in cols:
			var p = area.position + Vector2((i + 0.5 * (j % 2)) * HATCH, j * HATCH)
			if not area.has_point(p):
				continue
			var near := INF
			for c in patches:
				near = min(near, p.distance_to(c) - r)
			if near < 0.0:
				continue
			var a = 0.28 * shade * clamp(near / 18.0, 0.0, 1.0)
			pen.draw_line(p, p + Vector2(16.0, 12.0), Color(INK, a), 1.3, true)
		if j % 6 == 5:
			pen.flush()
	pen.flush()
	# The sunlit patches: a pale warm wash, a ragged edge and short rays
	for c in patches:
		var ring := PackedVector2Array()
		for k in 40:
			ring.append(c + Vector2.from_angle(TAU * k / 40.0) * r)
		pen.draw_colored_polygon(ring, Color(1.0, 0.94, 0.72, 0.22 * shade))
		var n := 36
		for k in n:
			if k % 2 == 1:
				continue
			var a0 = TAU * k / n + time * 0.05
			var a1 = TAU * (k + 1) / n + time * 0.05
			pen.draw_line(c + Vector2.from_angle(a0) * r, c + Vector2.from_angle(a1) * r, Color(INK, 0.6 * shade), 2.0, true)
		for k in 8:
			var a = TAU * k / 8.0 + 0.2
			var o = c + Vector2.from_angle(a) * (r * 0.18 + 6.0)
			pen.draw_line(o, o + Vector2.from_angle(a) * 14.0, Color(INK, 0.35 * shade), 1.5, true)
	pen.flush()
