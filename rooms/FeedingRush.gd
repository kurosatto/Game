# FeedingRush.gd
# Catching fleeing prey one after another is a feeding rush: each small prey
# caught within WINDOW seconds of the last adds an ink tally stroke over your
# head (gate tallies of five, as a field naturalist counts), and from the
# third catch on each one spills extra elements. A predator that hits a
# scattering shoal hard eats well; stop to rest and the count is gone.
# Enemy.die() calls caught() for harmless "skittish" prey.
extends Node2D

const WINDOW := 3.0
const FADE := 0.5
const INK := Color(0.24, 0.16, 0.09)
const BONUS_FROM := 3

var pen = preload("res://InkBatch.gd").new()
var streak := 0
var best := 0
var timer := 0.0
var since := 0.0 # time since the newest stroke, for drawing it in

static func for_player(player: Node2D) -> Node2D:
	if player == null or not is_instance_valid(player):
		return null
	var n = player.get_node_or_null("FeedingRush")
	if n == null:
		n = load("res://rooms/FeedingRush.gd").new()
		n.name = "FeedingRush"
		player.add_child(n)
	return n

# A prey animal was caught at world position `at`; returns the streak
static func caught(player: Node2D, prey: Node2D) -> int:
	var n = for_player(player)
	if n == null:
		return 0
	return n._catch(prey)

func _ready():
	z_as_relative = false
	z_index = 30
	position = Vector2(0, -128)
	scale = Vector2.ONE * 1.3

func _catch(prey: Node2D) -> int:
	streak = streak + 1 if timer > 0.0 else 1
	best = max(best, streak)
	timer = WINDOW
	since = 0.0
	SoundManager.play_sfx("dna_pickup", 0.9 + 0.07 * min(streak, 10), -3.0)
	if streak >= BONUS_FROM and prey and is_instance_valid(prey) and prey.get_parent():
		_spill_bonus(prey)
		var m = get_tree().get_first_node_in_group("main")
		if m and m.has_method("note_behaviour"):
			m.note_behaviour("rush")
	queue_redraw()
	return streak

# Extra elements from the prey's own body, more the longer the rush runs
func _spill_bonus(prey: Node2D):
	var BM = preload("res://data/Biominerals.gd")
	var els: Array = BM.fauna_elements(String(prey.get("fauna_name")))
	if els.is_empty():
		return
	var units = BM.YIELD * 0.5 * min(streak - BONUS_FROM + 1, 4)
	var orb_script = load("res://BiomassOrb.gd")
	var count = 2 if streak >= 5 else 1
	for i in count:
		var orb = orb_script.new()
		orb.value = units / count
		orb.element = els.pick_random()
		orb.position = prey.position + Vector2.from_angle(randf() * TAU) * 14.0
		prey.get_parent().add_child(orb)

func _process(delta: float):
	if streak <= 0:
		return
	since += delta
	timer -= delta
	if timer <= -FADE:
		streak = 0
	queue_redraw()

func _draw():
	if streak <= 0:
		return
	pen.begin(self)
	var alpha = clamp(1.0 + timer / FADE, 0.0, 1.0) if timer < 0.0 else 1.0
	var col = Color(INK.r, INK.g, INK.b, 0.9 * alpha)
	var groups = int(ceil(streak / 5.0))
	var gw := 34.0
	var x0 = -(groups * gw + (groups - 1) * 10.0) / 2.0
	for s in streak:
		var g = s / 5
		var k = s % 5
		var gx = x0 + g * (gw + 10.0)
		# The newest stroke is drawn in quickly, pen to paper
		var grow = clamp(since / 0.12, 0.0, 1.0) if s == streak - 1 else 1.0
		var wob = sin(float(s) * 2.3) * 1.5
		var a: Vector2
		var b: Vector2
		if k < 4:
			a = Vector2(gx + 4.0 + k * 8.5 + wob * 0.4, -14.0 + wob)
			b = Vector2(gx + 3.0 + k * 8.5 - wob * 0.3, 14.0 - wob * 0.5)
		else:
			a = Vector2(gx - 2.0, 10.0)
			b = Vector2(gx + gw + 1.0, -9.0 + wob)
		pen.draw_line(a, a.lerp(b, grow), col, 3.2 if k < 4 else 2.8, true)
	# The window running out: a thin ink rule shrinking under the tally
	if timer > 0.0:
		var w = groups * gw + (groups - 1) * 10.0
		pen.draw_line(Vector2(x0, 24.0), Vector2(x0 + w * timer / WINDOW, 24.0), Color(col.r, col.g, col.b, 0.45 * alpha), 1.6, true)
	pen.flush()
