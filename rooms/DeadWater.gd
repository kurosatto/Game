# DeadWater.gd
# Water without oxygen (data/SpecialRooms.gd "anoxia", Permian sea). The
# Kupferschiefer of Germany holds whole shoals of Palaeoniscum that died
# together, unbitten and unscavenged, when oxygen-starved bottom water
# spread over the sea floor. Here a front of dead water creeps in from one
# side and stops halfway. Animals caught in it slow and suffocate, so lure
# them in; you suffocate too unless your line breathes air.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const CREEP_TIME := 22.0   # to reach its furthest
const REACH := 0.5         # of the room's width
const SUFFOCATE := 0.09    # of an animal's health per second
const SLOW := 0.55         # an animal's pace in it
const PLAYER_EVERY := 2.4  # one hit per this many seconds in it
const SUFFOCATION_FACT = "In the Permian Zechstein Sea, bottom water now and then lost its oxygen and filled with hydrogen sulphide. Fish that swam into it died where they were, and with no scavengers to touch them they lie whole in the Kupferschiefer shale, whole shoals of Palaeoniscum together, every scale in place."

var floor_num: int = 7
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var side: float = -1.0     # -1 creeps in from the left, +1 from the right
var front: float = 0.0     # 0..1 of the way to its reach
var area: Rect2
var player_t: float = 1.0
var said_journal: bool = false
var air_breather: bool = false
var specks: Array = []
var redraw_t: float = 0.0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	get_parent().move_child.call_deferred(self, -1)
	player = get_tree().get_first_node_in_group("player")
	area = room.interior_rect(0.0)
	side = float(state.get("side", -1.0 if randf() < 0.5 else 1.0))
	state["side"] = side
	front = float(state.get("front", 0.0))
	if player and is_instance_valid(player) and player.get("current_character_id") != null:
		air_breather = preload("res://data/Reproduction.gd").ancestry(player.current_character_id).has("lobe_finned_shorewalker")
	for i in 60:
		specks.append(Vector2(randf(), randf()))

func edge_x(y: float) -> float:
	var depth = area.size.x * REACH * smoothstep(0.0, 1.0, front)
	var wave = sin(y * 0.012 + time * 0.8) * 26.0 + sin(y * 0.031 - time * 1.3) * 10.0
	if side < 0.0:
		return area.position.x + depth + wave * front
	return area.end.x - depth - wave * front

func in_dead_water(lp: Vector2) -> bool:
	if front <= 0.01:
		return false
	var x = edge_x(lp.y)
	return lp.x < x if side < 0.0 else lp.x > x

func active() -> bool:
	return not room.room_data.cleared

func _physics_process(delta: float):
	time += delta
	if not active():
		for e in room.active_enemies:
			if is_instance_valid(e) and e.get("chill") != null:
				e.chill = 1.0
		redraw_t -= delta
		if redraw_t <= 0.0:
			redraw_t = 0.2
			queue_redraw()
		return
	front = min(1.0, front + delta / CREEP_TIME)
	state["front"] = front
	for e in room.active_enemies.duplicate():
		if not is_instance_valid(e) or e.dead or not (e is CharacterBody2D) or (e.has_method("is_boss") and e.is_boss()):
			continue
		if e.get("chill") == null:
			continue
		if in_dead_water(e.global_position - global_position):
			e.chill = SLOW
			e.health -= e.max_health * SUFFOCATE * delta
			if e.health <= 0.0:
				e.health = 0.01
				e.take_damage(9999.0)
				_journal()
		else:
			e.chill = 1.0
	if player and is_instance_valid(player) and player.health > 0 and not air_breather:
		if in_dead_water(player.global_position - global_position):
			player_t -= delta
			if player.slow_timer <= 0.0 or player.slow_mult >= 0.8:
				player.slow_mult = 0.8
				player.slow_timer = 0.1
			if player_t <= 0.0:
				player_t = PLAYER_EVERY
				if player.has_method("popup_text"):
					player.popup_text(player.global_position, "NO OXYGEN", Color(0.75, 0.7, 1.0))
				player.take_damage(1, "dead water")
		else:
			player_t = min(player_t + delta, 1.0)
	redraw_t -= delta
	if redraw_t <= 0.0:
		redraw_t = 0.05
		queue_redraw()

func _journal():
	if said_journal:
		return
	said_journal = true
	var main = get_tree().get_first_node_in_group("main")
	if main and main.get("hud") and main.hud.has_method("note_journal"):
		main.hud.note_journal("SUFFOCATED", SUFFOCATION_FACT, "res://assets/lineages/ray_finned_fish_sheet.png")

func _exit_tree():
	if room:
		for e in room.active_enemies:
			if is_instance_valid(e) and e.get("chill") != null:
				e.chill = 1.0

func _draw():
	if front <= 0.01 or not active():
		return
	pen.begin(self)
	var top = area.position.y
	var bot = area.end.y
	var poly := PackedVector2Array()
	var line := PackedVector2Array()
	var outer = area.position.x - 400.0 if side < 0.0 else area.end.x + 400.0
	poly.append(Vector2(outer, top))
	for k in 25:
		var y = lerp(top, bot, k / 24.0)
		var p = Vector2(edge_x(y), y)
		poly.append(p)
		line.append(p)
	poly.append(Vector2(outer, bot))
	if side > 0.0:
		poly.reverse()
	# Dark, still water: a dim wash and a stipple of sulphur bacteria
	pen.draw_colored_polygon(poly, Color(0.2, 0.16, 0.24, 0.34))
	pen.draw_polyline(line, Color(INK, 0.7), 2.2, true)
	pen.flush()
	for s in specks:
		var y = lerp(top, bot, s.y)
		var x0 = edge_x(y)
		var x = lerp(area.position.x, x0, s.x) if side < 0.0 else lerp(x0, area.end.x, s.x)
		pen.draw_circle(Vector2(x, y + sin(time * 0.5 + s.x * 9.0) * 4.0), 1.5, Color(INK, 0.4))
	pen.flush()
