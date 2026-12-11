# Coprolite.gd
# Fossil dung, left by a hunter some seconds after a meal (Enemy.eat). The
# droppings of sharks and other fish with a spiral valve in the gut come out
# twisted like a screw; the rest are lumpy pellets. Pick one up and you learn
# what it ate (the field journal), and get its phosphate: in the 1800s English
# farmers dug coprolites by the ton as fertiliser.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const PICK_R := 34.0

var maker: String = ""   # who left it
var meal: String = ""    # what it had eaten
var spiral: bool = false # shark-style spiral coprolite
var pic: String = ""      # the maker's sheet, for the journal
var seed_val: int = 0
var time: float = 0.0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	add_to_group("coprolites")
	z_index = 0
	if seed_val == 0:
		seed_val = randi()
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float):
	time += delta
	var p = get_tree().get_first_node_in_group("player")
	if time > 0.5 and p and is_instance_valid(p) and p.global_position.distance_to(global_position) < PICK_R:
		pick_up(p)

func pick_up(p: Node2D):
	var orb = load("res://BiomassOrb.gd").new()
	orb.value = 0.06
	orb.element = "P"
	orb.position = position
	if get_parent():
		get_parent().add_child(orb)
	SoundManager.play_sfx("hit_soft", 0.8, -6.0)
	var main = get_tree().get_first_node_in_group("main")
	if main:
		if main.has_method("note_behaviour"):
			main.note_behaviour("coprolite")
		if main.get("hud") and main.hud.has_method("note_journal") and maker != "" and meal != "":
			var kind = "a spiral coprolite" if spiral else "a coprolite"
			main.hud.note_journal("DROPPINGS OF %s" % maker.to_upper(), "You found %s left by %s, full of bits of %s. Fossil dung is how we know who ate whom." % [kind, maker, meal], pic)
	if p.has_method("popup_text") and meal != "":
		p.popup_text(global_position + Vector2(0, -40), meal.to_upper() + " INSIDE", Color(0.98, 0.82, 0.5))
	queue_free()

func _draw():
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	var col = Color(0.42, 0.33, 0.22)
	pen.begin(self)
	if spiral:
		# A tapering screw: a body with slanting coils
		var L = 30.0
		var body := PackedVector2Array()
		for i in 9:
			var f = i / 8.0
			body.append(Vector2(-L * 0.5 + L * f, -lerp(7.0, 3.0, f)))
		for i in 9:
			var f = 1.0 - i / 8.0
			body.append(Vector2(-L * 0.5 + L * f, lerp(7.0, 3.0, f)))
		pen.draw_colored_polygon(body, col)
		body.append(body[0])
		pen.draw_polyline(body, INK, 1.6, true)
		for k in 6:
			var x = -L * 0.42 + k * L * 0.16
			var h = lerp(7.0, 3.5, (x + L * 0.5) / L)
			pen.draw_line(Vector2(x - 3.0, -h), Vector2(x + 3.0, h), Color(INK, 0.75), 1.3, true)
	else:
		# Two or three lumpy pellets
		var n = 2 + rng.randi() % 2
		for k in n:
			var c = Vector2(k * 10.0 - n * 5.0, rng.randf_range(-3.0, 3.0))
			var r = rng.randf_range(5.5, 7.5)
			pen.draw_circle(c, r, col, true, -1.0, true)
			pen.draw_arc(c, r, 0.0, TAU, 14, INK, 1.4, true)
			pen.draw_circle(c + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2)), 1.2, Color(0.9, 0.85, 0.7, 0.8), true, -1.0, true)
	pen.flush()
