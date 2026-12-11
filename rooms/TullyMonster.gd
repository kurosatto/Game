# TullyMonster.gd
# The Tully monster, Tullimonstrum gregarium (data/SpecialRooms.gd "tully",
# Carboniferous sea world). Mazon Creek in Illinois has thousands of them:
# a soft, segmented swimmer about 30 cm long, with eyes on the ends of a
# stiff bar across its back, a long thin proboscis ending in a little toothed
# claw, and a tail fin. Nobody agrees what it was: a vertebrate, a kind of
# lamprey, a mollusc or something else; the argument has run since 1958.
# Here one drifts about the murky estuary water. It is shy: rush near it and
# it darts away. Hold still near it and you sketch it, stroke by stroke,
# like FieldSketch.gd; the finished sketch gives elements and a journal
# entry, and the animal drifts off.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const SKETCH_RANGE := 260.0
const SKETCH_TIME := 3.0
const STILL := 45.0
const SPOOK := 150.0     # px/s: faster than this, near it, scares it off
const SPOOK_NEAR := 240.0
const DRIFT := 55.0
const DART := 420.0
const SIZE := 1.35
const TULLY_FACT = "Tullimonstrum, the Tully monster, is the state fossil of Illinois: thousands come from the Mazon Creek ironstone nodules. A soft swimmer about 30 cm long, with eyes on the ends of a stiff bar across its body and a long thin proboscis ending in a toothed claw. Nobody agrees what it was. It has been called a worm, a mollusc, an arthropod and a vertebrate kin to lampreys, and the argument still goes on."

var floor_num: int = 6
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var pos := Vector2(960, 540)
var heading := 0.0
var dart := 0.0
var progress := 0.0
var leaving := 0.0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = 3
	player = get_tree().get_first_node_in_group("player")
	if state.get("sketched", false):
		visible = false
		set_physics_process(false)
		return
	var area = room.interior_rect(220.0)
	pos = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
	heading = randf() * TAU

func _physics_process(delta: float):
	time += delta
	var area = room.interior_rect(150.0)
	if leaving > 0.0:
		leaving += delta
		pos += Vector2.from_angle(heading) * DRIFT * 1.5 * delta
		modulate.a = clamp(1.0 - leaving / 3.0, 0.0, 1.0)
		if leaving > 3.0:
			visible = false
			set_physics_process(false)
		queue_redraw()
		return
	var lp = player.global_position - room.global_position if player and is_instance_valid(player) else Vector2.INF
	var d = lp.distance_to(pos)
	if dart > 0.0:
		dart -= delta
		pos += Vector2.from_angle(heading) * DART * (dart / 1.2) * delta
	else:
		# Lazy drifting, weaving, turning back from the edges
		heading += sin(time * 0.7) * 0.6 * delta
		var ahead = pos + Vector2.from_angle(heading) * 120.0
		if not area.has_point(ahead):
			heading = lerp_angle(heading, (area.get_center() - pos).angle(), delta * 1.6)
		pos += Vector2.from_angle(heading) * DRIFT * delta
		if d < SPOOK_NEAR and player.velocity.length() > SPOOK:
			# Startled: it darts away, and the sketch slips
			heading = (pos - lp).angle()
			dart = 1.2
			progress = max(0.0, progress - 0.35)
			SoundManager.play_sfx("dash", 1.6, -10.0)
	pos = Vector2(clamp(pos.x, area.position.x, area.end.x), clamp(pos.y, area.position.y, area.end.y))
	# Sketching it: hold still nearby
	if d < SKETCH_RANGE and player.velocity.length() < STILL and dart <= 0.0:
		progress += delta / SKETCH_TIME
		if progress >= 1.0:
			_sketched()
	else:
		progress = max(0.0, progress - delta * 0.15)
	queue_redraw()

func _sketched():
	progress = 0.0
	state["sketched"] = true
	leaving = 0.01
	var orb_script = load("res://BiomassOrb.gd")
	for el in ["P", "Fe", "S"]:
		var orb = orb_script.new()
		orb.value = 0.06
		orb.element = el
		orb.position = room.to_local(player.global_position) + Vector2.from_angle(randf() * TAU) * 30.0
		room.add_child(orb)
	player.popup_text(player.global_position + Vector2(0, -70), "SKETCHED!", Color(0.98, 0.82, 0.5))
	SoundManager.play_sfx("hit_soft", 1.4, -4.0)
	var m = get_tree().get_first_node_in_group("main")
	if m and m.get("hud") and m.hud.has_method("note_journal"):
		m.hud.note_journal("TULLY MONSTER", TULLY_FACT, "")
	if m and m.has_method("tally"):
		m.tally("sketch")

func _draw():
	pen.begin(self)
	pen.draw_set_transform(pos * (1.0 - SIZE), 0.0, Vector2(SIZE, SIZE)) # scaled about itself
	var ax = Vector2.from_angle(heading)
	var n = ax.orthogonal()
	var ink = Color(INK, 0.95)
	var wave = sin(time * 5.0) * 0.12
	# Body: a slim, segmented spindle with a gentle swimming wave
	var spine: Array = []
	for k in 12:
		var t = k / 11.0
		spine.append(pos + ax * (t - 0.5) * 120.0 + n * sin(t * PI * 1.5 - time * 5.0) * 5.0 * (1.0 - t))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for k in 12:
		var t = k / 11.0
		var w = 13.0 * sin(clamp(t * 1.1, 0.05, 1.0) * PI) + 2.0
		left.append(spine[k] + n * w)
		right.append(spine[k] - n * w)
	var body := PackedVector2Array(left)
	for k in range(11, -1, -1):
		body.append(right[k])
	pen.draw_colored_polygon(body, Color(0.86, 0.76, 0.6, 0.9))
	pen.draw_polyline(left, ink, 2.0, true)
	pen.draw_polyline(right, ink, 2.0, true)
	for k in range(2, 10):
		pen.draw_line(left[k], right[k], Color(INK, 0.4), 1.1, true)
	# Tail fin: a rhomboid vane at the back
	var tail: Vector2 = spine[0]
	var fin = PackedVector2Array([tail, tail - ax * 16.0 + n * 18.0, tail - ax * 34.0, tail - ax * 16.0 - n * 18.0, tail])
	pen.draw_colored_polygon(fin, Color(0.86, 0.76, 0.6, 0.8))
	pen.draw_polyline(fin, ink, 1.8, true)
	# The eye bar: a stiff bar across the body with an eye on each end
	var bar_at: Vector2 = spine[8]
	var bar_n = n.rotated(wave)
	pen.draw_line(bar_at - bar_n * 30.0, bar_at + bar_n * 30.0, ink, 2.4, true)
	for side in [1.0, -1.0]:
		var e = bar_at + bar_n * 30.0 * side
		pen.draw_circle(e, 5.5, Color(0.2, 0.13, 0.08, 0.9))
		pen.draw_arc(e, 6.5, 0.0, TAU, 10, ink, 1.4, true)
	# The proboscis: long and thin, ending in a little toothed claw
	var head: Vector2 = spine[11]
	var prob := PackedVector2Array()
	for k in 10:
		var t = k / 9.0
		prob.append(head + ax * t * 70.0 + n * sin(t * PI + time * 2.0) * 6.0)
	pen.draw_polyline(prob, ink, 2.0, true)
	var tip: Vector2 = prob[9]
	var open = 0.35 + 0.25 * sin(time * 3.0)
	for side in [1.0, -1.0]:
		var jaw = ax.rotated(side * open)
		pen.draw_line(tip, tip + jaw * 12.0, ink, 2.0, true)
		for j in 3:
			var q = tip + jaw * (4.0 + j * 3.5)
			pen.draw_line(q, q - jaw.orthogonal() * side * 3.0, ink, 1.0, true)
	pen.flush()
	pen.draw_set_transform(Vector2.ZERO)
	# The sketch ring, drawn on as you watch
	if progress > 0.0:
		var r = 120.0
		var end = -PI * 0.5 + TAU * progress
		pen.draw_arc(pos, r, -PI * 0.5, end, 48, Color(INK, 0.85), 3.0, true)
		pen.draw_arc(pos + Vector2(1.5, -1.0), r + 3.0 + sin(time * 3.0), -PI * 0.5 + 0.08, end - 0.05, 48, Color(INK, 0.45), 1.6, true)
		var nib_at = pos + Vector2.from_angle(end) * r
		pen.draw_circle(nib_at, 4.0, Color(INK, 0.9))
		pen.flush()
