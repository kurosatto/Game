# YourFossil.gd
# The fossil of your last run's creature, waiting in one fight room of the
# era where it died (Main.place_your_fossil). Its body lies pressed into a
# bed of fine mud, half under silt. Once the room is clear, stand on it a
# moment to brush the silt away: the bones (or shell, or cuticle) give back
# some of the elements they were made of, and the past-runs page marks that
# run's fossil as found. Drawn like Exuvia.gd, with the real body art
# (PlayerBody.gd) frozen and stained the colour of stone.
extends Node2D

const PlayerBody = preload("res://PlayerBody.gd")
const HitFX = preload("res://HitFX.gd")
const SR = preload("res://data/SpecialRooms.gd")
var INK: Color = preload("res://data/EraLook.gd").room_ink()
const DIG_TIME := 1.0 # seconds standing on it
const DIG_RANGE := 90.0
const STONE = Color(0.68, 0.6, 0.47, 0.85)
const LIGHT = Color(1.0, 0.95, 0.84, 0.55)

var info: Dictionary = {} # {form, form_name, killer, era, index, clade}
var dug: bool = false
var on_dug: Callable = Callable()
var player: Node2D = null
var room: Node = null
var dig: float = 0.0
var time: float = 0.0
var _arts: Array = []
var _frames: int = 0
var bed := PackedVector2Array()
var silt: Array = [] # [pos, radius]
var _over: Node2D = null # silt and label, drawn over the body

# What a lineage's hard parts are made of, from its first split in
# data/Lineages.gd: bone is calcium phosphate, shells, plates and cuticle are
# calcium carbonate. A lone cell only leaves a speck of organic matter.
static func elements_for(form_id: String) -> Array:
	var path := ""
	var tree = preload("res://data/Lineages.gd").TREE
	for p in tree:
		if tree[p].id == form_id:
			path = p
			break
	if path == "":
		return ["P", "S"]
	match path.split(",")[0]:
		"0": return ["P", "Ca"] # chordates: bone and teeth
		"1": return ["Ca", "Ca"] # echinoderms: calcite plates
		"2": return ["Ca", "Ca"] # molluscs: aragonite and calcite shell
		"3": return ["Ca", "P"] # arthropods: mineralised cuticle
	return ["Ca"]

static func units_for(era: int) -> float:
	return 2.5 + 0.5 * era

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(String(info.get("form", ""))) + int(info.get("index", 0)) * 131
	for i in 18:
		var a = TAU * i / 18.0
		bed.append(Vector2.from_angle(a) * Vector2(118, 74) * rng.randf_range(0.9, 1.06))
	bed.append(bed[0])
	for i in 11:
		silt.append([Vector2(rng.randf_range(-80, 80), rng.randf_range(-44, 44)), rng.randf_range(20, 36)])
	var rot = rng.randf_range(-0.6, 0.6) - PI / 2.0
	# Embossed: a pale copy up-left catches the light, the stone copy sits on it
	for k in 2:
		var art = PlayerBody.new()
		art.preview = true
		art.set_form(String(info.get("form", "")))
		art.rotation = rot
		art.scale = Vector2.ONE * 1.3
		art.position = Vector2(-2.5, -2.5) if k == 0 else Vector2.ZERO
		art.modulate = LIGHT if k == 0 else STONE
		add_child(art)
		_arts.append(art)
	_over = Node2D.new()
	_over.draw.connect(_draw_over)
	add_child(_over)
	_set_reveal(1.0 if dug else 0.3)

func _set_reveal(a: float):
	for k in _arts.size():
		_arts[k].modulate.a = (LIGHT.a if k == 0 else STONE.a) * a

func _process(delta: float):
	time += delta
	_frames += 1
	if _frames == 3:
		for art in _arts:
			art.set_process(false) # a fossil doesn't move: draw it once
	if dug or player == null or not is_instance_valid(player) or player.health <= 0:
		if not dug and dig > 0.0:
			dig = 0.0
			_over.queue_redraw()
		return
	var ready = room == null or room.get("room_data") == null or room.room_data.cleared
	var on = ready and player.global_position.distance_to(global_position) < DIG_RANGE
	var before = dig
	dig = clampf(dig + (delta if on else -delta * 2.0), 0.0, DIG_TIME)
	if dig != before:
		_set_reveal(lerpf(0.3, 1.0, dig / DIG_TIME))
		_over.queue_redraw()
	if dig >= DIG_TIME:
		uncover()
	elif fmod(time, 0.5) < delta:
		_over.queue_redraw() # shows the label once the room is clear

func uncover():
	dug = true
	_set_reveal(1.0)
	var form_id = String(info.get("form", ""))
	SR.spill(get_parent(), position, elements_for(form_id), units_for(int(info.get("era", 1))), 6)
	var sm = get_node_or_null("/root/SoundManager")
	if sm: sm.play_sfx("level_up", 0.8, -5.0)
	HitFX.pop(get_parent(), global_position, Color(0.88, 0.8, 0.66), 40.0, 240.0, 0.45)
	if on_dug.is_valid():
		on_dug.call()
	preload("res://data/Progress.gd").mark_fossil_found(int(info.get("index", -1)))
	var main = get_tree().get_first_node_in_group("main")
	if main and main.get("hud"):
		var who = String(info.get("form_name", "")).to_lower().capitalize()
		var how = "killed by %s. " % info.killer if String(info.get("killer", "")) != "" else ""
		main.hud.show_item_banner("YOUR FOSSIL: " + who.to_upper(),
			"Your last %s, %sBuried fast in fine mud, its hard parts turned to stone. Most animals that ever lived left no fossil at all." % [who.to_lower(), how],
			true, -1.0, "Your last " + who.to_lower())
	_over.queue_redraw()

func _draw():
	# The mud bed, with its bedding planes
	draw_colored_polygon(bed, Color(0.8, 0.73, 0.6, 0.85))
	draw_polyline(bed, Color(INK, 0.75), 2.4, true)
	for k in range(-3, 4):
		var y = k * 17.0
		var w = 110.0 * sqrt(max(0.0, 1.0 - pow(y / 74.0, 2)))
		var pts := PackedVector2Array()
		for i in 9:
			var x = -w + 2.0 * w * i / 8.0
			pts.append(Vector2(x, y + sin(x * 0.05 + k) * 3.0))
		draw_polyline(pts, Color(INK, 0.18), 1.1, true)

func _draw_over():
	if dug:
		return
	# Silt still lying over it, thinning as you brush
	var left = 1.0 - dig / DIG_TIME
	for s in silt:
		_over.draw_circle(s[0], s[1] * (0.4 + 0.6 * left), Color(0.82, 0.76, 0.64, 0.75 * left))
	var ready = room == null or room.get("room_data") == null or room.room_data.cleared
	if ready:
		if dig > 0.0:
			_over.draw_arc(Vector2.ZERO, 100.0, -PI / 2, -PI / 2 + TAU * dig / DIG_TIME, 40, Color(INK, 0.85), 4.0, true)
		SR.draw_label(_over, Vector2(0, -98), "STAND TO DIG", 22, 0.9)
