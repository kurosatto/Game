# Carcass.gd
# What is left after a kill: a little heap of shell, scraps and bone, with a
# scent rising off it in wavy ink lines. Small scavenging prey in the room
# (Marrella, roachoids, little fish: most small animals take carrion) come to
# pick at it, and while they feed they hardly look up, so a kill can be bait:
# wait by it and catch them at the meal. Fed scavengers are fatter, worth
# more when caught. It is eaten away, or fades after LIFE seconds.
# You can eat from it too: rest on it and you pick off scraps (phosphorus
# and a little calcium), eating it away for the scavengers. Bait or meal.
# Enemy.die() leaves one for every animal that isn't small prey or a boss.
extends Node2D

const PLAYER_BITE := 1.4 # seconds of resting on it per scrap
var player: Node2D = null
var bite_t: float = 0.0
var scraps: int = 0 # taken by you: a few at most, it's not a full meal
const SCRAPS := 3

const LIFE := 30.0
const BITES := 10.0 # seconds of nibbling before it's picked clean
var INK: Color = preload("res://data/EraLook.gd").room_ink()

var radius: float = 22.0
var left: float = BITES
var age: float = 0.0
var seed_val: int = 0
var pen = preload("res://InkBatch.gd").new()
var bits: Array = [] # [offset, angle, length, kind]

func _ready():
	add_to_group("carcasses")
	player = get_tree().get_first_node_in_group("player")
	z_index = -1
	seed_val = randi()
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in 7:
		var off = Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf()) * 0.8
		bits.append([off, rng.randf() * TAU, rng.randf_range(0.35, 0.8) * radius, rng.randi() % 3])

func alive() -> bool:
	return age < LIFE and left > 0.0

# A scavenger feeding: true while there is anything left
func nibble(delta: float) -> bool:
	if not alive():
		return false
	left -= delta
	return true

func _process(delta: float):
	age += delta
	_player_feeds(delta)
	if age > LIFE + 1.0 or left <= -1.0:
		queue_free()
		return
	if left <= 0.0:
		left -= delta
	queue_redraw()

func _draw():
	var fade = clamp(min(LIFE + 1.0 - age, 1.0 + left), 0.0, 1.0)
	var eaten = clamp(left / BITES, 0.25, 1.0)
	pen.begin(self)
	var ink = Color(INK.r, INK.g, INK.b, 0.85 * fade)
	var wash = Color(0.45, 0.32, 0.2, 0.22 * fade)
	# A pale stain where it lies, shrinking as it's eaten
	pen.draw_circle(Vector2.ZERO, radius * eaten, wash)
	for b in bits:
		var o: Vector2 = b[0] * eaten
		var d = Vector2.from_angle(b[1]) * b[2] * 0.5 * eaten
		match b[3]:
			0: # a shell plate: a curved stroke
				pen.draw_arc(o, b[2] * 0.45 * eaten, b[1], b[1] + 2.2, 8, ink, 2.2, true)
			1: # a bone or spine: a line with knobbed ends
				pen.draw_line(o - d, o + d, ink, 2.4, true)
				pen.draw_circle(o - d, 2.4, ink)
				pen.draw_circle(o + d, 2.4, ink)
			_: # a scrap: a dot
				pen.draw_circle(o, 2.6, ink)
	# Scent rising off it in wavy lines, as long as there is something left
	if left > 0.0:
		var sc = Color(INK.r, INK.g, INK.b, 0.35 * fade)
		for k in 3:
			var x0 = (k - 1) * radius * 0.6
			var pts = PackedVector2Array()
			var t = fmod(age * 0.6 + k * 0.33, 1.0)
			for j in 7:
				var y = -radius * 0.6 - j * 8.0 - t * 16.0
				pts.append(Vector2(x0 + sin(age * 2.5 + j * 0.9 + k) * 5.0, y))
			pen.draw_polyline(pts, Color(sc.r, sc.g, sc.b, sc.a * (1.0 - t * 0.6)), 1.6, true)
	pen.flush()

# Resting on the carcass, you eat from it: a scrap every PLAYER_BITE seconds
func _player_feeds(delta: float):
	var cap = SCRAPS + (2 if is_carrion_feeder(player) else 0) if player and is_instance_valid(player) else SCRAPS
	if player == null or not is_instance_valid(player) or player.health <= 0 or not alive() or scraps >= cap:
		bite_t = 0.0
		return
	if player.global_position.distance_to(global_position) > radius + 26.0 or player.velocity.length() > 90.0:
		bite_t = 0.0
		return
	var rate = 2.5 if is_carrion_feeder(player) else 1.0
	bite_t += delta * rate
	left -= delta * 0.8 * rate # you eat faster than the little ones
	if rate > 1.0:
		var m = get_tree().get_first_node_in_group("main")
		if m and m.has_method("note_behaviour"):
			m.note_behaviour("carrion_feeder", global_position)
	if bite_t >= PLAYER_BITE:
		bite_t = 0.0
		scraps += 1
		var orb = load("res://BiomassOrb.gd").new()
		orb.value = 0.05
		orb.element = "P" if randf() < 0.7 else "Ca"
		orb.position = position + Vector2.from_angle(randf() * TAU) * radius * 0.5
		get_parent().add_child(orb)
		SoundManager.play_sfx("atk_bite", randf_range(1.2, 1.4), -10.0)

# Lineages built to clean up the dead: hagfish (they bore into a carcass and
# feed from inside), horseshoe crabs, crabs and their kin, and sea stars.
# They strip a carcass far faster than anyone else.
const CARRION_FEEDERS = ["hagfish", "horseshoe_crab", "malacostracan", "sea_star"]
static var _feeder_cache: Dictionary = {}

static func is_carrion_feeder(p: Node) -> bool:
	var form = String(p.get("current_character_id"))
	if not _feeder_cache.has(form):
		var line: Array = preload("res://data/Reproduction.gd").ancestry(form)
		_feeder_cache[form] = CARRION_FEEDERS.any(func(c): return line.has(c))
	return _feeder_cache[form]
