# HuntingGround.gd
# A big hunter's home range (data/SpecialRooms.gd "range"). Big predators
# keep to a home range and walk it over and over; the animals that live
# there keep still and keep to cover while it passes. Here an elder hunter
# of the era (Megalograptus, Inostrancevia, Orthacanthus) walks a loop
# round the room, stopping to look about, its line of sight drawn as a
# dashed wedge. The remains of its kills lie in the middle: rest on one to
# pick it over. Stay out of its sight, or in the growth, and it never knows
# you were there; be seen, or hit it, and the doors shut on a fight.
extends Node2D

var INK: Color = preload("res://data/EraLook.gd").room_ink()
const HUNTERS = {3: "pacer@Megalograptus", 5: "pacer@Inostrancevia", 6: "charger@Orthacanthus"}
const SIGHT := 420.0
const HALF_ANGLE := 0.55
const SPOT_TIME := 0.45  # seconds in plain sight before it knows you
const WALK := 105.0
const LOOK_TIME := 2.2   # stops at each turn of the loop and looks about
const CACHES := 3
const PICK_TIME := 0.8
const RANGE_FACT = "Big hunters keep to a home range and walk it over and over, and the animals living there learn to keep still and keep to cover as it passes. Where it eats, the remains of its kills pile up: bone beds like this are how palaeontologists find out what the big predators ate."

var floor_num: int = 3
var room: Node2D = null
var state: Dictionary = {}
var player: Node2D = null
var time: float = 0.0
var hunter: Node2D = null
var loop: Array = []
var leg: int = 0
var look_t: float = 0.0
var look_base: float = 0.0
var look_dir: float = 0.0
var exposure: float = 0.0
var pick_t: float = 0.0
var pen = preload("res://InkBatch.gd").new()

func _ready():
	z_index = -1
	player = get_tree().get_first_node_in_group("player")
	var mid = Vector2(960, 540)
	if not state.has("caches"):
		var list: Array = []
		for i in CACHES:
			list.append({"pos": room.free_spot(mid + Vector2.from_angle(TAU * i / CACHES + 0.4) * 120.0, 40.0), "taken": false, "seed": randi() % 1000})
		state["caches"] = list
		state["spotted"] = false
	var r = room.interior_rect(170.0)
	var rx = min(560.0, r.size.x * 0.5 - 40.0)
	var ry = min(270.0, r.size.y * 0.5 - 20.0)
	for k in 6:
		loop.append(mid + Vector2(cos(TAU * k / 6.0) * rx, sin(TAU * k / 6.0) * ry))
	if state.spotted:
		return # it fought you, or still is: it is a plain animal now
	var who: String = HUNTERS.get(preload("res://data/Worlds.gd").era(floor_num), HUNTERS[3])
	room.spawn_enemy(room.free_spot(loop[0], 60.0), who, floor_num)
	hunter = room.active_enemies.back()
	room.active_enemies.erase(hunter) # not a fight unless it finds you
	hunter.make_elder()
	hunter.mood = "calm"
	hunter.set_physics_process(false)
	leg = 1
	look_dir = (loop[1] - loop[0]).angle()

func _physics_process(delta: float):
	time += delta
	_pick(delta)
	if hunter == null or not is_instance_valid(hunter) or hunter.dead or state.spotted:
		queue_redraw()
		return
	if hunter.mood != "calm" or hunter.health < hunter.max_health:
		_spotted() # you hit it
		return
	_walk(delta)
	_watch(delta)
	queue_redraw()

func _walk(delta: float):
	var at: Vector2 = hunter.position
	if look_t > 0.0:
		# Stopped, looking one way and the other
		look_t -= delta
		look_dir = look_base + sin((LOOK_TIME - look_t) / LOOK_TIME * TAU) * 1.0
		hunter.face_sprite(Vector2.from_angle(look_dir), delta, 6.0, hunter.idle_face_offset())
		if look_t <= 0.0:
			leg = (leg + 1) % loop.size()
		return
	var to: Vector2 = loop[leg] - at
	if to.length() < 14.0:
		look_t = LOOK_TIME if leg % 2 == 0 else LOOK_TIME * 0.5
		look_base = to.angle() if to.length() > 0.1 else look_dir
		return
	hunter.position = at + to.normalized() * min(to.length(), WALK * delta)
	look_dir = lerp_angle(look_dir, to.angle(), min(1.0, delta * 4.0))
	hunter.face_sprite(to, delta, 6.0, hunter.idle_face_offset())
	hunter.anim_timer += delta
	hunter.get_node("Sprite2D").frame = int(fmod(hunter.anim_timer * 6.0, 4.0))

# How far it sees you: less if you keep still or stealthy, never in the growth
func reach() -> float:
	var nm = player.notice_mult() if player and player.has_method("notice_mult") else 1.0
	return SIGHT * clamp(nm, 0.6, 1.0)

func in_sight(world: Vector2) -> bool:
	if player.get("cover_time") and player.cover_time > 0.0:
		return false
	var v = world - hunter.global_position
	return v.length() < reach() and absf(wrapf(v.angle() - look_dir, -PI, PI)) < HALF_ANGLE

func _watch(delta: float):
	if player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var d = player.global_position.distance_to(hunter.global_position)
	if d < 700.0:
		var m = get_tree().get_first_node_in_group("main")
		if m and m.has_method("note_behaviour"):
			m.note_behaviour("home_range", hunter.global_position)
	# Bumping into it gives you away too
	if in_sight(player.global_position) or d < hunter.get_node("CollisionShape2D").shape.radius + 30.0:
		exposure += delta
		if exposure >= SPOT_TIME:
			_spotted()
	else:
		exposure = max(0.0, exposure - delta * 0.5)

func _spotted():
	state.spotted = true
	exposure = 0.0
	if hunter == null or not is_instance_valid(hunter) or hunter.dead:
		return
	hunter.set_physics_process(true)
	if not room.active_enemies.has(hunter):
		room.active_enemies.append(hunter)
	room.room_data.waves_left = 0
	room.begin_fight()
	hunter.become_hostile()
	player.popup_text(player.global_position + Vector2(0, -80), "SPOTTED!", Color(1.0, 0.5, 0.35))
	SoundManager.play_sfx("boss_roar", 1.3, -6.0)
	queue_redraw()

# Rest on the remains of a kill to pick it over
func _pick(delta: float):
	if player == null or not is_instance_valid(player) or player.health <= 0:
		return
	var lp = player.global_position - room.global_position
	var near = null
	for c in state.caches:
		if not c.taken and c.pos.distance_to(lp) < 50.0:
			near = c
			break
	if near == null or player.velocity.length() > 60.0:
		pick_t = 0.0
		return
	pick_t += delta
	if pick_t < PICK_TIME:
		return
	pick_t = 0.0
	near.taken = true
	var orb_script = load("res://BiomassOrb.gd")
	for el in ["P", "Fe"]:
		var orb = orb_script.new()
		orb.value = 0.06
		orb.element = el
		orb.position = near.pos + Vector2.from_angle(randf() * TAU) * 18.0
		room.add_child(orb)
	SoundManager.play_sfx("atk_bite", 1.1, -8.0)
	var m = get_tree().get_first_node_in_group("main")
	if m and m.get("hud") and m.hud.has_method("note_journal"):
		m.hud.note_journal("A HUNTER'S RANGE", RANGE_FACT, "res://assets/fauna/inostrancevia_sheet.png")

func _draw():
	pen.begin(self)
	# The remains of its kills: bones and scraps, faint once picked over
	for c in state.caches:
		var a = 0.35 if c.taken else 0.9
		var rng = RandomNumberGenerator.new()
		rng.seed = c.seed
		pen.draw_circle(c.pos, 34.0, Color(0.45, 0.32, 0.2, 0.18 * a))
		for k in 6:
			var o: Vector2 = c.pos + Vector2(rng.randf_range(-22, 22), rng.randf_range(-16, 16))
			var dir = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8.0, 16.0)
			if k % 3 == 2:
				pen.draw_arc(o, 9.0, dir.angle(), dir.angle() + 2.2, 7, Color(INK, a), 2.0, true)
			else:
				pen.draw_line(o - dir, o + dir, Color(INK, a), 2.2, true)
				pen.draw_circle(o - dir, 2.6, Color(INK, a))
				pen.draw_circle(o + dir, 2.6, Color(INK, a))
	pen.flush()
	if hunter == null or not is_instance_valid(hunter) or hunter.dead or state.spotted:
		return
	# Its line of sight: a dashed wedge, darker the more it has seen of you
	var o = hunter.position
	var sight = reach()
	var alert = clamp(exposure / SPOT_TIME, 0.0, 1.0)
	var ink = Color(INK.lerp(Color(0.6, 0.15, 0.08), alert), 0.65 + 0.35 * alert)
	var fan := PackedVector2Array([o])
	for k in 13:
		fan.append(o + Vector2.from_angle(look_dir - HALF_ANGLE + 2.0 * HALF_ANGLE * k / 12.0) * sight)
	pen.draw_colored_polygon(fan, Color(0.5, 0.3, 0.16, 0.24 + 0.2 * alert))
	for side in [-1.0, 1.0]:
		var dir = Vector2.from_angle(look_dir + side * HALF_ANGLE)
		for k in 9:
			if k % 2 == 0:
				pen.draw_line(o + dir * (40.0 + sight * k / 9.0), o + dir * (40.0 + sight * (k + 1) / 9.0), ink, 2.6, true)
	for k in 12:
		if k % 2 == 0:
			var a0 = look_dir - HALF_ANGLE + 2.0 * HALF_ANGLE * k / 12.0
			pen.draw_arc(o, sight, a0, a0 + 2.0 * HALF_ANGLE / 12.0, 3, ink, 2.6, true)
	pen.flush()
