# Spawning.gd
# A mass spawning of Funisia (data/SpecialRooms.gd "spawning", Ediacaran).
# Funisia dorothea, from Ediacara in South Australia, grew as clumps of
# soft tubes, and every tube in a clump is the same size: they all settled
# at once from one spawning, like coral larvae on a reef today. It is one of
# the oldest signs of animals reproducing sexually.
# Here the clumps swell, then release clouds of spawn all together. Swim
# through the drifting cloud to eat it (P). What you leave settles as a new
# clump of tiny tubes, all one size.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const CLUMPS := 6
const SPAWN_AT := 3.5    # seconds after you arrive
const SWELL := 1.6       # the clumps swell before they let go
const PER_TUBE := 3
const DRIFT_LIFE := 13.0
const EAT_NEAR := 30.0
const PER_ORB := 6       # spawn eaten per P orb
const NOTE_AT := 12
const MAX_SETTLED := 36
const SPAWN_FACT = "Funisia, from Ediacara in South Australia, grew as clumps of soft tubes, and every tube in a clump is the same size: they all settled together, from one spawning, the way coral larvae settle on a reef after a mass spawning. It is one of the oldest signs of animals reproducing sexually, 550 million years ago. Spawning all at once floods the water with more eggs than hunters can eat."

var floor_num: int = 1
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var spawn: Array = [] # drifting: {pos, vel, age, ph}
var current := Vector2(16, -6)
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	get_parent().move_child.call_deferred(self, -1)
	player = get_tree().get_first_node_in_group("player")
	if not state.has("clumps"):
		var area = room.interior_rect(150.0)
		var list: Array = []
		for i in CLUMPS:
			var c = room.free_spot(Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y)), 60.0)
			var tubes: Array = []
			for k in randi_range(5, 8):
				tubes.append({"off": Vector2.from_angle(randf() * TAU) * randf_range(6.0, 48.0), "angle": randf_range(-0.5, 0.5), "len": randf_range(0.85, 1.15)})
			list.append({"pos": c, "tubes": tubes})
		state["clumps"] = list
		state["settled"] = []
		state["spawned"] = false
		state["eaten"] = 0
	current = Vector2.from_angle(randf() * TAU) * 16.0

func swell() -> float:
	if state.spawned:
		return 0.0
	return clamp((time - (SPAWN_AT - SWELL)) / SWELL, 0.0, 1.0)

func _physics_process(delta: float):
	time += delta
	if not state.spawned and time >= SPAWN_AT:
		_release()
	var lp = Vector2(-9999, -9999)
	if player and is_instance_valid(player) and player.health > 0:
		lp = player.global_position - room.global_position
	var kept: Array = []
	for s in spawn:
		s.age += delta
		s.vel = s.vel.lerp(current, 0.6 * delta)
		s.pos += (s.vel + Vector2(sin(time * 1.3 + s.ph) * 10.0, cos(time * 1.1 + s.ph) * 8.0)) * delta
		if s.pos.distance_to(lp) < EAT_NEAR:
			_eat(s)
		elif s.age > DRIFT_LIFE:
			_settle(s)
		else:
			kept.append(s)
	spawn = kept
	queue_redraw()

# Every clump lets go at the same moment
func _release():
	state.spawned = true
	for c in state.clumps:
		for t in c.tubes:
			var top = c.pos + t.off + Vector2(0, -46.0 * t.len).rotated(t.angle)
			for k in PER_TUBE:
				spawn.append({"pos": top, "vel": Vector2.from_angle(randf() * TAU) * randf_range(30.0, 80.0) + Vector2(0, -30), "age": randf() * 1.5, "ph": randf() * TAU})
	SoundManager.play_sfx("hit_soft", 0.7, -4.0)
	if player and is_instance_valid(player):
		player.popup_text(player.global_position + Vector2(0, -60), "SPAWNING!", Color(0.95, 0.88, 0.7))

func _eat(s: Dictionary):
	state.eaten = int(state.eaten) + 1
	SoundManager.play_sfx("hit_soft", randf_range(1.6, 1.9), -14.0)
	if int(state.eaten) % PER_ORB == 0:
		var orb = load("res://BiomassOrb.gd").new()
		orb.value = 0.04
		orb.element = "P"
		orb.position = s.pos
		room.add_child(orb)
	if int(state.eaten) == NOTE_AT:
		var m = get_tree().get_first_node_in_group("main")
		if m and m.get("hud") and m.hud.has_method("note_journal"):
			m.hud.note_journal("MASS SPAWNING", SPAWN_FACT, "")

# Uneaten spawn settles where it drifted: a new clump, every tube one size
func _settle(s: Dictionary):
	if state.settled.size() >= MAX_SETTLED:
		return
	var p: Vector2 = s.pos
	var r = room.interior_rect(40.0)
	if not r.has_point(p):
		return
	state.settled.append({"pos": p, "angle": randf_range(-0.5, 0.5)})

# A Funisia tube: a soft, segmented tube standing from the sea floor
func _tube(base: Vector2, angle: float, size: float, puff: float):
	var up = Vector2(0, -1).rotated(angle + sin(time * 1.2 + base.x * 0.03) * 0.08)
	var n = up.orthogonal()
	var h = 46.0 * size
	var w = 5.5 * size * (1.0 + puff * 0.45)
	var ink = Color(INK, 0.9)
	var a = base + n * w
	var b = base - n * w
	var tip = base + up * h
	var body := PackedVector2Array([a, a + up * h * 0.9, tip + n * w * 0.6, tip - n * w * 0.6, b + up * h * 0.9, b])
	pen.draw_colored_polygon(body, Color(0.9, 0.8, 0.62, 0.85))
	pen.draw_line(a, a + up * h * 0.9, ink, 1.3, true)
	pen.draw_line(b, b + up * h * 0.9, ink, 1.3, true)
	# Rings of the tube (Funisia means "rope")
	for k in range(1, 6):
		var c = base + up * h * k / 6.0
		pen.draw_line(c + n * w, c - n * w, Color(INK, 0.5), 0.9, true)
	pen.draw_arc(tip, w * 0.7, 0.0, TAU, 8, ink, 1.1, true)
	if puff > 0.0:
		pen.draw_circle(tip, w * (0.8 + puff), Color(0.98, 0.92, 0.72, 0.35 * puff))

func _draw():
	pen.begin(self)
	var sw = swell()
	var puff = sw * (0.6 + 0.4 * sin(time * 9.0)) if sw > 0.0 else 0.0
	for c in state.clumps:
		pen.draw_circle(c.pos, 64.0, Color(INK, 0.05))
		for t in c.tubes:
			_tube(c.pos + t.off, t.angle, t.len, puff)
	# The new cohort: every settled tube the same small size
	for s in state.settled:
		_tube(s.pos, s.angle, 0.35, 0.0)
	pen.flush()
	for s in spawn:
		var fade = clamp((DRIFT_LIFE - s.age) / 2.0, 0.25, 1.0)
		pen.draw_circle(s.pos, 11.0, Color(1.0, 0.96, 0.82, 0.22 * fade))
		pen.draw_circle(s.pos, 6.0, Color(0.99, 0.95, 0.8, 0.95 * fade))
		pen.draw_arc(s.pos, 6.0, 0.0, TAU, 10, Color(INK, 0.6 * fade), 1.1, true)
		pen.draw_circle(s.pos + Vector2(1.5, -1.5), 1.8, Color(INK, 0.45 * fade))
	pen.flush()
