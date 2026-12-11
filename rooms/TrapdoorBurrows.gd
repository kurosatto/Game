# TrapdoorBurrows.gd
# Spider burrows (data/SpecialRooms.gd "trapdoors", coal swamp). The living
# Liphistius, last of the segmented Mesothelae spiders like Carboniferous
# Arthrolycosa, waits under a hinged silk lid with lines of silk fanned out
# over the ground; a footfall on a line brings it out in a flash. Here a few
# lids lie hidden among the litter, each with its fan of trip lines. Run over
# the lines and the spider bursts out at you. Creep up slowly, or shoot the
# lid, and it is flushed out dazed.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const BURROWS := 4
const TRIP := 92.0         # how far the trip lines reach
const CREEP := 120.0       # slower than this and you don't shake the lines
const LID := 17.0

var floor_num: int = 4
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var burrows: Array = []    # {pos, sprung, angle}
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	get_parent().move_child.call_deferred(self, -1)
	player = get_tree().get_first_node_in_group("player")
	if not state.has("burrows"):
		var area = room.interior_rect(140.0)
		var list: Array = []
		for i in BURROWS:
			var p = room.free_spot(Vector2(lerp(area.position.x, area.end.x, (i + 0.5) / BURROWS) + randf_range(-60.0, 60.0), randf_range(area.position.y, area.end.y)), 60.0)
			list.append({"pos": p, "sprung": false, "angle": randf() * TAU})
		state["burrows"] = list
	burrows = state.burrows

func _physics_process(delta: float):
	time += delta
	if room.room_data.cleared:
		return
	var lp = player.global_position - global_position if player and is_instance_valid(player) else Vector2.INF
	for b in burrows:
		if b.sprung:
			continue
		# A shot that lands on the lid flushes it out
		for t in get_tree().get_nodes_in_group("tears"):
			if is_instance_valid(t) and not t.get("is_enemy_tear") and (t.global_position - global_position).distance_to(b.pos) < LID + 14.0:
				_spring(b, true)
				break
		if b.sprung or lp == Vector2.INF or player.health <= 0:
			continue
		if lp.distance_to(b.pos) < TRIP:
			_spring(b, player.velocity.length() < CREEP and player.get("is_dashing") != true)

func _spring(b: Dictionary, flushed: bool):
	b.sprung = true
	var dir = Vector2.RIGHT.rotated(b.angle)
	if player and is_instance_valid(player):
		dir = ((player.global_position - global_position) - b.pos).normalized()
	room.spawn_enemy(b.pos + dir * 10.0, "orbiter@Arthrolycosa", floor_num)
	var s = room.active_enemies.back()
	if not is_instance_valid(s):
		return
	if flushed:
		s.apply_stun(2.0)
		if player and is_instance_valid(player):
			player.popup_text(global_position + b.pos, "FLUSHED", Color(1.0, 0.8, 0.4))
	else:
		s.become_hostile()
		s.knockback_velocity = dir * 700.0 # out in a flash
		SoundManager.play_sfx("enemy_lunge", 1.2)
	var main = get_tree().get_first_node_in_group("main")
	if main and main.has_method("note_behaviour"):
		main.note_behaviour("trapdoor", global_position + b.pos)
	queue_redraw()

func _draw():
	pen.begin(self)
	for b in burrows:
		var c: Vector2 = b.pos
		if not b.sprung:
			# Trip lines: fine silk fanned over the litter, easy to miss
			for k in 8:
				var a = b.angle + TAU * k / 8.0 + sin(k * 3.1) * 0.2
				var end = c + Vector2.from_angle(a) * (TRIP * (0.75 + 0.25 * sin(k * 1.7)))
				pen.draw_line(c + Vector2.from_angle(a) * LID, end, Color(INK, 0.22), 1.0, true)
			# The lid, shut: a disc of silk and soil, its hinge on one side
			pen.draw_circle(c, LID, Color(INK, 0.32))
			pen.draw_arc(c, LID, b.angle + 0.5, b.angle + TAU - 0.5, 18, Color(INK, 0.55), 1.4, true)
			pen.draw_arc(c, LID, b.angle - 0.5, b.angle + 0.5, 6, Color(INK, 0.85), 2.4, true)
			for k in 5:
				pen.draw_circle(c + Vector2.from_angle(k * 2.3 + b.angle) * LID * 0.5, 1.3, Color(INK, 0.4))
		else:
			# Open: the dark mouth and the lid flipped back on its hinge
			pen.draw_circle(c, LID * 0.85, Color(0.12, 0.08, 0.05, 0.75))
			var hinge = c + Vector2.from_angle(b.angle) * LID
			var back = hinge + Vector2.from_angle(b.angle) * LID
			pen.draw_arc(back, LID * 0.9, 0.0, TAU, 16, Color(INK, 0.7), 1.4, true)
	pen.flush()
