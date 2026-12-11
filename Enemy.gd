# Enemy.gd
extends CharacterBody2D

signal enemy_died
signal boss_health_changed(current, max_value, boss_title)

@export var enemy_type: String = "fly" # "fly" (chaser) or "pacer" (wanders and shoots); bosses are in bosses/

var max_health: float = 5.0
var health: float = 5.0
var speed: float = 160.0
var damage: int = 1

# AI State variables
var player: Node2D = null
var shoot_timer: float = 0.0
var wander_dir: Vector2 = Vector2.ZERO
var wander_timer: float = 0.0
var anim_timer: float = 0.0

# Boss specific states
var boss_state: String = "idle"
var boss_timer: float = 0.0
var boss_target_pos: Vector2 = Vector2.ZERO
var boss_title: String = "APEX ENTITY"
var boss_phase: int = 1  # Phase 2 triggers at 50% HP

# Hit flash & stun/knockback
var hit_flash_timer: float = 0.0
const HitFX = preload("res://HitFX.gd")
const Difficulty = preload("res://data/Difficulty.gd")
const FieldSketch = preload("res://rooms/FieldSketch.gd")
var knockback_velocity: Vector2 = Vector2.ZERO
var stun_timer: float = 0.0
# Weapon specials (Player.weapon_special): sting venom stacks, held by
# arms or a tongue, blinded by spit so it can't aim
var venom_stacks: int = 0
var grabbed_time: float = 0.0
var blind_timer: float = 0.0

# Era look for regular enemies (data/Fauna.gd)
var base_tint: Color = Color.WHITE
var base_scale: float = 1.0
var fauna_name: String = ""
var has_species_art: bool = false
# An extra era animal (Fauna.EXTRAS) chosen by name when spawned; drawn and
# animated in code by PlayerBody.gd, like the playable forms
var species_name: String = ""
const PlayerBody = preload("res://PlayerBody.gd")
const DRAWN_SCALE := 1.15 # drawn body units to world pixels, before the species scale
var body_art: Node2D = null
# Read by PlayerBody: lunges and charges stretch the body like a dash, rolling
# up tucks it in, and enemies grow no parts
var is_dashing: bool = false
var rooted_time: float = 0.0
var adaptations_taken: Dictionary = {}
var _was_striking: bool = false
var behavior: String = ""
var weave_phase: float = 0.0
var shoot_delay_mult: float = 1.0
# Lunge: "windup" (telegraph) then "dash" at the player
var lunge_state: String = ""
var lunge_timer: float = 0.0
var lunge_cooldown: float = 0.0
var lunge_dir: Vector2 = Vector2.ZERO

# Third-animal behaviours (see data/Fauna.gd)
const SPECIAL_STATS = {
	"tank": {"hp": 14.0, "hp_per_floor": 3.0, "speed": 62.0, "radius": 46.0, "worth": 3.0},
	"armoured": {"hp": 9.0, "hp_per_floor": 2.0, "speed": 90.0, "radius": 34.0, "worth": 2.0},
	"charger": {"hp": 7.0, "hp_per_floor": 1.5, "speed": 110.0, "radius": 24.0, "worth": 2.0},
	"swarm": {"hp": 2.5, "hp_per_floor": 0.5, "speed": 235.0, "radius": 17.0, "worth": 0.5},
	"burrower": {"hp": 8.0, "hp_per_floor": 2.0, "speed": 150.0, "radius": 28.0, "worth": 2.0},
	"colony": {"hp": 5.0, "hp_per_floor": 1.5, "speed": 0.0, "radius": 30.0, "worth": 0.5},
	"frond": {"hp": 4.0, "hp_per_floor": 1.5, "speed": 0.0, "radius": 24.0, "worth": 1.0},
	"skittish": {"hp": 3.0, "hp_per_floor": 0.8, "speed": 265.0, "radius": 20.0, "worth": 3.0},
	"enroll": {"hp": 10.0, "hp_per_floor": 2.0, "speed": 80.0, "radius": 34.0, "worth": 2.0},
	"snarer": {"hp": 6.0, "hp_per_floor": 1.5, "speed": 95.0, "radius": 24.0, "worth": 2.0},
	"orbiter": {"hp": 7.0, "hp_per_floor": 1.5, "speed": 210.0, "radius": 24.0, "worth": 2.0},
}
# Animals that never hurt on contact
const HARMLESS = ["colony", "skittish", "frond"]
const COLONY_CAP = 6
var facing: Vector2 = Vector2.DOWN # armoured: where its shielded front points
var charge_state: String = ""
var charge_timer: float = 0.0
var charge_cooldown: float = 0.0
var charge_dir: Vector2 = Vector2.ZERO
var flee_timer: float = 0.0
var burrow_state: String = "walk"
var burrow_timer: float = 0.0
var dust: CPUParticles2D = null
var floor_num: int = 1
var worth_override: float = -1.0 # special rooms (rooms/SpecialRoom.gd) set what a kill is worth
var elder: bool = false # a big old individual: tougher, circled in ink, eats well
var elder_ring: Node2D = null
var sprout_timer: float = 0.0 # colony: time to the next runner
var grow: float = 1.0 # colony: new sprouts grow in from small
var enroll_time: float = 0.0 # enroll: rolled up and untouchable
var enroll_cooldown: float = 0.0
# Inking (rooms/InkCloud.gd): coleoid cephalopods have an ink sac; hurt,
# they squirt a cloud and jet off, hidden while it hangs in the water
const INKERS = ["Syllipsimopodi"]
# Sweep feeding: Hibbertopterus and its Permian cousin Campylocephalus (both
# hibbertopterids) rake the mud as they forage (rooms/RakeMarks.gd)
const RAKERS = ["Hibbertopterus", "Campylocephalus"]
const RAKE_EVERY := 1.1
const RAKE_MISS := 0.15 # a morsel left behind in the scrape
var rake_t: float = 0.0
# Janassa crushes shellfish on the sea floor as it browses, leaving shell hash
const SHELL_CRUSHERS = ["Janassa"]
const CRUNCH_EVERY := 2.4
var crunch_t: float = 0.0
# Righting: a horseshoe crab turned on its back is helpless until it levers
# itself over with its tail spine, as Limulus still does on the beach. A blow
# from the side or behind can flip Lunataspis; upside down it takes more.
const FLIPPERS = ["Lunataspis"]
const FLIP_TIME := 1.9
const FLIP_CHANCE := 0.4
const FLIP_MULT := 1.5
var flipped: float = 0.0
var flip_cd: float = 0.0
# Territory: dragonflies hold a stretch of air and drive rivals off. Two
# calm griffinflies that meet spiral round each other, clashing, then part.
const TERRITORIAL = ["Meganeura"]
const CLASH_NEAR := 260.0
const CLASH_TIME := 1.8
var clash: float = 0.0
var clash_with: Node2D = null
var clash_cd: float = 4.0
# Brood care: some Waptia carry a clutch of eggs under the shell
const BROODERS = ["Waptia"]
const BROOD_CHANCE := 0.5
var brood: Node2D = null
var brood_rolled: bool = false
# Shelled cephalopods escape like squid: water squirted out of the funnel
# shoots them backwards, shell first, out of reach
const JETTERS = ["Orthoceras", "Goniatites", "Waagenoceras", "Plectronoceras"]
const JET_COOLDOWN := 4.0
var jet_cd: float = 0.0
# Captorhinus is the oldest animal known to drop its tail to escape: its
# tail bones have the same fracture planes as a living skink's. Grabbed or
# bitten, it leaves the tail wriggling behind and sprints off.
const AUTOTOMY = ["Captorhinus"]
# Playing dead: touched or cornered, many beetles drop, pull in their legs
# and lie still; a hunter that only strikes at moving prey loses interest.
const DEATH_FEIGNERS = ["Permocupes"]
const FEIGN_NEAR := 95.0
var dead_play: float = 0.0
var dead_play_cd: float = 0.0
# Herds: Lystrosaurus bonebeds in the Karoo hold many animals that died
# together, and big plant-eaters live in groups. Hurt one and the whole herd
# bolts the same way, away from you, and tramples whatever is in its path.
const HERDERS = ["Lystrosaurus", "Edaphosaurus"]
const HERD_RANGE := 520.0
const STAMPEDE_TIME := 2.4
const STAMPEDE_PACE := 1.9
const STAMPEDE_CD := 9.0
var stampede: float = 0.0
var stampede_dir: Vector2 = Vector2.RIGHT
var stampede_cd: float = 0.0
# Bites that carry venom: a centipede's fangs (its first legs), a scorpion's
# sting. They slow you for a moment, like Euchambersia's bite.
const VENOM_BITERS = ["Latzelia", "Pulmonoscorpius", "Euchambersia"]
var tail_dropped: bool = false
# Some seconds after a meal a hunter leaves a coprolite (rooms/Coprolite.gd)
var last_meal: String = ""
var dung_timer: float = 0.0
# Fish with a spiral valve in the gut (sharks, ratfish, lobe-fins, early
# ray-fins) leave screw-shaped droppings
const SPIRAL_GUTS = ["early_shark", "shark_line", "chimaera", "lobe_finned_shorewalker", "ray_finned_fish"]

func drop_coprolite():
	if get_parent() == null or last_meal == "":
		return
	var c = preload("res://rooms/Coprolite.gd").new()
	c.maker = fauna_name
	c.meal = last_meal
	if $Sprite2D.texture:
		c.pic = $Sprite2D.texture.resource_path
	c.spiral = body_art != null and body_art.form_id in SPIRAL_GUTS
	c.position = position - Vector2.RIGHT.rotated($Sprite2D.rotation - PI / 2) * ($CollisionShape2D.shape.radius + 8.0)
	c.rotation = randf() * TAU
	get_parent().add_child(c)
const INK_COOLDOWN := 5.0
var ink_cooldown: float = 0.0
var ink_hide: float = 0.0
var spray_state: String = "" # snarer: "windup" before a slime jet
# Shooters (pacer) stop, face you, swell and gather a droplet at the mouth
# before every shot, so the player can see it coming (SPIT_WIND seconds)
const SPIT_WIND := 0.6
var spit_wind: float = 0.0
var spit_mark: Node2D = null
var spray_timer: float = 0.0
var orbit_sign: float = 1.0 # orbiter: which way it circles
# frond (Charnia): rooted and harmless, sways and leans away from you.
# (The lash_* fields below are left from its old lash; nothing sets them now.)
const FROND_ROOT := Vector2(0, 50) # the holdfast, below the enemy's middle
const FROND_REACH := 170.0
const BURST_R := 80.0 # Diictodon bursting out of its burrow
const FROND_WINDUP := 0.6
const FROND_LASH := 0.22
var lash_state: String = ""
var lash_timer: float = 0.0
var lash_cooldown: float = 0.0
var lash_angle: float = 0.0
var lash_hit: bool = false

# Personality (data/Fauna.gd TEMPERS): animals mind their own business
# ("calm"), notice you ("alert", a "!" and a beat to react), then fight
# ("hostile"). Most lose interest again if you leave them alone.
var mood: String = "hostile"
var temper: String = ""
var idle_style: String = ""
var aggro_radius: float = 300.0
var calm_radius: float = -1.0
var notice_time: float = 0.4
var alert_timer: float = 0.0
var calm_timer: float = 0.0
var home_pos: Vector2 = Vector2.INF
var idle_timer: float = 0.0
var idle_moving: bool = false

# Preloads
var tear_scene = preload("res://Tear.tscn")
var fauna = preload("res://data/Fauna.gd")
var biomass_orb_script = preload("res://BiomassOrb.gd")

@onready var light = $PointLight2D

func _ready():
	add_to_group("enemies")
	player = get_tree().get_first_node_in_group("player")
	pick_random_wander()
	setup_hit_feedback()
	# No coloured glow around animals: the additive light washed their
	# colours out to white (kuro, 2026-11-26)
	if light:
		light.enabled = false

# ═══════════════════════════════════════════════════════════
# HIT FEEDBACK: white flash, a squash "punch", a little shove and a health bar
# ═══════════════════════════════════════════════════════════
# The sprite's shader turns it white and swells it for a moment on each hit.
# Done in the shader so it works on top of whatever scale and tint the
# behaviour code sets every frame.
const HIT_SHADER = """
shader_type canvas_item;
// Hit feedback (flash, punch) plus the motion layer (update_motion): the
// body is bent, rippled and stretched here so the 4-frame sheets move like
// living animals. Sheets face up: v = 0 is the head, v = 1 the tail.
uniform float flash = 0.0;
uniform float punch = 0.0;
uniform float frames = 4.0;
uniform float wave = 0.0;
uniform float waves = 1.0;
uniform float wphase = 0.0;
uniform float curve = 0.0;
uniform float flinch = 0.0;
uniform float pulse = 0.0;
uniform vec2 stretch = vec2(1.0);
void vertex() {
	VERTEX *= stretch * (1.0 + punch);
}
void fragment() {
	float fi = floor(UV.x * frames);
	vec2 l = vec2(UV.x * frames - fi, UV.y);
	float v = l.y;
	// Body wave: the head holds its line, the tail sweeps
	float env = 0.2 + 0.8 * smoothstep(0.1, 1.0, v);
	float off = wave * sin(v * waves * 6.2832 - wphase) * env;
	// Tail swings out on a turn; a hit bows the middle away from the blow
	off += curve * v * v;
	off += flinch * 4.0 * v * (1.0 - v);
	// Peristalsis / mantle squeeze: bulges travel head to tail
	float squeeze = 1.0 + pulse * sin(v * 11.0 - wphase * 2.0);
	l.x = 0.5 + (l.x - 0.5) / squeeze + off;
	float inside = step(0.0, l.x) * step(l.x, 1.0);
	vec2 uv = vec2((fi + clamp(l.x, 0.002, 0.998)) / frames, l.y);
	vec4 c = texture(TEXTURE, uv) * COLOR;
	c.a *= inside;
	COLOR = vec4(mix(c.rgb, vec3(1.0), flash), c.a);
}
"""
static var hit_shader: Shader
var hit_material: ShaderMaterial
var hit_fx_tween: Tween
var health_bar: Node2D
var shown_health: float = -1.0 # bar's trailing "chip" that drains after a hit
var bar_timer: float = 0.0

func setup_hit_feedback():
	if hit_shader == null:
		hit_shader = Shader.new()
		hit_shader.code = HIT_SHADER
	hit_material = ShaderMaterial.new()
	hit_material.shader = hit_shader
	$Sprite2D.material = hit_material
	health_bar = Node2D.new()
	health_bar.z_index = 4
	health_bar.visible = false
	health_bar.draw.connect(draw_health_bar)
	add_child(health_bar)

func hit_feedback(amount: float):
	if hit_material == null:
		return
	if hit_fx_tween and hit_fx_tween.is_valid():
		hit_fx_tween.kill()
	var strength = clamp(amount / max(1.0, max_health) * 2.5, 0.12, 0.3)
	hit_material.set_shader_parameter("flash", 0.85)
	hit_material.set_shader_parameter("punch", strength)
	if body_art:
		# The shader only reaches the sprite: flash the drawing by hand
		body_art.modulate = Color(2.2, 2.2, 2.2)
		create_tween().tween_property(body_art, "modulate", Color.WHITE, 0.14)
	_squash_v += 1.2 + strength * 4.0
	hit_fx_tween = create_tween().set_parallel(true)
	hit_fx_tween.tween_method(func(v): hit_material.set_shader_parameter("flash", v), 0.85, 0.0, 0.12)
	hit_fx_tween.tween_method(func(v): hit_material.set_shader_parameter("punch", v), strength, 0.0, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if shown_health < 0.0:
		shown_health = health + amount
	bar_timer = 1.6
	health_bar.visible = true

func update_health_bar(delta: float):
	if health_bar == null or not health_bar.visible:
		return
	bar_timer -= delta
	shown_health = move_toward(shown_health, health, delta * max_health * 1.5)
	health_bar.modulate.a = 1.0 if bar_timer > 0.0 else 0.55
	health_bar.visible = health > 0.0 and not is_burrowed()
	health_bar.queue_redraw()

func draw_health_bar():
	var w = clamp($CollisionShape2D.shape.radius * 1.7, 34.0, 90.0)
	var y = -$CollisionShape2D.shape.radius - 16.0
	var r = Rect2(-w / 2.0, y, w, 7.0)
	health_bar.draw_rect(r.grow(1.5), Color(0.03, 0.04, 0.08, 0.85))
	var chip = clamp(shown_health / max_health, 0.0, 1.0)
	var frac = clamp(health / max_health, 0.0, 1.0)
	health_bar.draw_rect(Rect2(r.position, Vector2(w * chip, r.size.y)), Color(1.0, 0.95, 0.85))
	var col = Color(0.35, 1.0, 0.45).lerp(Color(1.0, 0.3, 0.25), 1.0 - frac)
	health_bar.draw_rect(Rect2(r.position, Vector2(w * frac, r.size.y)), col)

# ═══════════════════════════════════════════════════════════
# MOTION LAYER: runs every rendered frame after the behaviour code and turns
# its velocity, turns and attack states into body motion (data/FaunaMotion.gd)
# ═══════════════════════════════════════════════════════════
const FaunaMotion = preload("res://data/FaunaMotion.gd")
var motion: Dictionary = FaunaMotion.DEFAULT
var gait_phase: float = 0.0     # radians; one turn = one 4-frame cycle
var _last_pos: Vector2 = Vector2.INF
var _last_rot: float = 0.0
var _speed_s: float = 0.0       # smoothed speed (px/s)
var _turn_s: float = 0.0        # smoothed turn rate (rad/s)
var _stretch_s: Vector2 = Vector2.ONE
var _flinch: float = 0.0        # sideways bow from a hit (spring)
var _flinch_v: float = 0.0
var _squash: float = 0.0        # along-body squash from a hit (spring)
var _squash_v: float = 0.0

func _process(delta: float):
	if dead or hit_material == null or delta <= 0.0:
		return
	update_motion(delta)

func update_motion(delta: float):
	var spr: Sprite2D = $Sprite2D
	var pos = global_position
	if _last_pos == Vector2.INF:
		_last_pos = pos
		_last_rot = spr.rotation
	var moved = pos.distance_to(_last_pos)
	var spd = moved / delta
	_last_pos = pos
	var k = 1.0 - exp(-delta * 10.0)
	var prev_speed = _speed_s
	_speed_s = lerp(_speed_s, spd, k)
	var accel = (_speed_s - prev_speed) / delta
	var turn = wrapf(spr.rotation - _last_rot, -PI, PI) / delta
	_last_rot = spr.rotation
	_turn_s = lerp(_turn_s, clamp(turn, -12.0, 12.0), 1.0 - exp(-delta * 8.0))

	var m = motion
	var style: String = m.style
	var run = clamp(_speed_s / max(1.0, speed), 0.0, 2.5)
	# Phase: tied to distance on the ground, plus a slow resting beat (gills,
	# breathing, the current). Fliers beat their wings at a fixed rate.
	var dphase = moved / m.stride * TAU + m.hz * TAU * delta * (1.0 - min(1.0, run) * 0.7)
	if style == "fly":
		dphase = m.hz * TAU * delta * (0.8 + 0.3 * run)
	elif style == "swim":
		dphase = (m.hz + 2.4 * run) * TAU * delta + moved / m.stride * TAU * 0.5
	elif style == "jet":
		dphase = m.hz * TAU * delta * (1.0 + 1.5 * run)
	gait_phase = fmod(gait_phase + dphase, TAU * 64.0)
	if not is_burrowed() and enemy_type not in ["colony", "frond"]:
		spr.frame = int(gait_phase / TAU * 4.0) % 4

	# Body wave: swimmers and sprawlers flex harder the faster they go
	var wave = m.wave
	match style:
		"swim": wave *= 0.45 + 0.75 * min(run, 1.6)
		"sprawl", "creep": wave *= 0.25 + 0.75 * min(run, 1.3)
		"rooted": wave *= 1.0
		_: wave *= 0.5 + 0.5 * min(run, 1.0)
	var pulse = m.get("pulse", 0.0)
	if style == "creep":
		pulse *= 0.3 + 0.7 * min(run, 1.0)
	var curve = clamp(-_turn_s * 0.012 * m.curve, -0.09, 0.09)

	# Stretch: lean into acceleration, settle on stopping; skittering bodies
	# shimmy side to side in time with their legs
	var along = 1.0 + clamp(accel * 0.00012, -0.08, 0.1)
	var across = 1.0 / sqrt(along)
	if style == "jet":
		# The mantle squeezes, the shell surges: a short stretch on each pulse
		var p = max(0.0, sin(gait_phase))
		along += 0.06 * p * p
		across -= 0.04 * p * p
	elif style == "fly":
		# Hovering: the body rises and falls with the wingbeat
		var bob = 1.0 + 0.035 * sin(gait_phase * 0.5)
		along *= bob
		across *= bob
	elif style == "creep":
		along += 0.03 * sin(gait_phase) * min(run, 1.0)
	# Anticipation and follow-through on attacks
	var crouch = attack_pose()
	along *= 1.0 + crouch
	across *= 1.0 - crouch * 0.6
	var want = Vector2(across, along)
	_stretch_s = _stretch_s.lerp(want, 1.0 - exp(-delta * 18.0))

	# Hit springs (stiff, a little bounce)
	_flinch_v += (-260.0 * _flinch - 16.0 * _flinch_v) * delta
	_flinch += _flinch_v * delta
	_squash_v += (-320.0 * _squash - 18.0 * _squash_v) * delta
	_squash += _squash_v * delta

	var stretch = _stretch_s * Vector2(1.0 + _squash * 0.6, 1.0 - _squash)
	if body_art:
		# Lunges and charges read as a dash; rolled up, the body tucks in;
		# the moment an attack goes off, claws snap and jaws gape
		var pose = attack_pose()
		is_dashing = pose > 0.1
		rooted_time = 1.0 if is_enrolled() else 0.0
		var striking = pose > 0.1
		if striking and not _was_striking:
			drawn_strike()
		_was_striking = striking
		# Snap at the player up close, as the contact hit lands
		if damage > 0 and mood == "hostile" and player and is_instance_valid(player) and body_art.atk > 0.7 \
				and global_position.distance_to(player.global_position) < $CollisionShape2D.shape.radius + 60.0:
			drawn_strike()
		body_art.scale = Vector2.ONE * DRAWN_SCALE * Vector2(1.0 + _squash * 0.3, 1.0 - _squash * 0.5)
	hit_material.set_shader_parameter("wave", wave)
	hit_material.set_shader_parameter("waves", m.get("waves", 1.0))
	hit_material.set_shader_parameter("wphase", gait_phase)
	hit_material.set_shader_parameter("curve", curve)
	hit_material.set_shader_parameter("flinch", clamp(_flinch, -0.12, 0.12))
	hit_material.set_shader_parameter("pulse", pulse)
	hit_material.set_shader_parameter("stretch", stretch)
	# Skitter shimmy: a tiny rotation on the sprite's offset, not its facing
	var shimmy = m.get("sway", 0.0) * sin(gait_phase * 2.0) * min(run, 1.0)
	if style == "sprawl":
		shimmy = m.get("sway", 0.0) * sin(gait_phase) * min(run, 1.0)
	spr.skew = shimmy

# Wind-ups gather (negative: shorter and wider), strikes reach (positive)
func attack_pose() -> float:
	var t = sin(anim_timer * 55.0) * 0.02 # a nervous tremble while coiled
	if lunge_state == "windup":
		return -0.16 + t
	if lunge_state == "dash":
		return 0.18
	if enemy_type in ["charger", "orbiter"]:
		if charge_state == "windup":
			return -0.14 + t
		if charge_state == "dash":
			return 0.16
	if spray_state == "windup":
		return -0.12 + t
	if spit_wind > 0.0:
		return -0.15 * (1.0 - spit_wind / SPIT_WIND) + t
	if burrow_state == "rise":
		return -0.1 + 0.12 * sin(anim_timer * 30.0)
	return 0.0

# A shove from a shot: the body bows away from it and the hit squashes it
func flinch_from(force: Vector2):
	if force.length_squared() < 1.0:
		return
	var local = force.rotated(-$Sprite2D.global_rotation).normalized()
	var amt = clamp(force.length() / 900.0, 0.25, 1.0)
	# Sideways blows bend the body; head-on blows squash it
	_flinch_v += local.x * 1.6 * amt
	_squash_v += abs(local.y) * 2.2 * amt

func setup_motion():
	motion = FaunaMotion.get_profile(fauna_name)
	gait_phase = randf() * TAU

# A small shove from an ordinary shot, without the stun a real knockback gives
func apply_hit_push(force: Vector2):
	if is_burrowed() or is_enrolled() or enemy_type in ["colony", "frond"]:
		return
	if enemy_type in ["tank", "armoured"]:
		force *= 0.3
	knockback_velocity = (knockback_velocity + force).limit_length(max(force.length(), 420.0))
	flinch_from(force)

func setup_enemy(floor_number: int):
	floor_num = floor_number
	# Each enemy needs its own shape, or a boss radius leaks into every enemy
	$CollisionShape2D.shape = $CollisionShape2D.shape.duplicate()
	if enemy_type == "fly":
		# Amoeba Swarmer
		max_health = 4.0 + floor_number * 1.5
		speed = 170.0 + randf_range(-15, 25)
		damage = 1
		$Sprite2D.texture = load("res://assets/enemy_fly_sheet.png")
		$Sprite2D.hframes = 4
		$CollisionShape2D.shape.radius = 26.0
		if light:
			light.color = Color(0.85, 0.2, 0.9)
			light.scale = Vector2(1.2, 1.2)
	elif enemy_type == "pacer":
		# Proto-Trilobite Crawler
		max_health = 7.0 + floor_number * 2.0
		speed = 105.0 + randf_range(-10, 10)
		damage = 1
		$Sprite2D.texture = load("res://assets/enemy_gusha_sheet.png")
		$Sprite2D.hframes = 4
		$CollisionShape2D.shape.radius = 34.0
		shoot_timer = randf_range(1.2, 2.2)
		if light:
			light.color = Color(0.0, 0.8, 0.9)
			light.scale = Vector2(1.4, 1.4)

	elif enemy_type in SPECIAL_STATS:
		# The era's third animal (data/Fauna.gd): its own behaviour below
		var st = SPECIAL_STATS[enemy_type]
		max_health = st.hp + floor_number * st.hp_per_floor
		speed = st.speed + randf_range(-10, 10)
		damage = 1
		$Sprite2D.texture = load("res://assets/enemy_gusha_sheet.png")
		$Sprite2D.hframes = 4
		$CollisionShape2D.shape.radius = st.radius
		charge_cooldown = randf_range(1.0, 2.0)
		burrow_timer = randf_range(1.2, 2.2)
		sprout_timer = randf_range(3.0, 5.0)
		spray_timer = randf_range(1.5, 2.5)
		orbit_sign = 1.0 if randf() < 0.5 else -1.0
		if enemy_type in HARMLESS:
			damage = 0
		if light:
			light.color = Color(0.9, 0.75, 0.4)
			light.scale = Vector2(1.3, 1.3)

	# Later eras: tougher and a little quicker (data/Difficulty.gd)
	max_health *= Difficulty.enemy_health_mult(floor_number)
	speed *= Difficulty.enemy_speed_mult(floor_number) * Difficulty.pace_for(floor_number)
	health = max_health

	if not is_boss():
		apply_fauna(floor_number)
	if enemy_type == "frond":
		setup_frond()
	if is_boss():
		call_deferred("emit_boss_health")

# Bosses live in bosses/ now; regular enemies never are one
func is_boss() -> bool:
	return false

# Many animals keep growing all their lives, so the odd one in a room is a
# big old individual. Promoted after setup: more health, bigger, a little
# slower, circled in ink like a specimen in a field notebook, and a feast.
const ELDER_HEALTH := 2.6
const ELDER_SIZE := 1.3

func make_elder():
	if elder or is_boss():
		return
	elder = true
	max_health *= ELDER_HEALTH
	health = max_health
	base_scale *= ELDER_SIZE
	$Sprite2D.scale = Vector2(base_scale, base_scale)
	$CollisionShape2D.shape.radius *= ELDER_SIZE
	speed *= 0.88
	damage = Difficulty.elder_damage(floor_num, damage)
	elder_ring = Node2D.new()
	elder_ring.draw.connect(draw_elder_ring)
	add_child(elder_ring)
	move_child(elder_ring, 0) # under the animal

var juvenile: bool = false
var young_of: Node2D = null # the grown one it trails
var young_offset: Vector2 = Vector2.ZERO
# A parent whose young was hurt comes for you, faster, for a few seconds
# (Heleosaurus, a Permian varanopid found curled around its young; Waptia
# carrying its eggs). Behaviour "parent_care".
const GUARD_TIME := 5.0
const GUARD_SPEED := 1.4
var guard_time: float = 0.0

# Its parent gone, a young one stops fighting and keeps away from you
func orphan_young():
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e != self and e.get("young_of") == self and not e.dead:
			e.young_of = null
			e.temper = "timid"
			e.mood = "calm"
			e.calm_timer = 0.0
			e.home_pos = e.global_position + (e.global_position - global_position).normalized() * 200.0
			e.show_mood("?", Color(0.85, 0.85, 0.7))

func guard_young():
	if dead or guard_time > 0.0:
		return
	guard_time = GUARD_TIME
	speed *= GUARD_SPEED
	become_hostile()
	show_mood("!!", Color(1.0, 0.3, 0.2))
	note_behaviour("parent_care")

func make_juvenile():
	if elder or juvenile or is_boss():
		return
	juvenile = true
	max_health *= 0.4
	health = max_health
	base_scale *= 0.62
	$Sprite2D.scale = Vector2(base_scale, base_scale)
	$CollisionShape2D.shape.radius *= 0.62
	speed *= 1.1
	worth_override = kill_worth() * 0.5

func draw_elder_ring():
	var r = $CollisionShape2D.shape.radius + 12.0
	var ink = Color(0.24, 0.15, 0.08, 0.75)
	# Two hand-drawn loops that don't quite meet, plus tick marks
	elder_ring.draw_arc(Vector2.ZERO, r, 0.25, TAU - 0.05, 40, ink, 3.0, true)
	elder_ring.draw_arc(Vector2(1.5, -1.0), r + 6.0, 0.9, TAU + 0.4, 40, Color(ink, 0.45), 1.6, true)
	for i in 8:
		var a = TAU * i / 8.0 + 0.2
		elder_ring.draw_line(Vector2.from_angle(a) * (r + 9.0), Vector2.from_angle(a) * (r + 15.0), Color(ink, 0.6), 2.0, true)

func apply_fauna(floor_number: int):
	var f = fauna.get_species(floor_number, species_name) if species_name != "" else {}
	if f.is_empty():
		f = fauna.get_fauna(floor_number, enemy_type)
	if f.is_empty():
		return
	fauna_name = f.name
	base_tint = f.tint
	# Species art from generate_fauna_art.py, when there is a sheet for it
	var sheet_path = fauna.sheet_path(f)
	if ResourceLoader.exists(sheet_path):
		$Sprite2D.texture = load(sheet_path)
		has_species_art = true
	if f.has("form") and PlayerBody.has_form(f.form):
		make_drawn(f.form)
	base_scale = f.scale
	speed *= f.speed
	$Sprite2D.modulate = base_tint
	$Sprite2D.scale = Vector2(base_scale, base_scale)
	$CollisionShape2D.shape.radius *= base_scale
	behavior = f.get("behavior", "")
	setup_motion()
	shoot_delay_mult = f.get("shoot_delay", 1.0) * Difficulty.enemy_fire_delay_mult(floor_number) / Difficulty.pace_for(floor_number)
	weave_phase = randf() * TAU
	lunge_cooldown = randf_range(1.0, 2.5)
	temper = f.get("temper", "")
	idle_style = f.get("idle", "graze")
	if temper != "" and enemy_type not in HARMLESS:
		var t = fauna.TEMPERS[temper]
		aggro_radius = t.aggro * randf_range(0.9, 1.1) * Difficulty.AGGRO_RADIUS_MULT
		calm_radius = t.calm
		notice_time = t.notice * Difficulty.NOTICE_TIME_MULT
		mood = "calm"
		spit_wind = 0.0
		idle_timer = randf_range(0.0, 2.0)

# Drawn animals: the playable form's drawing hangs under the (now invisible)
# sprite, so facing, tint, squash and the elder size all still apply to it.
# The sprite keeps the form's rendered sheet for the corpse and burst colour.
func make_drawn(form_id: String):
	body_art = PlayerBody.new()
	body_art.name = "Body"
	body_art.foe = true
	body_art.player = self
	body_art.set_form(form_id)
	# Sheets face up, drawings face +X
	body_art.rotation = -PI / 2
	body_art.scale = Vector2.ONE * DRAWN_SCALE
	$Sprite2D.add_child(body_art)
	$Sprite2D.self_modulate = Color(1, 1, 1, 0)
	# Sheet frames are 256 px holding a drawing at 2 px per unit
	$Sprite2D.set_meta("sheet_scale", DRAWN_SCALE * 0.5)

func drawn_strike():
	if body_art:
		body_art.on_attack()

# Ambush predators wind up, then dash at the player. Returns true while lunging.
func process_lunge(delta: float) -> bool:
	if lunge_state == "windup":
		lunge_timer -= delta
		$Sprite2D.modulate = base_tint.lerp(Color(2.0, 1.2, 1.2), 0.5 + 0.5 * sin(anim_timer * 40.0))
		if lunge_timer <= 0:
			lunge_state = "dash"
			lunge_timer = 0.35
		return true
	if lunge_state == "dash":
		lunge_timer -= delta
		velocity = lunge_dir * speed * 4.0
		face_sprite(lunge_dir, delta, 30.0)
		if move_and_slide() or lunge_timer <= 0:
			lunge_state = ""
			lunge_cooldown = randf_range(2.0, 3.2) * Difficulty.LUNGE_REST_MULT
			$Sprite2D.modulate = base_tint
		return true
	lunge_cooldown -= delta
	if lunge_cooldown <= 0 and global_position.distance_to(player.global_position) < 420.0:
		lunge_state = "windup"
		lunge_timer = 0.45
		SoundManager.play_sfx("enemy_lunge", randf_range(0.95, 1.1))
		lunge_dir = (Difficulty.lead_target(global_position, player, speed * 4.0, Difficulty.LUNGE_LEAD) - global_position).normalized()
		velocity = Vector2.ZERO
		return true
	return false

func emit_boss_health():
	boss_health_changed.emit(health, max_health, boss_title)

func pick_random_wander():
	var angles = [0, PI/2, PI, 3*PI/2, PI/4, 3*PI/4, 5*PI/4, 7*PI/4]
	var angle = angles.pick_random()
	wander_dir = Vector2.RIGHT.rotated(angle)
	wander_timer = randf_range(1.0, 2.0)

# ── Stop-and-go running ──
# Many-legged animals hunt the way living arthropods run: quick dashes and
# short freezes (intermittent locomotion, as in cockroaches and wolf spiders),
# not a steady glide. The average pace stays the animal's own speed.
const SKITTER_FORMS := ["early_arthropod", "chelicerate", "mandibulate", "arachnid", "myriapod",
	"millipede", "centipede", "spider", "scorpion", "hexapod", "beetle", "horseshoe_crab",
	"malacostracan", "decapod", "mantis_shrimp_line"]
const SKITTER_CYCLE := 0.75 # seconds per dash and freeze
const SKITTER_LOW := 0.3
const SKITTER_HIGH := 1.6
var _skitter := -1 # -1 unknown, 0 no, 1 yes

func skitter_mult() -> float:
	if _skitter < 0:
		var form = String(body_art.form_id) if body_art else ""
		_skitter = 1 if (motion.get("style", "") == "skitter" or form in SKITTER_FORMS) else 0
	if _skitter == 0 or mood != "hostile" or behavior == "burst" or enemy_type in ["charger", "frond", "colony", "burrower"]:
		return 1.0
	if lunge_state != "" or charge_state != "" or stun_timer > 0.0:
		return 1.0
	var s := sin(TAU * anim_timer / SKITTER_CYCLE + weave_phase * 3.0)
	return lerp(SKITTER_LOW, SKITTER_HIGH, smoothstep(-0.35, 0.15, s))

# Below 1 while cold (rooms/ColdDawn.gd): an ectotherm before the sun warms it
var chill: float = 1.0

func _physics_process(delta: float):
	var k := skitter_mult() * chill
	if k == 1.0:
		_physics_tick(delta)
		return
	speed *= k
	_physics_tick(delta * (0.5 + 0.5 * chill))
	speed /= k

func _physics_tick(delta: float):
	anim_timer += delta
	if not brood_rolled:
		brood_rolled = true
		if fauna_name in BROODERS and body_art and not juvenile and randf() < BROOD_CHANCE:
			brood = preload("res://rooms/BroodEggs.gd").new()
			body_art.add_child(brood)
		# Some trilobites have already got away from a predator once
		if fauna_name in SCAR_HEALERS and not juvenile and randf() < SCARRED_CHANCE:
			add_scar()
			notice_time *= 0.7 # once bitten
	if heal_wait > 0.0:
		heal_wait -= delta
		if heal_wait <= 0.0 and health > 0.0 and health < max_health and not dead:
			heal_scar()
	if scar_node and fmod(anim_timer, 1.0) < delta and player and is_instance_valid(player) \
			and player.global_position.distance_to(global_position) < SCAR_SEEN:
		note_behaviour("healed_bite")

	if hit_flash_timer > 0:
		hit_flash_timer -= delta
	else:
		$Sprite2D.modulate = base_tint * Color(1, 1, 1, 0.55) if (in_cover != null or lurk_settled) else base_tint # hidden in growth: faded
	update_health_bar(delta)
	if elder_ring:
		elder_ring.visible = not is_burrowed()
	if spit_mark and spit_mark.visible and spit_wind <= 0.0 and spray_state != "windup":
		spit_mark.visible = false

	if not player or not is_instance_valid(player):
		return
	if grabbed_time > 0:
		grabbed_time -= delta
	if blind_timer > 0:
		blind_timer -= delta
	if ink_cooldown > 0:
		ink_cooldown -= delta
	if ink_hide > 0:
		ink_hide -= delta
	if dung_timer > 0.0:
		dung_timer -= delta
		if dung_timer <= 0.0 and not dead:
			drop_coprolite()
	if guard_time > 0.0:
		guard_time -= delta
		if guard_time <= 0.0:
			speed /= GUARD_SPEED

	# Bio-Electric knockback and stun processing
	if knockback_velocity.length_squared() > 1.0:
		velocity = knockback_velocity
		move_and_slide()
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, delta * 2400.0)
		return

	if dead_play_cd > 0.0:
		dead_play_cd -= delta
	if dead_play > 0.0:
		dead_play -= delta
		velocity = Vector2.ZERO
		if dead_play <= 0.0:
			# Up again and off
			$Sprite2D.scale.y = absf($Sprite2D.scale.y)
			flee_timer = 1.6
		return
	if stampede_cd > 0.0:
		stampede_cd -= delta
	if jet_cd > 0.0:
		jet_cd -= delta
	if stampede > 0.0:
		process_stampede(delta)
		return
	if clash_cd > 0.0:
		clash_cd -= delta
	if clash > 0.0:
		process_clash(delta)
		return
	if flip_cd > 0.0:
		flip_cd -= delta
	if flipped > 0.0:
		flipped -= delta
		velocity = Vector2.ZERO
		# Legs paddling, the tail spine levering; the pale underside up
		$Sprite2D.rotation += sin(anim_timer * 14.0) * 0.8 * delta
		$Sprite2D.modulate = base_tint * Color(1.25, 1.2, 1.1)
		if flipped <= 0.0:
			$Sprite2D.scale.y = absf($Sprite2D.scale.y)
			flip_cd = 5.0
		return
	if fauna_name in DEATH_FEIGNERS and dead_play_cd <= 0.0 and not dead and health > 0 \
			and player.global_position.distance_to(global_position) < FEIGN_NEAR:
		play_dead()
		return
	if stun_timer > 0:
		stun_timer -= delta
		return

	if feed_timer > 0.0:
		process_feeding(delta)
		return

	if mood != "hostile":
		process_mood(delta)
		if fauna_name in RAKERS:
			rake(delta)
		elif fauna_name in SHELL_CRUSHERS:
			crunch_shells(delta)
		elif fauna_name in TERRITORIAL and clash_cd <= 0.0:
			seek_rival()
		return

	if fauna_name == "Opabinia" and process_nozzle(delta):
		return

	if enemy_type == "fly":
		var dir = (player.global_position - global_position).normalized()
		if behavior == "weave":
			# Swimmers and fliers approach in an S-curve instead of a straight line
			dir = dir.rotated(sin(anim_timer * 3.0 + weave_phase) * 0.9)
		elif behavior == "burst":
			# Short sprints with pauses between them
			dir *= 1.6 if fmod(anim_timer + weave_phase, 1.6) < 0.7 else 0.25
		velocity = dir * speed
		move_and_slide()

		var wob = 0.03 if body_art else 0.12 # drawn bodies animate themselves
		var sx = 1.0 + sin(anim_timer * 8.0) * wob
		var sy = 1.0 - sin(anim_timer * 8.0) * wob
		$Sprite2D.scale = Vector2(sx, sy) * base_scale
		$Sprite2D.frame = int(fmod(anim_timer * 6.0, 4.0))
		# Animal sprites face up; turn them toward where they swim
		if has_species_art and velocity.length_squared() > 1.0:
			$Sprite2D.rotation = lerp_angle($Sprite2D.rotation, velocity.angle() + PI/2, delta * 8.0)

	elif enemy_type == "pacer":
		wander_timer -= delta
		if wander_timer <= 0:
			pick_random_wander()

		if behavior == "lunge" and process_lunge(delta):
			check_contact_damage()
			return

		if spit_wind > 0.0:
			# Wind-up: plant, turn to the player, swell, then spit
			spit_wind -= delta
			velocity = Vector2.ZERO
			move_and_slide()
			if player:
				face_sprite(player.global_position - global_position, delta, 14.0)
			$Sprite2D.modulate = base_tint.lerp(Color(1.9, 1.5, 1.2), 0.35 + 0.35 * sin(anim_timer * 30.0))
			update_spit_mark(1.0 - spit_wind / SPIT_WIND, Color(0.35, 0.22, 0.1))
			if spit_wind <= 0.0:
				$Sprite2D.modulate = base_tint
				update_spit_mark(-1.0, Color.BLACK)
				if blind_timer <= 0:
					shoot_at_player()
				shoot_timer = randf_range(1.5, 2.5) * shoot_delay_mult
			return

		velocity = wander_dir * speed
		if move_and_slide():
			pick_random_wander()

		face_sprite(wander_dir, delta, 9.0)

		shoot_timer -= delta
		if shoot_timer <= 0 and blind_timer <= 0:
			start_spit_wind()

	elif enemy_type in SPECIAL_STATS:
		if enemy_type != "frond":
			$Sprite2D.frame = int(fmod(anim_timer * (9.0 if enemy_type == "swarm" else 5.0), 4.0))
		match enemy_type:
			"tank": process_tank(delta)
			"armoured": process_armoured(delta)
			"charger": process_charger(delta)
			"swarm": process_swarm(delta)
			"burrower": process_burrower(delta)
			"colony": process_colony(delta)
			"frond": process_frond(delta)
			"skittish": process_skittish(delta)
			"enroll": process_enroll(delta)
			"snarer": process_snarer(delta)
			"orbiter": process_orbiter(delta)

	check_contact_damage()
	try_snap()
	check_lose_interest(delta)

# ═══════════════════════════════════════════════════════════
# PERSONALITY: idling, noticing you, alarming kin, losing interest
# ═══════════════════════════════════════════════════════════
func process_mood(delta: float):
	if home_pos == Vector2.INF:
		home_pos = global_position
	var to_p = player.global_position - global_position
	var d = to_p.length()
	if mood == "alert":
		# Freeze, turn to look, a little startled hop, then go
		alert_timer -= delta
		velocity = Vector2.ZERO
		face_sprite(to_p, delta, 14.0, idle_face_offset())
		var hop = 1.0 + 0.18 * sin(clamp(1.0 - alert_timer / notice_time, 0.0, 1.0) * PI)
		$Sprite2D.scale = Vector2.ONE * base_scale * hop
		if alert_timer <= 0:
			become_hostile()
		return
	var reach = aggro_radius * player_notice() * hunt_focus() * dark_sight() * wind_sense()
	if process_display(delta, to_p, reach):
		return
	if d < reach:
		if in_dark_room() and fauna_name in DARK_SENSERS and temper != "timid":
			note_behaviour("dark_senses")
		if fauna_name in WIND_SENSERS and player.velocity.length() > 150.0:
			note_behaviour("wind_sense")
		if temper == "timid":
			# Backs off rather than fights, until it is hurt or cornered
			velocity = -to_p.normalized().rotated(sin(anim_timer * 4.0 + weave_phase) * 0.5) * speed * 0.75
			if fauna_name in FINLESS:
				velocity = steer_finless(velocity, delta)
			if move_and_slide() and d < reach * 0.45:
				notice()
			face_sprite(velocity, delta, 10.0, idle_face_offset())
			$Sprite2D.frame = int(fmod(anim_timer * 8.0, 4.0))
			return
		notice()
		return
	# Young ones keep close to their parent while all is calm
	if juvenile and is_instance_valid(young_of) and not young_of.dead:
		home_pos = young_of.global_position + young_offset
	if flee_hunter(delta) or process_hunt(delta) or process_steal(delta) or process_carrion(delta) or process_lurk(delta) or process_court(delta):
		return
	process_idle(delta, to_p)
	# Bumping into a calm animal is rude
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_collider() == player:
			notice()

# The first fish had no paired fins, only a tail: Sacabambaspis and
# Arandaspis could drive forward but steered badly, turning in wide arcs.
# Running from you they swing round slowly, so you can cut them off.
const FINLESS = ["Sacabambaspis", "Arandaspis"]
const FINLESS_TURN := 1.6 # radians a second
var finless_dir: Vector2 = Vector2.ZERO

func steer_finless(want: Vector2, delta: float) -> Vector2:
	if finless_dir == Vector2.ZERO:
		finless_dir = want.normalized() if want.length() > 0.1 else Vector2.RIGHT
	var diff = wrapf(want.angle() - finless_dir.angle(), -PI, PI)
	var turn = clamp(diff, -FINLESS_TURN * delta, FINLESS_TURN * delta)
	finless_dir = finless_dir.rotated(turn)
	if absf(diff) > 1.2:
		note_behaviour("finless")
	return finless_dir * want.length()

# Cockroaches feel the air move on the two cerci at the tail end: a rush of
# air sets them running before they see anything, a slow creep barely
# stirs it. Archimylacris, a Carboniferous roachoid, had them too.
const WIND_SENSERS = ["Archimylacris"]

func wind_sense() -> float:
	if fauna_name not in WIND_SENSERS or player == null or not is_instance_valid(player):
		return 1.0
	return lerp(0.35, 1.25, clamp(player.velocity.length() / 260.0, 0.0, 1.0))

# Threat display: a scorpion rears up with its claws open and tail over its
# back, a mantis shrimp spreads its folded strikers wide (the "meral
# spread"). A warning first, to save a fight that would cost both sides:
# step back and it settles; stay and it attacks.
const THREATENERS = ["Pulmonoscorpius", "Tyrannophontes"]
const DISPLAY_TIME := 1.8
const DISPLAY_REST := 5.0
var display_time: float = 0.0
var display_cd: float = 0.0

func process_display(delta: float, to_p: Vector2, reach: float) -> bool:
	if fauna_name not in THREATENERS or juvenile:
		return false
	var d = to_p.length()
	if display_time <= 0.0:
		if display_cd > 0.0:
			display_cd -= delta
			return false
		if d >= reach or lurk_settled:
			return false
		display_time = DISPLAY_TIME
		show_mood("!", Color(1.0, 0.7, 0.3))
		SoundManager.play_sfx("hit_glance", 0.6, -10.0)
		note_behaviour("threat_display")
	display_time -= delta
	velocity = Vector2.ZERO
	face_sprite(to_p, delta, 14.0, idle_face_offset())
	# Reared up and swaying, claws or strikers flashing open
	var rear = 1.0 + 0.16 * clamp((DISPLAY_TIME - display_time) * 4.0, 0.0, 1.0) + 0.04 * sin(anim_timer * 18.0)
	$Sprite2D.scale = Vector2.ONE * base_scale * rear
	if body_art and fmod(display_time, 0.55) < delta:
		drawn_strike()
	if display_time > 0.0:
		return true
	display_cd = DISPLAY_REST
	$Sprite2D.scale = Vector2.ONE * base_scale
	if d < reach * 0.85:
		become_hostile() # you were warned
	else: # you backed off, and so does it
		show_mood("~", Color(0.75, 0.85, 1.0))
	return false

# Courtship: a fossil pair of Falcatus from Bear Gulch, Montana, has the
# male holding the female's fin with the hooked spine on his head, and the
# brush-topped spine of Stethacanthus males was most likely a display. Two
# calm ones of these sharks pair up now and then and circle each other; while
# they court they pay you little heed, and the first blow lands hard.
const COURTERS = ["Falcatus", "Stethacanthus", "Echinochimaera"]
const COURT_TIME := 9.0
const COURT_REST := 20.0
var court_partner: Node2D = null
var court_time: float = 0.0
var court_cd: float = 4.0
var court_scan: float = 0.0

func end_court():
	var mate = court_partner
	court_partner = null
	court_time = 0.0
	court_cd = COURT_REST
	if is_instance_valid(mate) and mate.court_partner == self:
		mate.end_court()

func process_court(delta: float) -> bool:
	if fauna_name not in COURTERS or juvenile:
		return false
	if court_partner == null:
		if court_cd > 0.0:
			court_cd -= delta
			return false
		court_scan -= delta
		if court_scan > 0.0:
			return false
		court_scan = 1.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e == self or not is_instance_valid(e) or e.get("fauna_name") != fauna_name or e.dead or e.juvenile:
				continue
			if e.mood != "calm" or e.court_partner != null or e.global_position.distance_to(global_position) > 520.0:
				continue
			court_partner = e
			court_time = COURT_TIME
			e.court_partner = self
			e.court_time = COURT_TIME
			break
		if court_partner == null:
			return false
	if not is_instance_valid(court_partner) or court_partner.dead or court_partner.mood != "calm":
		end_court()
		return false
	court_time -= delta
	if court_time <= 0.0:
		end_court()
		return false
	# Circle each other round the point between them
	var centre = (global_position + court_partner.global_position) * 0.5
	var off = global_position - centre
	if off.length() < 1.0:
		off = Vector2.RIGHT.rotated(weave_phase)
	var target = centre + off.normalized().rotated(1.1) * 55.0
	velocity = (target - global_position).normalized() * min(speed * 0.55, (target - global_position).length() / max(delta, 0.001))
	move_and_slide()
	face_sprite(velocity if velocity.length() > 5.0 else court_partner.global_position - global_position, delta, 6.0, idle_face_offset())
	$Sprite2D.frame = int(fmod(anim_timer * 6.0, 4.0))
	note_behaviour("courtship")
	return true

# Hard-to-spot forms, holding still or hiding shrink how far animals notice
# you (Player.notice_mult)
# In a pitch-dark room (special "dark") eyes are little use: animals that
# hunt by sight notice you at half range. Those that live by other senses
# don't care: Cacops by its big eardrum, sharks by smell, the lateral line
# and the electric sense, scorpions and spiders by footfalls through the
# ground, centipedes and velvet worms by touch.
const DARK_SENSERS = ["Cacops", "Pulmonoscorpius", "Arthrolycosa", "Latzelia", "Helenodora",
	"Falcatus", "Stethacanthus", "Orthacanthus", "Xenacanthus", "Echinochimaera", "Coelacanthus"]
const DARK_SIGHT := 0.55
var _dark: int = -1

func in_dark_room() -> bool:
	if _dark < 0:
		var rd = get_parent().get("room_data") if get_parent() else null
		_dark = 1 if (rd != null and rd.get("special") == "dark") else 0
	return _dark == 1

func dark_sight() -> float:
	if fauna_name in DARK_SENSERS or not in_dark_room():
		return 1.0
	return DARK_SIGHT

func player_notice() -> float:
	return player.notice_mult() if player.has_method("notice_mult") else 1.0

# Ink or camouflage: it loses sight of you, unless it is mid-attack
func lose_track():
	if temper == "" or mood == "calm":
		return
	if charge_state != "" or lunge_state != "" or spray_state != "" or burrow_state != "walk":
		return
	mood = "calm"
	spit_wind = 0.0
	calm_timer = 0.0
	idle_timer = 0.0
	home_pos = global_position
	show_mood("?", Color(0.75, 0.85, 1.0))

func idle_face_offset() -> float:
	return -PI/2 if enemy_type == "charger" else PI/2

func notice(delay: float = 0.0):
	if mood != "calm":
		return
	if avoids_player() and health >= max_health:
		return
	mood = "alert"
	alert_timer = notice_time + delay
	if delay <= 0.0:
		show_mood("!", Color(1.0, 0.85, 0.3))
	alarm_kin()

func become_hostile():
	if mood == "hostile":
		return
	if mood == "calm":
		show_mood("!", Color(1.0, 0.45, 0.3))
		alarm_kin()
	if lurk_in != null:
		leave_lurk()
	mood = "hostile"
	calm_timer = 0.0
	end_court()
	$Sprite2D.scale = Vector2.ONE * base_scale
	$Sprite2D.modulate = base_tint
	# Ready to act, but not instantly: a fair beat after the "!"
	shoot_timer = randf_range(0.5, 0.9)
	lunge_cooldown = min(lunge_cooldown, randf_range(0.4, 0.8))
	charge_cooldown = min(charge_cooldown, randf_range(0.4, 0.8))
	spray_timer = min(spray_timer, randf_range(0.6, 1.0))

# Its own kind nearby takes the hint: herds stampede, schools turn, packs join
func alarm_kin():
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not is_instance_valid(e) or e.get("fauna_name") != fauna_name:
			continue
		if e.mood == "calm" and e.global_position.distance_to(global_position) < 380.0:
			e.notice(randf_range(0.15, 0.5))

# A "!" or "?" that pops up over the animal's head and rides along with it
func show_mood(text: String, col: Color):
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 52)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", 12)
	l.self_modulate = Color(1.6, 1.6, 1.6) # readable under the room's dark tint
	l.z_index = 20
	l.size = Vector2(60, 70)
	l.pivot_offset = Vector2(30, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(-30, -$CollisionShape2D.shape.radius - 78.0)
	l.scale = Vector2(0.2, 0.2)
	add_child(l)
	var tw = l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)

# Left alone long enough, most animals go back to what they were doing.
# Predators keep hunting; nothing gives up mid-charge or underground.
func check_lose_interest(delta: float):
	if calm_radius < 0.0 or temper == "" or mood != "hostile":
		return
	if charge_state != "" or lunge_state != "" or spray_state != "" or burrow_state != "walk" or enroll_time > 0:
		return
	if player.global_position.distance_to(global_position) > calm_radius:
		calm_timer += delta
		if calm_timer > 3.5:
			mood = "calm"
			spit_wind = 0.0
			calm_timer = 0.0
			idle_timer = 0.0
			home_pos = global_position
			show_mood("?", Color(0.75, 0.85, 1.0))
	else:
		calm_timer = 0.0

func provoke():
	if temper == "" or mood == "hostile":
		return
	become_hostile()

# What each animal does while it minds its own business
func process_idle(delta: float, to_p: Vector2):
	idle_timer -= delta
	var home = home_pos - global_position
	var dir = Vector2.ZERO
	var pace = 0.0
	var breathe = 1.0
	var style = idle_style
	if style == "stalk" and to_p.length() > 780.0 * player_notice():
		style = "patrol" # nothing to stalk yet
	match style:
		"graze", "forage":
			# Crawl a little, stop and feed; foragers skitter in quick short runs
			if idle_timer <= 0:
				idle_moving = not idle_moving
				if idle_style == "forage":
					idle_timer = randf_range(0.3, 0.6) if idle_moving else randf_range(0.4, 1.2)
				else:
					idle_timer = randf_range(1.0, 2.2) if idle_moving else randf_range(1.4, 3.0)
				if idle_moving:
					pick_idle_dir(home, 200.0)
			if idle_moving:
				dir = wander_dir
				pace = 0.7 if idle_style == "forage" else 0.3
			else:
				# Head down, feeding: a small nibbling wiggle
				$Sprite2D.rotation += sin(anim_timer * 9.0 + weave_phase) * 0.6 * delta
				breathe = 1.0 + 0.03 * sin(anim_timer * 9.0)
		"rest", "ambush", "dig":
			# Mostly still; now and then shuffles to a new spot
			if idle_timer <= 0:
				idle_moving = not idle_moving and randf() < 0.6
				idle_timer = randf_range(0.5, 0.9) if idle_moving else randf_range(3.0, 6.0)
				if idle_moving:
					pick_idle_dir(home, 140.0)
			if idle_moving:
				dir = wander_dir
				pace = 0.25
			breathe = 1.0 + 0.045 * sin(anim_timer * 1.6 + weave_phase)
			if idle_style == "ambush":
				# Lying low: darker and flatter until you come close
				$Sprite2D.modulate = base_tint * Color(0.62, 0.62, 0.7)
			elif idle_style == "dig" and not idle_moving:
				$Sprite2D.rotation += sin(anim_timer * 14.0) * 0.8 * delta
				if fmod(anim_timer + weave_phase, 1.3) < delta:
					kick_dust()
		"drift":
			# A slow, meandering swim around its patch
			dir = Vector2.RIGHT.rotated(anim_timer * 0.4 + weave_phase + sin(anim_timer * 0.9) * 1.2)
			if home.length() > 180.0:
				dir = (dir + home.normalized() * 1.5).normalized()
			pace = 0.28
			breathe = 1.0 + 0.04 * sin(anim_timer * 2.5)
		"patrol":
			# Loops around its patch, like a dragonfly hawking its stretch of bank
			var radial = -home.normalized() if home.length() > 1.0 else Vector2.RIGHT
			var r = home.length()
			var tangent = radial.rotated(PI / 2 * orbit_sign)
			dir = (tangent + -radial * clamp((r - 150.0) / 80.0, -1.0, 1.0)).normalized()
			pace = 0.45
		"school":
			# Stay with the shoal: drift together, keep a little space
			var centre = Vector2.ZERO
			var heading = Vector2.ZERO
			var push = Vector2.ZERO
			var n = 0
			for e in get_tree().get_nodes_in_group("enemies"):
				if e == self or not is_instance_valid(e) or e.get("fauna_name") != fauna_name:
					continue
				var off = e.global_position - global_position
				if off.length() < 340.0:
					centre += off
					heading += e.velocity
					n += 1
					if off.length() < 80.0:
						push -= off.normalized() * (80.0 - off.length()) / 80.0
			dir = Vector2.RIGHT.rotated(anim_timer * 0.3 + weave_phase)
			if n > 0:
				dir += (centre / n).normalized() * 0.6 + heading.normalized() * 0.8
			dir += push * 2.0
			if home.length() > 260.0:
				dir += home.normalized()
			dir = dir.normalized()
			pace = 0.35
		"stalk":
			# Has seen you: creeps closer, low and watchful
			dir = to_p.normalized().rotated(sin(anim_timer * 0.8 + weave_phase) * 0.5)
			pace = 0.3
			$Sprite2D.modulate = base_tint * Color(0.8, 0.8, 0.85)
			face_sprite(to_p, delta, 6.0, idle_face_offset())
	velocity = dir * speed * pace
	if pace > 0.0 and move_and_slide():
		pick_idle_dir(home, 0.0)
		idle_timer = min(idle_timer, 0.6)
	if pace > 0.0 and style != "stalk":
		face_sprite(velocity, delta, 5.0, idle_face_offset())
		if enemy_type == "armoured":
			facing = velocity.normalized()
	$Sprite2D.scale = Vector2.ONE * base_scale * breathe
	$Sprite2D.frame = int(fmod(anim_timer * (2.0 + 10.0 * pace), 4.0))

# A new idle heading, turning back toward home once it has strayed
func pick_idle_dir(home: Vector2, leash: float):
	pick_random_wander()
	if home.length() > leash:
		wander_dir = (home.normalized() + wander_dir * 0.5).normalized()

func kick_dust():
	var p = CPUParticles2D.new()
	p.position = global_position + Vector2(0, $CollisionShape2D.shape.radius * 0.5)
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 6
	p.lifetime = 0.5
	p.gravity = Vector2(0, 40)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 60.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.color = Color(0.75, 0.6, 0.4, 0.7)
	p.emitting = true
	get_parent().add_child(p)
	get_tree().create_timer(0.7).timeout.connect(p.queue_free)

# ═══════════════════════════════════════════════════════════
# THIRD ANIMALS: one new behaviour per era
# ═══════════════════════════════════════════════════════════
func face_sprite(dir: Vector2, delta: float, rate: float = 8.0, offset: float = PI/2):
	if dir.length_squared() > 0.01:
		$Sprite2D.rotation = lerp_angle($Sprite2D.rotation, dir.angle() + offset, min(1.0, delta * rate))

# Dickinsonia: drifts straight at you, too heavy to push around
func process_tank(delta: float):
	var dir = (player.global_position - global_position).normalized()
	velocity = dir * speed
	move_and_slide()
	face_sprite(dir, delta, 2.0)

# Wiwaxia: turns slowly to keep its scaly, spined front toward you
func process_armoured(delta: float):
	var to_p = (player.global_position - global_position).normalized()
	var turn = clamp(facing.angle_to(to_p), -1.3 * delta, 1.3 * delta)
	facing = facing.rotated(turn)
	velocity = facing * speed
	move_and_slide()
	face_sprite(facing, delta, 20.0)

func armour_blocks() -> bool:
	if enemy_type != "armoured" or not player or not is_instance_valid(player):
		return false
	if player.has_method("is_crusher") and player.is_crusher():
		return false
	return facing.dot((player.global_position - global_position).normalized()) > 0.45

# Orthoceras: lines up, then jets shell-first across the room until it hits
# something; a wall leaves it dazed
func process_charger(delta: float):
	var to_p = player.global_position - global_position
	match charge_state:
		"windup":
			charge_timer -= delta
			$Sprite2D.modulate = base_tint.lerp(Color(2.0, 1.4, 1.2), 0.5 + 0.5 * sin(anim_timer * 40.0))
			face_sprite(charge_dir, delta, 20.0, -PI/2) # shell points the way it will go
			if charge_timer <= 0:
				charge_state = "dash"
				charge_timer = 1.4
		"dash":
			charge_timer -= delta
			velocity = charge_dir * speed * 6.5
			var hit = move_and_slide()
			if hit or charge_timer <= 0:
				var hit_player = false
				for i in get_slide_collision_count():
					if get_slide_collision(i).get_collider() == player:
						hit_player = true
				charge_state = ""
				charge_cooldown = randf_range(1.6, 2.6)
				$Sprite2D.modulate = base_tint
				if hit and not hit_player:
					stun_timer = 1.4 # dazed against the wall: free hits
					var main = get_tree().get_first_node_in_group("main")
					if main: main.shake_camera(4.0)
		_:
			wander_timer -= delta
			if wander_timer <= 0:
				pick_random_wander()
			velocity = wander_dir * speed * 0.6
			if move_and_slide():
				pick_random_wander()
			face_sprite(velocity, delta, 6.0, -PI/2)
			charge_cooldown -= delta
			if charge_cooldown <= 0 and to_p.length() < 900.0:
				charge_state = "windup"
				charge_timer = 0.65
				SoundManager.play_sfx("enemy_lunge", 0.8)
				charge_dir = to_p.normalized()

# Archimylacris: a jittery pack; when one is hit the ones nearby scatter
func process_swarm(delta: float):
	var dir = (player.global_position - global_position).normalized()
	dir = dir.rotated(sin(anim_timer * 7.0 + weave_phase * 3.0) * 0.8)
	if flee_timer > 0:
		flee_timer -= delta
		dir = -dir
	velocity = dir * speed
	move_and_slide()
	face_sprite(velocity, delta, 14.0)

func scatter_swarm():
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("enemy_type") == "swarm" and e.global_position.distance_to(global_position) < 260.0:
			e.flee_timer = 0.55

# Diictodon: walks at you, digs in (can't be hit), tunnels close, then
# bursts out after a dust warning and bites everything nearby
func process_burrower(delta: float):
	burrow_timer -= delta
	match burrow_state:
		"walk":
			var dir = (player.global_position - global_position).normalized()
			velocity = dir * speed
			move_and_slide()
			face_sprite(dir, delta)
			if burrow_timer <= 0:
				burrow_state = "dig"
				burrow_timer = 0.45
		"dig":
			$Sprite2D.scale = Vector2.ONE * base_scale * max(0.1, burrow_timer / 0.45)
			if burrow_timer <= 0:
				burrow_state = "under"
				burrow_timer = 1.6
				set_burrowed(true)
		"under":
			var to_p = player.global_position - global_position
			if to_p.length() > 70.0:
				global_position += to_p.normalized() * speed * 1.7 * delta
			if burrow_timer <= 0 or to_p.length() <= 70.0:
				burrow_state = "rise"
				burrow_timer = 0.6
				# It tunnels through anything: surface on open floor, not in a rock
				var room = get_parent()
				if room and room.has_method("free_spot"):
					position = room.free_spot(position)
				if dust: dust.amount = 40
		"rise":
			if burrow_timer <= 0:
				burrow_state = "walk"
				burrow_timer = randf_range(1.6, 2.4)
				set_burrowed(false)
				$Sprite2D.scale = Vector2.ONE * base_scale
				SoundManager.play_sfx("explosion", 1.6, -8.0)
				# The burst is inked as a ring and hurts only inside it
				HitFX.burst_ring(get_parent(), global_position, BURST_R)
				if player.has_method("hit_by_circle") and player.hit_by_circle(global_position, BURST_R):
					player.take_damage(damage, killer_name())
				var main = get_tree().get_first_node_in_group("main")
				if main: main.shake_camera(5.0)

# ═══════════════════════════════════════════════════════════
# FOURTH ANIMALS: a second new behaviour per era
# ═══════════════════════════════════════════════════════════
# Fractofusus: rooted and harmless, but sends out runners that sprout new
# fronds nearby, so a colony left alone fills the room
func process_colony(delta: float):
	velocity = Vector2.ZERO
	grow = min(1.0, grow + delta / 1.5)
	var sway = 1.0 + 0.04 * sin(anim_timer * 2.0 + weave_phase)
	$Sprite2D.scale = Vector2.ONE * base_scale * (0.4 + 0.6 * grow) * sway
	$Sprite2D.rotation = weave_phase
	if grow < 1.0:
		return
	sprout_timer -= delta
	if sprout_timer <= 0:
		sprout_timer = randf_range(4.5, 6.5)
		spread_runner()

func spread_runner():
	var room = get_parent()
	if room == null or not room.has_method("spawn_enemy"):
		return
	var fronds = get_tree().get_nodes_in_group("enemies").filter(func(e): return is_instance_valid(e) and e.get("enemy_type") == "colony" and not e.dead)
	if fronds.size() >= COLONY_CAP:
		return
	for attempt in 8:
		var pos = position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(110.0, 170.0)
		if pos.x < 320.0 or pos.x > 1600.0 or pos.y < 260.0 or pos.y > 820.0:
			continue
		if room.to_global(pos).distance_to(player.global_position) < 130.0:
			continue
		var blocked = false
		for c in room.get_children():
			if (c is StaticBody2D or c is CharacterBody2D) and c.position.distance_to(pos) < 75.0:
				blocked = true
				break
		if blocked:
			continue
		# A pale runner thread reaches out first
		var runner = Line2D.new()
		runner.width = 3.0
		runner.default_color = Color(0.95, 0.85, 0.7, 0.8)
		runner.points = PackedVector2Array([position, pos])
		runner.z_index = -1
		room.add_child(runner)
		var tw = runner.create_tween()
		tw.tween_property(runner, "modulate:a", 0.0, 1.6)
		tw.tween_callback(runner.queue_free)
		room.spawn_enemy(pos, "colony", floor_num)
		var sprout = room.active_enemies.back()
		if is_instance_valid(sprout):
			sprout.grow = 0.2
			sprout.health = sprout.max_health * 0.6
			sprout.sprout_timer = randf_range(5.5, 7.5)
		return

# Charnia: a frond anchored on its holdfast. It sways in the current and
# bends aside when you swim past. Like the real animal it is harmless: no
# mouth, no sting, no lash (kuro, 2026-11-26: "make the leaf enemy not
# attack you"). It is still food if you graze it down.
func setup_frond():
	var spr: Sprite2D = $Sprite2D
	spr.frame = 0 if randf() < 0.5 else 1 # the two painted variants
	spr.flip_h = randf() < 0.5
	# Pivot at the holdfast: the sheet's footprint is 20 px below its middle
	spr.position = FROND_ROOT
	spr.offset = Vector2(0, -20)
	$CollisionShape2D.position = Vector2(0, 4)
	idle_timer = randf() * TAU # sway phase

func process_frond(delta: float):
	velocity = Vector2.ZERO
	var spr: Sprite2D = $Sprite2D
	var t = anim_timer + idle_timer
	var sway = 0.07 * sin(t * 1.3) + 0.025 * sin(t * 3.1 + 1.0)
	# Swimming close pushes the water and the frond leans away from you
	var to_p = player.global_position - (global_position + FROND_ROOT)
	if to_p.length() < FROND_REACH:
		var k = 1.0 - to_p.length() / FROND_REACH
		sway -= signf(to_p.x if absf(to_p.x) > 1.0 else 1.0) * 0.35 * k
	spr.rotation = lerp_angle(spr.rotation, sway, 1.0 - exp(-delta * 6.0))

# Marrella: harmless and quick; it flees, and slips sideways when cornered.
# Small prey keep together as a shoal (real anti-predator behaviour): many
# eyes spot you sooner, one bolting startles the rest in a ripple, a lunge
# close in makes the bunch burst apart (flash expansion), then they regroup.
# A straggler cut off from the rest is slow to notice you: easy pickings.
const SHOAL_RANGE := 260.0
const SHOAL_ALERT := 420.0
const STRAGGLER_ALERT := 300.0
const BALL_RING := 140.0
var shoal_mates: Array = []
var shoal_timer: float = 0.0
var startle_delay: float = -1.0 # counting down to a passed-on scare
var startled: float = 0.0 # still running from a scare it was told about
var was_fleeing: bool = false
var in_cover: Node2D = null # a growth patch it has dived into (Cover.gd)
var cover_cd: float = 0.0
var cover_goal: Node2D = null # the patch it is running for
var heartbeat_t: float = 0.0
var scavenge: Node2D = null # a carcass it is going to or picking at
var scav_scan: float = 0.0
var migrate_time: float = 0.0
var migrate_to: Vector2 = Vector2.INF # a migrating shoal's far side (Room.spawn_migration)
var mill_centre: Vector2 = Vector2.INF # a bait ball's middle: calm, it circles round it

func update_shoal(delta: float):
	shoal_timer -= delta
	if shoal_timer > 0.0:
		return
	shoal_timer = randf_range(0.22, 0.32)
	shoal_mates.clear()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not is_instance_valid(e) or e.get("enemy_type") != "skittish" or e.dead:
			continue
		if not e.is_physics_processing():
			continue
		if e.global_position.distance_squared_to(global_position) < SHOAL_RANGE * SHOAL_RANGE:
			shoal_mates.append(e)

# Swims off out of the room: fades away, no meal, no carcass
func leave_room():
	if dead:
		return
	dead = true
	remove_from_group("enemies")
	set_physics_process(false)
	var tw = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)

func is_straggler() -> bool:
	return shoal_mates.is_empty()

# Many eyes: each shoalmate nearby widens how far off you are spotted
func shoal_alert_radius() -> float:
	var r = STRAGGLER_ALERT if is_straggler() else SHOAL_ALERT * (1.0 + 0.07 * min(shoal_mates.size(), 5))
	# Head down in a meal: it hardly looks up
	if is_feeding_on_carcass():
		r *= CARRION_ALERT
	return r

# Scavenging: calm small prey go to a carcass nearby and pick at it
const CARRION_SEEK := 700.0
const CARRION_ALERT := 0.5
const CARRION_FAT := 1.2 # extra worth from a full meal

func is_feeding_on_carcass() -> bool:
	return scavenge != null and is_instance_valid(scavenge) and global_position.distance_to(scavenge.global_position) < scavenge.radius + 30.0

func process_scavenge(delta: float) -> bool:
	if mill_centre != Vector2.INF:
		return false
	if scavenge != null and (not is_instance_valid(scavenge) or not scavenge.alive()):
		scavenge = null
	if scavenge == null:
		scav_scan -= delta
		if scav_scan > 0.0:
			return false
		scav_scan = 0.5
		var best_d := CARRION_SEEK
		for c in get_tree().get_nodes_in_group("carcasses"):
			if is_instance_valid(c) and c.get_parent() == get_parent() and c.alive():
				var d = c.global_position.distance_to(global_position)
				if d < best_d:
					best_d = d
					scavenge = c
		if scavenge == null:
			return false
	var to_c = scavenge.global_position - global_position
	if is_feeding_on_carcass():
		# Head down, picking at it, shuffling round the edge
		scavenge.nibble(delta)
		if eaten_worth < 0.05:
			note_behaviour("scavenge")
		eaten_worth = min(CARRION_FAT, eaten_worth + delta * CARRION_FAT / 6.0)
		velocity = to_c.orthogonal().normalized() * speed * 0.06 + to_c.normalized() * speed * 0.03
		face_sprite(to_c, delta, 8.0)
		$Sprite2D.frame = int(fmod(anim_timer * 6.0, 4.0))
	else:
		velocity = (to_c.normalized() + shoal_steer(0.0) * 0.3).normalized() * speed * 0.45
		face_sprite(velocity, delta, 10.0)
	move_and_slide()
	return true

# The scare passes along the shoal, one neighbour after another
func start_stampede():
	if not player or not is_instance_valid(player):
		return
	var herd: Array = [self]
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and is_instance_valid(e) and not e.dead and e.get("fauna_name") == fauna_name \
				and e.stampede_cd <= 0.0 and e.global_position.distance_to(global_position) < HERD_RANGE:
			herd.append(e)
	if herd.size() < 2:
		return
	var centre := Vector2.ZERO
	for e in herd:
		centre += e.global_position
	centre /= herd.size()
	# All one way: away from you, as seen from the middle of the herd. One on
	# your far side runs straight at you.
	var dir: Vector2 = (centre - player.global_position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT.rotated(randf() * TAU)
	for e in herd:
		e.stampede = STAMPEDE_TIME * randf_range(0.9, 1.1)
		e.stampede_dir = dir.rotated(randf_range(-0.15, 0.15))
		e.stampede_cd = STAMPEDE_CD
		e.stun_timer = 0.0
		# Alarmed: once it has run, it knows you for a threat
		if e.mood != "hostile":
			e.become_hostile()
	note_behaviour("stampede")

func process_stampede(delta: float):
	stampede -= delta
	# Dust kicked up behind the running herd
	if fmod(anim_timer, 0.12) < delta:
		preload("res://rooms/SiltPuffs.gd").puff(global_position - stampede_dir * $CollisionShape2D.shape.radius, 1.6, -stampede_dir)
	velocity = stampede_dir * speed * STAMPEDE_PACE
	if move_and_slide():
		# Veer along a wall rather than pile into it
		var n = get_last_slide_collision().get_normal()
		stampede_dir = stampede_dir.bounce(n).normalized()
	face_sprite(stampede_dir, delta, 10.0)
	if player and is_instance_valid(player) and player.health > 0 and player.get("invincibility_time") <= 0.0 \
			and player.has_method("touched_by") and player.touched_by(self):
		player.popup_text(player.global_position, "TRAMPLED", Color(1.0, 0.6, 0.4))
		player.take_damage(1, killer_name())
		var main = get_tree().get_first_node_in_group("main")
		if main and main.has_method("shake_camera"):
			main.shake_camera(5.0)

# Trilobites that get away heal their bites (rooms/BiteScar.gd): left alone
# for HEAL_WAIT seconds, a hurt one grows back half of what it lost, and
# keeps the notch. Some start the room already scarred, and warier for it.
const SCAR_HEALERS = ["Olenoides", "Isotelus", "Phillipsia", "Ditomopyge", "Ampyx"]
const SCARRED_CHANCE := 0.3
const HEAL_WAIT := 6.0
const SCAR_SEEN := 300.0
var heal_wait: float = 0.0
var scar_node: Node2D = null

func add_scar():
	if scar_node:
		scar_node.add_scar()
		return
	scar_node = preload("res://rooms/BiteScar.gd").new()
	scar_node.edge = $CollisionShape2D.shape.radius * 0.95
	if body_art:
		scar_node.rotation = PI / 2
		scar_node.scale = Vector2.ONE / DRAWN_SCALE
		body_art.add_child(scar_node)
	else:
		scar_node.scale = Vector2.ONE / max(0.01, base_scale)
		$Sprite2D.add_child(scar_node)

func heal_scar():
	health = min(max_health, health + (max_health - health) * 0.5)
	add_scar()
	note_behaviour("healed_bite")
	if player and is_instance_valid(player) and player.global_position.distance_to(global_position) < 700.0:
		player.popup_text(global_position + Vector2(0, -50), "HEALED", Color(0.75, 0.9, 0.6))

func note_behaviour(id: String):
	var m = get_tree().get_first_node_in_group("main")
	if m and m.has_method("note_behaviour"):
		m.note_behaviour(id, global_position)

func pass_on_scare():
	for m in shoal_mates:
		if is_instance_valid(m) and not m.dead and m.startle_delay < 0.0 and m.startled <= 0.0 and not m.was_fleeing:
			m.startle_delay = randf_range(0.08, 0.16)

# Steering from shoalmates: keep a little apart, drift to the middle, swim
# the same way. Burst says how hard to spread out instead of drawing in.
func shoal_steer(burst: float) -> Vector2:
	if shoal_mates.is_empty():
		return Vector2.ZERO
	var centre := Vector2.ZERO
	var heading := Vector2.ZERO
	var apart := Vector2.ZERO
	var n := 0
	for m in shoal_mates:
		if not is_instance_valid(m) or m.dead:
			continue
		n += 1
		var off: Vector2 = global_position - m.global_position
		centre += m.global_position
		heading += m.velocity
		var d = max(off.length(), 1.0)
		if d < 70.0:
			apart += off / d * (70.0 - d) / 70.0
	if n == 0:
		return Vector2.ZERO
	centre /= n
	var to_centre = centre - global_position
	var pull = to_centre.normalized() * clamp(to_centre.length() / 160.0, 0.0, 1.0) if to_centre.length() > 1.0 else Vector2.ZERO
	var align = heading.normalized() if heading.length() > 1.0 else Vector2.ZERO
	return apart * 1.4 + align * 0.45 + pull * (0.5 - 1.6 * burst)

# Small prey run for the nearest growth and freeze in it, as cockroaches and
# little fish still do. Hidden, hunters can't catch it and aim assist skips
# it; walk into the patch (or close by it) and it bursts out again.
const COVER_SEEK := 340.0
const FLUSH_NEAR := 110.0

func seek_cover(away: Vector2) -> Node2D:
	if cover_cd > 0.0 or mill_centre != Vector2.INF or migrate_to != Vector2.INF:
		return null
	var best: Node2D = null
	var best_d := COVER_SEEK
	for c in get_tree().get_nodes_in_group("covers"):
		if not is_instance_valid(c) or c.get_parent() != get_parent():
			continue
		var to_c: Vector2 = c.global_position - global_position
		var d = to_c.length()
		# Never back past whatever it is running from
		if d < best_d and (d < 60.0 or to_c.normalized().dot(away.normalized()) > -0.15):
			if player and c.contains(player.global_position):
				continue
			best_d = d
			best = c
	return best

func hide_in(c: Node2D):
	in_cover = c
	velocity = Vector2.ZERO
	startled = 0.0
	if "push" in c:
		c.push = 1.0
	$Sprite2D.modulate = base_tint * Color(1, 1, 1, 0.55)
	note_behaviour("shell_shelter" if c.get("coiled") != null else "cover")

func flush_out(threat: Vector2):
	var c = in_cover
	in_cover = null
	cover_cd = 4.0
	$Sprite2D.modulate = base_tint
	if c and is_instance_valid(c) and "push" in c:
		c.push = 1.0
	startle_hop = 0.2
	flee_timer = 0.0
	SoundManager.play_sfx("dash", randf_range(1.5, 1.7), -9.0) # a rustle as it bolts
	velocity = (global_position - threat).normalized() * speed * 1.3
	pass_on_scare()

# Hidden in growth: still, until you come in after it
func process_in_cover(delta: float) -> bool:
	if in_cover == null:
		return false
	if not is_instance_valid(in_cover):
		in_cover = null
		$Sprite2D.modulate = base_tint
		return false
	var threat = player.global_position
	var h = chasing_hunter(300.0)
	if in_cover.contains(threat) or global_position.distance_to(threat) < FLUSH_NEAR:
		flush_out(threat)
		return false
	if h:
		hunt_target_lost_by(h)
	velocity = Vector2.ZERO
	flee_pace(delta, false)
	# Electroreception: a shark or chimaera feels the hidden heart beating
	if player.get("sense_kind") == "Electroreception" and global_position.distance_to(threat) < 600.0:
		heartbeat_t -= delta
		if heartbeat_t <= 0.0:
			heartbeat_t = 0.85
			HitFX.pop(get_parent(), global_position, Color(0.35, 0.55, 0.75, 0.8), 10.0, 46.0, 0.45)
			note_behaviour("electro")
	return true

# A hunter after it loses it in the growth
func hunt_target_lost_by(h: Node2D):
	if h.get("hunt_target") == self:
		h.hunt_target = null

# Shoal kin: a player who descends from the same group (a jawless fish
# among Arandaspis, a cephalopod among ammonoids, a millipede in a millipede
# march) looks like one more of the crowd. They don't flee, they swim along
# with you, and in the middle of them hunters find you harder to pick out:
# the selfish herd. Bite one and they know better for a while.
const KIN = {"Arandaspis": "jawless_fish", "Sacabambaspis": "jawless_fish",
	"Palaeoniscum": "ray_finned_fish", "Belantsea": "chimaera", "Janassa": "chimaera",
	"Syllipsimopodi": "coleoid", "Goniatites": "cephalopod", "Waagenoceras": "cephalopod",
	"Euphoberia": "millipede", "Permocupes": "beetle", "Lystrosaurus": "synapsid"}
const KIN_WARY := 8.0
const AMBUSH_MULT := 2.0
const KIN_JOIN := 420.0
var kin_wary: float = 0.0
static var _kin_cache: Dictionary = {}

func player_is_kin() -> bool:
	if kin_wary > 0.0 or not KIN.has(fauna_name) or player == null or not is_instance_valid(player):
		return false
	var form: String = String(player.get("current_character_id"))
	var key = form + ">" + fauna_name
	if not _kin_cache.has(key):
		_kin_cache[key] = preload("res://data/Reproduction.gd").ancestry(form).has(KIN[fauna_name])
	return _kin_cache[key]

func process_skittish(delta: float):
	update_shoal(delta)
	if fauna_name in SHELL_CRUSHERS and flee_timer <= 0.0 and not was_fleeing and startled <= 0.0:
		crunch_shells(delta)
	kin_wary = max(0.0, kin_wary - delta)
	var kin := player_is_kin()
	cover_cd = max(0.0, cover_cd - delta)
	if process_in_cover(delta):
		return
	# Already running for a patch of growth: it keeps going till it is in
	if cover_goal != null:
		if not is_instance_valid(cover_goal) or cover_cd > 0.0 or (player and cover_goal.contains(player.global_position)):
			cover_goal = null
		else:
			var to_c = cover_goal.global_position - global_position
			if to_c.length() < 60.0:
				var goal = cover_goal
				cover_goal = null
				hide_in(goal)
				return
			velocity = to_c.normalized() * speed * flee_pace(delta, true)
			move_and_slide()
			face_sprite(velocity, delta, 12.0)
			return
	var away = global_position - player.global_position
	if kin:
		# You're one of them: no running from you, and close by you're hidden
		# in the crowd
		if away.length() < 220.0 and shoal_mates.size() >= 2 and "shoal_time" in player:
			player.shoal_time = 0.2
			note_behaviour("kin")
		away = (away.normalized() if away.length() > 1.0 else Vector2.RIGHT) * 99999.0
	# An era giant in the room is the biggest worry of all
	for b in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(b) and not b.get("dead") and b.get_parent() == get_parent():
			var from_b = global_position - b.global_position
			if from_b.length() < 340.0 and from_b.length() < away.length():
				away = from_b
	var h = chasing_hunter(300.0)
	if h and flee_timer <= 0:
		# A hunter is closer to worry about than you
		var from_h = global_position - h.global_position
		if from_h.length() < away.length() or away.length() > 420.0:
			away = from_h
	if startle_delay >= 0.0:
		startle_delay -= delta
		if startle_delay < 0.0:
			startled = 1.1
			startle_hop = 0.2
	startled = max(0.0, startled - delta)
	startle_hop = max(0.0, startle_hop - delta)
	var alert: float = shoal_alert_radius()
	var fleeing: bool = away.length() < alert or startled > 0.0
	if fleeing and not was_fleeing:
		pass_on_scare()
		if away.length() > SHOAL_ALERT and startled <= 0.0 and shoal_mates.size() >= 3:
			note_behaviour("many_eyes")
	was_fleeing = fleeing
	if not fleeing:
		was_bursting = false
	if flee_timer > 0:
		flee_timer -= delta
		velocity = wander_dir * speed
	elif fleeing:
		# Close in, the bunch bursts outward; further off they run together
		var burst = clamp(1.0 - away.length() / 200.0, 0.0, 1.0)
		if burst > 0.5 and shoal_mates.size() >= 3:
			note_behaviour("flash")
			if not was_bursting:
				var mid = global_position
				for m in shoal_mates:
					if is_instance_valid(m):
						mid += m.global_position
				mid /= shoal_mates.size() + 1
				preload("res://rooms/BurstLines.gd").burst(get_parent(), mid, 60.0 + 12.0 * shoal_mates.size())
		was_bursting = burst > 0.5
		var dir = away.normalized().rotated(sin(anim_timer * 5.0 + weave_phase) * 0.6 * (1.0 - burst * 0.5))
		dir = (dir + shoal_steer(burst)).normalized()
		var c = seek_cover(away)
		if c:
			cover_goal = c
			dir = (c.global_position - global_position).normalized()
		velocity = dir * speed * flee_pace(delta, h != null) * (1.0 + 0.35 * burst)
	elif migrate_to != Vector2.INF:
		# On the move: on across the basin with the others, and away
		var to_m = migrate_to - global_position
		migrate_time += delta
		if to_m.length() < 90.0 or migrate_time > 70.0:
			leave_room()
			return
		velocity = (to_m.normalized() + shoal_steer(0.0) * 0.4).normalized() * speed * 0.5
		if absf(to_m.x) < 1400.0:
			note_behaviour("migration")
	elif process_scavenge(delta):
		return
	else:
		wander_timer -= delta
		if wander_timer <= 0:
			pick_random_wander()
		if mill_centre != Vector2.INF:
			# Milling: round and round the ball's middle, all one way
			var off = global_position - mill_centre
			var r = max(off.length(), 1.0)
			var tangent = off.orthogonal() / r * -1.0
			var radial = -off / r * clamp((r - BALL_RING) / 90.0, -1.0, 1.0)
			var mill_dir = (tangent + radial * 0.8 + shoal_steer(0.0) * 0.35).normalized()
			velocity = mill_dir * speed * 0.55
		elif kin and global_position.distance_to(player.global_position) < KIN_JOIN:
			# Swimming along with you, keeping a little room
			var to_pl = player.global_position - global_position
			var keep = to_pl.normalized() * (1.0 if to_pl.length() > 110.0 else -0.6)
			var calm_dir = keep * 0.7 + player.velocity.normalized() * 0.5 + shoal_steer(0.0) * 0.5
			velocity = calm_dir.limit_length(1.0) * min(speed, max(player.velocity.length(), speed * 0.3))
		else:
			var calm_dir = wander_dir * 0.3 + shoal_steer(0.0) * 0.6
			velocity = calm_dir.limit_length(1.0) * speed * 0.3 if shoal_mates.size() > 0 else wander_dir * speed * 0.3
	if move_and_slide() and get_last_slide_collision():
		var n = get_last_slide_collision().get_normal()
		wander_dir = n.rotated(PI / 2 * (1.0 if randf() < 0.5 else -1.0)).lerp(n, 0.3).normalized()
		flee_timer = 0.45
	face_sprite(velocity, delta, 12.0)
	# A told-of scare shows as a quick startled jump before it's off
	if startle_hop > 0.0:
		$Sprite2D.scale = Vector2.ONE * base_scale * (1.0 + 0.25 * sin(startle_hop / 0.2 * PI))
		if startle_hop <= delta:
			$Sprite2D.scale = Vector2.ONE * base_scale

var startle_hop: float = 0.0
var was_bursting: bool = false

# Isotelus: plods toward you; a hit makes it roll up into an armoured ball
func process_enroll(delta: float):
	if enroll_time > 0:
		enroll_time -= delta
		velocity = Vector2.ZERO
		$Sprite2D.scale = $Sprite2D.scale.lerp(Vector2(0.8, 0.6) * base_scale, min(1.0, delta * 18.0))
		$Sprite2D.modulate = base_tint * Color(0.72, 0.72, 0.85)
		if enroll_time <= 0:
			enroll_cooldown = 2.6
		return
	enroll_cooldown -= delta
	$Sprite2D.scale = $Sprite2D.scale.lerp(Vector2.ONE * base_scale, min(1.0, delta * 10.0))
	var dir = (player.global_position - global_position).normalized()
	velocity = dir * speed
	move_and_slide()
	face_sprite(dir, delta, 3.0)

func is_enrolled() -> bool:
	return enemy_type == "enroll" and enroll_time > 0

# Helenodora: keeps its distance, then squirts a fan of sticky slime
func process_snarer(delta: float):
	var to_p = player.global_position - global_position
	var d = to_p.length()
	if spray_state == "windup":
		spray_timer -= delta
		$Sprite2D.modulate = base_tint.lerp(Color(1.4, 2.0, 1.4), 0.5 + 0.5 * sin(anim_timer * 40.0))
		face_sprite(to_p, delta, 12.0)
		update_spit_mark(1.0 - spray_timer / 0.5, Color(0.25, 0.4, 0.15))
		if spray_timer <= 0:
			update_spit_mark(-1.0, Color.BLACK)
			spray_slime(to_p.normalized())
			spray_state = ""
			spray_timer = randf_range(2.6, 3.4)
		return
	var dir: Vector2
	if d > 330.0:
		dir = to_p.normalized()
	elif d < 220.0:
		dir = -to_p.normalized()
	else:
		dir = to_p.normalized().rotated(PI / 2) * (0.4 if sin(anim_timer * 0.7 + weave_phase) > 0 else -0.4)
	velocity = dir * speed
	move_and_slide()
	face_sprite(to_p if d < 330.0 else dir, delta, 6.0)
	spray_timer -= delta
	if spray_timer <= 0 and d < 440.0 and blind_timer <= 0:
		spray_state = "windup"
		spray_timer = 0.5

func spray_slime(dir: Vector2):
	SoundManager.play_sfx("atk_slime", 0.75, -2.0)
	for i in 5:
		var tear = tear_scene.instantiate()
		tear.position = global_position + dir * 26.0
		tear.direction = dir.rotated(deg_to_rad(-16.0 + i * 8.0 + randf_range(-2.0, 2.0)))
		tear.is_enemy_tear = true
		tear.shooter_name = killer_name()
		tear.is_snare = true
		tear.damage = 0
		tear.speed = randf_range(380.0, 440.0)
		tear.lifetime = 0.75
		get_parent().add_child(tear)

# Euchambersia: circles you, then darts in for a venomous bite
func process_orbiter(delta: float):
	var to_p = player.global_position - global_position
	var d = to_p.length()
	match charge_state:
		"windup":
			charge_timer -= delta
			$Sprite2D.modulate = base_tint.lerp(Color(2.0, 1.3, 1.3), 0.5 + 0.5 * sin(anim_timer * 40.0))
			face_sprite(to_p, delta, 20.0)
			if charge_timer <= 0:
				charge_state = "dash"
				charge_timer = 0.32
				charge_dir = to_p.normalized()
		"dash":
			charge_timer -= delta
			velocity = charge_dir * speed * 3.6
			var hit = move_and_slide()
			for i in get_slide_collision_count():
				if get_slide_collision(i).get_collider() == player:
					player.apply_slow(1.6, 0.6, "VENOM")
			if hit or charge_timer <= 0:
				charge_state = ""
				charge_cooldown = randf_range(2.2, 3.2)
				$Sprite2D.modulate = base_tint
				if randf() < 0.5:
					orbit_sign = -orbit_sign
		_:
			var radial = to_p.normalized() * clamp((d - 250.0) / 120.0, -1.0, 1.0)
			var tangent = to_p.normalized().rotated(PI / 2 * orbit_sign)
			velocity = (tangent + radial).normalized() * speed
			if move_and_slide():
				orbit_sign = -orbit_sign
			face_sprite(velocity, delta, 10.0)
			charge_cooldown -= delta
			if charge_cooldown <= 0 and d < 480.0:
				charge_state = "windup"
				charge_timer = 0.35
				SoundManager.play_sfx("enemy_lunge", 1.25)

func set_burrowed(on: bool):
	$Sprite2D.visible = not on
	if light: light.visible = not on
	# Off the physics layers while underground: shots and bodies pass over
	if on:
		set_meta("layer", collision_layer)
		collision_layer = 0
		collision_mask = 0
	else:
		collision_layer = get_meta("layer", 2)
		collision_mask = 1 | 4
	if on and dust == null:
		dust = CPUParticles2D.new()
		dust.amount = 16
		dust.lifetime = 0.6
		dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		dust.emission_sphere_radius = 26.0
		dust.gravity = Vector2.ZERO
		dust.initial_velocity_min = 10.0
		dust.initial_velocity_max = 50.0
		dust.scale_amount_min = 4.0
		dust.scale_amount_max = 9.0
		dust.color = Color(0.75, 0.6, 0.4, 0.8)
		add_child(dust)
	if dust:
		dust.amount = 16
		dust.emitting = on

# How the game over screen names this animal: "Anomalocaris", "an elder Opabinia"
func killer_name() -> String:
	if is_boss():
		return boss_title.split(" —")[0].split(" ")[0].capitalize()
	if fauna_name == "":
		return ""
	return ("an elder " if elder else "") + fauna_name

# Soft, shelled or bony: what hits and kills sound like (Fauna.BODIES)
func body_material() -> String:
	return fauna.body_of(fauna_name)

func is_burrowed() -> bool:
	return burrow_state in ["under", "rise"]

# Body contact hurts only where the drawings touch (ArtShape.gd), not where
# the collision circles bump: kuro (2026-11-25) "make all the damages
# accurate". A painted animal also hurts when its art overlaps yours while
# the circles are still apart (long tails, spread legs).
func check_contact_damage():
	if damage <= 0 or dead or not player or boss_state == "jump" or boss_state == "dash" or is_burrowed():
		return
	if player.get("invincibility_time") > 0.0 or not player.has_method("touched_by"):
		return
	if player.get("latch_on") == self:
		return # a lamprey on its flank, out of reach of its jaws
	if player.touched_by(self):
		# Venom first: the hit's own invincibility would shrug off the slow
		if fauna_name in VENOM_BITERS and player.has_method("apply_slow"):
			player.apply_slow(1.4, 0.65, "VENOM")
			note_behaviour("venom")
		player.take_damage(damage, killer_name())
		taste_player()
		slime_attacker()

# Warning colours (aposematism): bite a millipede, a nudibranch or a sea
# hare and you get a mouthful of poison. The animal spits it out, reels,
# and its whole kind remembers for the rest of the run: they leave you
# alone unless you hurt them first.
func taste_player():
	if dead or is_boss() or fauna_name == "" or not player.has_method("is_distasteful") or not player.is_distasteful():
		return
	player.avoided_by[fauna_name] = true
	apply_stun(1.2)
	mood = "calm"
	calm_timer = 0.0
	idle_timer = 0.0
	home_pos = global_position + (global_position - player.global_position).normalized() * 160.0
	show_mood("✗", Color(0.7, 0.9, 0.4))
	player.popup_text(global_position, "SPAT OUT", Color(0.75, 0.95, 0.45))
	# It shakes its head and spits: a few drops of foul ink fly off
	var spr: Sprite2D = $Sprite2D
	var r0 = spr.rotation
	var tw = create_tween()
	for k in 3:
		tw.tween_property(spr, "rotation", r0 + 0.35, 0.06)
		tw.tween_property(spr, "rotation", r0 - 0.35, 0.06)
	tw.tween_property(spr, "rotation", r0, 0.06)
	if get_parent():
		var away = (global_position - player.global_position).normalized()
		for k in 4:
			var at = global_position - away * $CollisionShape2D.shape.radius * 0.8 + away.orthogonal() * randf_range(-14.0, 14.0)
			HitFX.pop(get_parent(), at, Color(0.45, 0.5, 0.2), 5.0, 40.0, 0.35)
	note_behaviour("aposematism")
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e != self and e.get("fauna_name") == fauna_name and e.get("mood") == "hostile" and e.health >= e.max_health and e.has_method("lose_track"):
			e.lose_track()

# Hagfish slime: seconds after a bite the hunter's mouth and gills are
# clogged with slime, and it reels off gagging. Anything else close by gets
# a faceful too. Not remembered like a warning taste: it may try again.
func slime_attacker():
	if dead or is_boss() or not player.has_method("is_slimer") or not player.is_slimer() or player.slime_cd > 0.0:
		return
	player.slime_cd = player.SLIME_COOLDOWN
	player.popup_text(global_position, "SLIMED", Color(0.8, 0.95, 0.85))
	var at = player.global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("dead") or (e.has_method("is_boss") and e.is_boss()) or e.get_parent() != get_parent():
			continue
		if e != self and e.global_position.distance_to(at) > 130.0:
			continue
		e.apply_stun(2.0)
		e.knockback_velocity = (e.global_position - at).normalized() * 420.0
		e.show_mood("~", Color(0.8, 0.95, 0.85))
	if get_parent():
		for k in 7:
			HitFX.pop(get_parent(), at + Vector2.from_angle(TAU * k / 7.0) * randf_range(20.0, 60.0), Color(0.85, 0.92, 0.88, 0.85), 10.0, 54.0, 0.6)
	note_behaviour("slime")

func avoids_player() -> bool:
	return player != null and is_instance_valid(player) and player.get("avoided_by") != null and player.avoided_by.has(fauna_name)

# ── Where this animal is drawn (ArtShape.gd) ──
const ArtShape = preload("res://ArtShape.gd")

func _drawn_hits() -> bool:
	return body_art != null and body_art.visible and not body_art.hits.is_empty()

# Callable(p) -> world distance from p to the drawing, for this pose
func art_gapper() -> Callable:
	var f := Engine.get_physics_frames()
	if f != _gapper_frame:
		_gapper_frame = f
		if _drawn_hits():
			# Many strokes: test against a bucketed set of sample circles
			_gapper = ArtShape.samples_gapper(ArtShape.dedupe(ArtShape.pieces_samples(ArtShape.body_pieces(body_art.hits), body_art.get_global_transform(), 4.0)))
		else:
			_gapper = ArtShape.sprite_gapper($Sprite2D)
	return _gapper
var _gapper_frame := -1
var _gapper := Callable()


func art_centre() -> Vector2:
	if _drawn_hits():
		return global_position
	return ArtShape.sprite_centre($Sprite2D)

# Furthest drawn point from art_centre()
func art_reach() -> float:
	if _drawn_hits():
		return ArtShape.pieces_reach(ArtShape.body_pieces(body_art.hits), body_art.get_global_transform(), global_position)
	return ArtShape.sprite_radius($Sprite2D)

func start_spit_wind():
	spit_wind = SPIT_WIND
	# A soft wet intake: quieter than the spit itself
	SoundManager.play_sfx("enemy_lunge", 1.6, -8.0)

# The wind-up mark: an ink droplet swelling at the mouth (toward the player)
# with a ring closing in on it. k is 0..1 through the wind-up; k < 0 hides it.
func update_spit_mark(k: float, col: Color):
	if k < 0.0:
		if spit_mark:
			spit_mark.visible = false
		return
	if spit_mark == null:
		spit_mark = Node2D.new()
		spit_mark.z_index = 2
		add_child(spit_mark)
		spit_mark.draw.connect(_draw_spit_mark.bind(spit_mark))
	spit_mark.visible = true
	var aim = Vector2.UP
	if player and is_instance_valid(player):
		aim = (player.global_position - global_position).normalized()
	spit_mark.position = aim * ($CollisionShape2D.shape.radius + 10.0)
	spit_mark.set_meta("k", clamp(k, 0.0, 1.0))
	spit_mark.set_meta("col", col)
	spit_mark.queue_redraw()

func _draw_spit_mark(m: Node2D):
	var k: float = m.get_meta("k", 0.0)
	var col: Color = m.get_meta("col", Color.BLACK)
	var paper = Color(0.96, 0.92, 0.8, 0.9)
	var r = 4.0 + 9.0 * k
	m.draw_circle(Vector2.ZERO, r + 2.0, paper)
	m.draw_circle(Vector2.ZERO, r, col)
	# A ring tightening onto the droplet: when it closes, the shot comes
	var ring = r + 5.0 + 34.0 * (1.0 - k)
	m.draw_arc(Vector2.ZERO, ring, 0.0, TAU, 28, Color(col, 0.35 + 0.6 * k), 3.0, true)

func shoot_at_player():
	if not player:
		return
	var dir = (Difficulty.lead_target(global_position, player, 460.0, Difficulty.SHOT_LEAD) - global_position).normalized()
	drawn_strike()
	var tear = tear_scene.instantiate()
	tear.position = global_position
	tear.direction = dir
	tear.is_enemy_tear = true
	tear.shooter_name = killer_name()
	tear.damage = 1
	tear.speed = 460.0
	get_parent().add_child(tear)
	
	SoundManager.play_sfx("enemy_spit", randf_range(0.9, 1.1))  # Duller than the player's shots

func fire_radial_tears(num_tears: int = 12):
	for i in range(num_tears):
		var angle = (i * 2 * PI) / num_tears
		var dir = Vector2.RIGHT.rotated(angle)
		var tear = tear_scene.instantiate()
		tear.position = global_position
		tear.direction = dir
		tear.is_enemy_tear = true
		tear.shooter_name = killer_name()
		tear.damage = damage
		tear.speed = 400.0 + (num_tears * 4.0)
		get_parent().add_child(tear)

func fire_spinning_fan(num_tears: int = 12, spd: float = 320.0):
	# Rotating fan with slight angular offset per fire (creates spiral over time)
	var base_angle = anim_timer * 1.8
	for i in range(num_tears):
		var angle = base_angle + (i * 2 * PI) / num_tears
		var dir = Vector2.RIGHT.rotated(angle)
		var tear = tear_scene.instantiate()
		tear.position = global_position
		tear.direction = dir
		tear.is_enemy_tear = true
		tear.shooter_name = killer_name()
		tear.damage = 1
		tear.speed = spd
		get_parent().add_child(tear)

func fire_arc_tears(num_tears: int, arc_deg: float, center_angle: float):
	# Spread tears in a cone arc
	for i in range(num_tears):
		var offset = deg_to_rad(arc_deg) * (float(i) / max(1, num_tears - 1) - 0.5)
		var dir = Vector2.RIGHT.rotated(center_angle + offset)
		var tear = tear_scene.instantiate()
		tear.position = global_position
		tear.direction = dir
		tear.is_enemy_tear = true
		tear.shooter_name = killer_name()
		tear.damage = damage
		tear.speed = 440.0
		get_parent().add_child(tear)

func apply_stun(duration: float):
	if is_enrolled():
		return
	stun_timer = max(stun_timer, duration * (0.2 if is_boss() else 1.0))

func apply_knockback(force: Vector2, stun_duration: float = 0.4):
	if is_burrowed() or is_enrolled() or enemy_type in ["colony", "frond"]:
		return
	if enemy_type == "tank":
		knockback_velocity = force * 0.15
		return
	if is_boss():
		knockback_velocity = force * 0.15
		stun_timer = 0.1
	else:
		knockback_velocity = force
		stun_timer = max(stun_timer, stun_duration)

# For delayed hits (venom ticks, rasp scrapes) that may land after death
func take_damage_if_alive(amount: float):
	if not dead and health > 0:
		take_damage(amount)

func take_damage(amount: float):
	if enemy_type == "skittish":
		# Bite one of them and the shoal knows you for what you are
		kin_wary = KIN_WARY
		for m in shoal_mates:
			if is_instance_valid(m):
				m.kin_wary = KIN_WARY
	if is_burrowed():
		return
	var crusher: bool = player != null and is_instance_valid(player) and player.has_method("is_crusher") and player.is_crusher()
	if is_enrolled():
		if not crusher:
			# Rolled up: the blow glances off the shell
			SoundManager.play_sfx("hit_glance", randf_range(0.9, 1.1))
			return
		# Shell crushers bite straight through the armour
		amount *= 0.6
		player.popup_text(global_position, "CRUNCH", Color(1.0, 0.8, 0.4))
		note_behaviour("durophagy")
	# Sketched from life this run (rooms/FieldSketch.gd): you know where it is soft
	if player and is_instance_valid(player) and fauna_name != "" and player.get("sketched") and player.sketched.has(fauna_name):
		amount *= FieldSketch.BONUS
	# Hard or soft shell while molting (rooms/MoltGathering.gd)
	amount *= float(get_meta("hit_mult", 1.0))
	# Serrated Edges adaptation: some hits do double
	if player and is_instance_valid(player) and player.get("crit_chance") and randf() < player.crit_chance:
		amount *= 2.0
		player.popup_text(global_position, "×2", Color(1.0, 0.8, 0.4))
		SoundManager.play_sfx("hit_crit", randf_range(0.95, 1.05))
	# Stolen stingers (item): some hits fire a nematocyst and stun
	if player and is_instance_valid(player) and player.get("stun_chance") and randf() < player.stun_chance:
		apply_stun(0.9)
	# Chemical sense: blood in the water, wounded prey is easier to finish
	if health < max_health and player and is_instance_valid(player) and player.has_method("taste_bonus"):
		amount *= 1.0 + player.taste_bonus()
	var blocked := armour_blocks()
	if blocked:
		amount *= 0.25
		SoundManager.play_sfx("hit_glance", randf_range(0.8, 0.95))
	if flipped > 0.0:
		amount *= FLIP_MULT
	elif fauna_name in FLIPPERS and not blocked and flip_cd <= 0.0 and health - amount > 0.0 and randf() < FLIP_CHANCE:
		flip_over()
	if enemy_type == "swarm":
		scatter_swarm()
	# Struck from a hiding place by an ambush hunter (octopus, scorpion,
	# mantis shrimp): the first blow out of cover lands very hard
	if player and is_instance_valid(player) and player.has_method("take_ambush") and player.take_ambush():
		amount *= AMBUSH_MULT
		player.popup_text(global_position, "AMBUSH", Color(1.0, 0.8, 0.4))
		note_behaviour("ambush")
	# Caught courting, eyes only for its mate: the first blow lands hard
	if court_time > 0.0 and mood != "hostile":
		amount *= FEED_SURPRISE
		if player and is_instance_valid(player):
			player.popup_text(global_position, "×1.5", Color(1.0, 0.8, 0.4))
	# Caught with its head down in a meal: the first blow lands hard
	if feed_timer > 0.0:
		if mood != "hostile":
			amount *= FEED_SURPRISE
			if player and is_instance_valid(player):
				player.popup_text(global_position, "×1.5", Color(1.0, 0.8, 0.4))
		feed_timer = 0.0
	# Hurt, any animal fights back, and its kind nearby take the hint even
	# if it was already fighting when they wandered up
	if mood != "hostile":
		become_hostile()
	else:
		alarm_kin()
	if juvenile and is_instance_valid(young_of) and not young_of.dead:
		young_of.guard_young()
	health = max(0.0, health - amount)
	if enemy_type == "enroll" and health > 0 and enroll_cooldown <= 0:
		enroll_time = 1.8
		knockback_velocity = Vector2.ZERO
		# Its neighbours feel the blow through the water and roll up too
		var rolled := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e == self or not is_instance_valid(e) or e.get("enemy_type") != "enroll" or e.get_parent() != get_parent():
				continue
			if e.enroll_time > 0 or e.enroll_cooldown > 0 or e.global_position.distance_to(global_position) > 280.0:
				continue
			e.become_hostile()
			e.enroll_time = randf_range(1.3, 1.9)
			e.knockback_velocity = Vector2.ZERO
			rolled += 1
		if rolled > 0:
			note_behaviour("enrol")
	if health > 0 and ink_cooldown <= 0 and fauna_name in INKERS:
		squirt_ink()
	if health > 0 and not tail_dropped and fauna_name in AUTOTOMY:
		drop_tail()
	if health > 0 and fauna_name in JETTERS and jet_cd <= 0.0 and charge_state != "dash" and stun_timer <= 0.0:
		jet_away()
	if health > 0 and fauna_name in SCAR_HEALERS:
		heal_wait = HEAL_WAIT
	if health > 0 and fauna_name in HERDERS and stampede_cd <= 0.0:
		start_stampede()
	hit_flash_timer = 0.18
	hit_feedback(amount)
	
	if is_boss():
		boss_health_changed.emit(health, max_health, boss_title)
		
	if health <= 0:
		die()

var dead: bool = false

# Hurt coleoid: a cloud of ink where it was, and a jet the other way
func squirt_ink():
	ink_cooldown = INK_COOLDOWN
	ink_hide = 1.6
	var away = Vector2.RIGHT.rotated(randf() * TAU)
	if player and is_instance_valid(player):
		away = (global_position - player.global_position).normalized().rotated(randf_range(-0.6, 0.6))
	var cloud = preload("res://rooms/InkCloud.gd").new()
	cloud.radius = 120.0
	cloud.life = 2.2
	cloud.position = global_position
	cloud.drift = -away * 60.0
	if get_parent():
		get_parent().add_child(cloud)
	knockback_velocity = away * 1000.0
	SoundManager.play_sfx("dash", 1.35, -6.0)
	# Hunters after it lose it in the ink
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("hunt_target") == self:
			e.hunt_target = null

func rake(delta: float):
	rake_t -= delta
	if rake_t > 0.0 or velocity.length() < 8.0 or not get_parent() or feed_timer > 0.0:
		return
	rake_t = RAKE_EVERY * randf_range(0.8, 1.2)
	var dir = velocity.normalized()
	var at = position + dir * ($CollisionShape2D.shape.radius * 0.8)
	preload("res://rooms/RakeMarks.gd").for_room(get_parent()).add(at, dir.angle(), $CollisionShape2D.shape.radius / 50.0)
	var Silt = preload("res://rooms/SiltPuffs.gd")
	Silt.puff(global_position + dir * 30.0, 1.4, dir)
	if randf() < RAKE_MISS:
		var orb = biomass_orb_script.new()
		orb.value = 0.04
		orb.element = "P"
		orb.position = at + dir.orthogonal() * randf_range(-30.0, 30.0)
		get_parent().add_child(orb)
	note_behaviour("sweep_feeding")

func crunch_shells(delta: float):
	crunch_t -= delta
	if crunch_t > 0.0 or not get_parent() or kin_wary > 0.0:
		return
	crunch_t = CRUNCH_EVERY * randf_range(0.7, 1.3)
	var at = position + Vector2.from_angle($Sprite2D.rotation - PI / 2) * $CollisionShape2D.shape.radius
	preload("res://rooms/RakeMarks.gd").for_room(get_parent()).add(at, randf() * TAU, 1.0, "shell")
	if randf() < 0.2:
		var orb = biomass_orb_script.new()
		orb.value = 0.04
		orb.element = "Ca"
		orb.position = at
		get_parent().add_child(orb)
	note_behaviour("durophagy")

func flip_over():
	flipped = FLIP_TIME
	charge_state = ""
	lunge_state = ""
	$Sprite2D.scale.y = -absf($Sprite2D.scale.y)
	if player and is_instance_valid(player):
		player.popup_text(global_position, "FLIPPED", Color(1.0, 0.8, 0.4))
	note_behaviour("righting")

func seek_rival():
	clash_cd = randf_range(1.0, 2.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not is_instance_valid(e) or e.dead or e.get("fauna_name") != fauna_name or e.get_parent() != get_parent():
			continue
		# (a cooldown over 3 s means it has just fought; shorter is only its search pause)
		if e.mood != "calm" or e.clash > 0.0 or e.clash_cd > 3.0 or e.juvenile or juvenile:
			continue
		if e.global_position.distance_to(global_position) < CLASH_NEAR:
			clash = CLASH_TIME
			clash_with = e
			e.clash = CLASH_TIME
			e.clash_with = self
			note_behaviour("territory")
			return

func process_clash(delta: float):
	clash -= delta
	if not is_instance_valid(clash_with) or clash_with.dead or mood != "calm":
		clash = 0.0
	var mid: Vector2 = global_position
	if clash > 0.0:
		mid = (global_position + clash_with.global_position) * 0.5
	var r = global_position - mid
	if clash > 0.0:
		# Spiral round the middle, wingtips almost touching
		# Wings clattering as they clash
		if fmod(anim_timer, 0.45) < delta:
			SoundManager.play_sfx("hit_glance", randf_range(1.4, 1.7), -14.0)
		var want = mid + r.normalized().rotated(delta * 7.0) * max(28.0, r.length() * 0.9)
		velocity = (want - global_position) / max(delta, 0.001)
		velocity = velocity.limit_length(speed * 2.2)
		move_and_slide()
		face_sprite(velocity, delta, 14.0)
		return
	# Parted: the loser (or both) shoots off, home a fresh patch of air
	clash_cd = randf_range(8.0, 12.0)
	var away = r.normalized() if r != Vector2.ZERO else Vector2.RIGHT.rotated(randf() * TAU)
	home_pos = global_position + away * 320.0
	flee_timer = 0.0

# Its eggs spill where it falls: food
func drop_brood():
	if brood == null or not is_instance_valid(brood):
		return
	brood.queue_free()
	brood = null
	if not get_parent():
		return
	for el in ["P", "P", "P"]:
		var orb = biomass_orb_script.new()
		orb.value = 0.05
		orb.element = el
		orb.position = position + Vector2.from_angle(randf() * TAU) * randf_range(8.0, 22.0)
		get_parent().add_child.call_deferred(orb)
	note_behaviour("brood")

func jet_away():
	if not player or not is_instance_valid(player):
		return
	jet_cd = JET_COOLDOWN
	var away: Vector2 = (global_position - player.global_position).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT.rotated(randf() * TAU)
	if charge_state != "":
		charge_state = ""
		$Sprite2D.modulate = base_tint
		charge_cooldown = max(charge_cooldown, 1.2)
	knockback_velocity = away * 900.0
	# The squirt of water goes the other way, towards you
	var Silt = preload("res://rooms/SiltPuffs.gd")
	for i in 3:
		Silt.wake(global_position - away * (20.0 + 18.0 * i), 1.3 - 0.25 * i, -away)
	SoundManager.play_sfx("dash", 1.2, -6.0)
	note_behaviour("jet")

# The tail comes off and thrashes where it fell; the lizard runs. A hunter
# after it takes the tail instead, and for a moment you lose it too.
# Opabinia's nozzle: a long, flexible proboscis ending in a grasping claw.
# Close in, it stops, curls the nozzle back (the tell), then shoots it out
# along a line; caught on the claw, you take a hit and are pulled in.
const NOZZLE_REACH := 150.0
const NOZZLE_TELL := 0.45
const NOZZLE_OUT := 0.16
const NOZZLE_BACK := 0.3
var nozzle_state: String = ""
var nozzle_t: float = 0.0
var nozzle_cd: float = 1.5
var nozzle_dir: Vector2 = Vector2.UP
var nozzle_node: Node2D = null

func process_nozzle(delta: float) -> bool:
	if nozzle_state == "":
		nozzle_cd -= delta
		if nozzle_cd > 0.0 or blind_timer > 0.0:
			return false
		var to_p = player.global_position - global_position
		if to_p.length() > NOZZLE_REACH * 0.95:
			return false
		nozzle_state = "tell"
		nozzle_t = 0.0
		nozzle_dir = to_p.normalized()
		if nozzle_node == null:
			nozzle_node = Node2D.new()
			nozzle_node.z_index = 1
			nozzle_node.draw.connect(_draw_nozzle)
			add_child(nozzle_node)
	nozzle_t += delta
	velocity = Vector2.ZERO
	move_and_slide()
	match nozzle_state:
		"tell":
			# Keep aiming while it curls back
			nozzle_dir = nozzle_dir.slerp((player.global_position - global_position).normalized(), delta * 4.0)
			face_sprite(nozzle_dir, delta, 14.0)
			if nozzle_t >= NOZZLE_TELL:
				nozzle_state = "out"
				nozzle_t = 0.0
				SoundManager.play_sfx("enemy_lunge", 1.4)
		"out":
			if nozzle_t >= NOZZLE_OUT:
				nozzle_state = "back"
				nozzle_t = 0.0
				_nozzle_hit()
		"back":
			if nozzle_t >= NOZZLE_BACK:
				nozzle_state = ""
				nozzle_cd = randf_range(2.2, 3.2)
	nozzle_node.queue_redraw()
	return true

func nozzle_len() -> float:
	match nozzle_state:
		"tell": return 22.0 - 10.0 * clamp(nozzle_t / NOZZLE_TELL, 0.0, 1.0)
		"out": return lerp(12.0, NOZZLE_REACH, clamp(nozzle_t / NOZZLE_OUT, 0.0, 1.0))
		"back": return lerp(NOZZLE_REACH, 22.0, clamp(nozzle_t / NOZZLE_BACK, 0.0, 1.0))
	return 0.0

func nozzle_tip() -> Vector2:
	return global_position + nozzle_dir * ($CollisionShape2D.shape.radius + nozzle_len())

func _nozzle_hit():
	if player == null or not is_instance_valid(player) or player.get("invincibility_time") > 0.0:
		return
	var a = global_position + nozzle_dir * $CollisionShape2D.shape.radius
	var b = a + nozzle_dir * NOZZLE_REACH
	var q = Geometry2D.get_closest_point_to_segment(player.global_position, a, b)
	var r = 24.0
	if player.has_method("body_radius"):
		r = player.body_radius(player, 24.0)
	if q.distance_to(player.global_position) > r * 0.8 + 6.0:
		return
	player.take_damage(1, killer_name())
	# Pulled in by the claw
	player.global_position = player.global_position.move_toward(global_position, 50.0)
	player.popup_text(player.global_position + Vector2(0, -40), "GRABBED", Color(1.0, 0.75, 0.45))

# The nozzle as a pen line: a ringed, tapering tube ending in a spiny claw
func _draw_nozzle():
	if nozzle_state == "":
		return
	var ink = Color(0.24, 0.15, 0.08)
	var base_l = $CollisionShape2D.shape.radius * absf(scale.x)
	var d = nozzle_dir.rotated(-global_rotation)
	var n = d.orthogonal()
	var L = nozzle_len()
	var curl = 0.6 * (1.0 - clamp(nozzle_t / NOZZLE_TELL, 0.0, 1.0)) if nozzle_state == "tell" else 0.0
	var pts := PackedVector2Array()
	for i in 9:
		var f = i / 8.0
		pts.append(d * (base_l * 0.8 + L * f) + n * sin(f * PI) * curl * L * 0.6 * (-1.0 if nozzle_state == "tell" else 0.0))
	nozzle_node.draw_polyline(pts, Color(0.75, 0.62, 0.48), 5.0, true)
	nozzle_node.draw_polyline(pts, ink, 1.6, true)
	for i in range(1, 8):
		var c = pts[i]
		nozzle_node.draw_line(c - n * 3.0, c + n * 3.0, Color(ink, 0.7), 1.2, true)
	var tip = pts[pts.size() - 1]
	var open = 0.5 if nozzle_state == "out" else 0.15
	for sgn in [-1.0, 1.0]:
		var claw = d.rotated(sgn * open)
		nozzle_node.draw_polyline(PackedVector2Array([tip, tip + claw * 12.0, tip + claw * 14.0 - n * sgn * 5.0]), ink, 2.2, true)
		nozzle_node.draw_line(tip + claw * 7.0, tip + claw * 7.0 - n * sgn * 4.0, ink, 1.4, true)

func play_dead():
	dead_play = randf_range(2.6, 3.4)
	dead_play_cd = dead_play + 5.0
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	# Flipped on its back, legs drawn in
	$Sprite2D.scale.y = -absf($Sprite2D.scale.y)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("hunt_target") == self:
			e.hunt_target = null
	if player and is_instance_valid(player) and player.has_method("popup_text"):
		player.popup_text(global_position + Vector2(0, -30), "PLAYING DEAD", Color(0.85, 0.85, 0.7))
	note_behaviour("play_dead")

func drop_tail():
	tail_dropped = true
	ink_hide = 1.0
	var away = Vector2.RIGHT.rotated(randf() * TAU)
	if player and is_instance_valid(player):
		away = (global_position - player.global_position).normalized().rotated(randf_range(-0.5, 0.5))
	if body_art:
		body_art.tail_cut = true
	var tail = preload("res://rooms/DroppedTail.gd").new()
	tail.position = position - away * 26.0
	tail.angle = (-away).angle()
	tail.col = base_tint
	if get_parent():
		get_parent().add_child(tail)
	knockback_velocity = away * 800.0
	SoundManager.play_sfx("dash", 1.5, -6.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("hunt_target") == self:
			e.hunt_target = null
	note_behaviour("autotomy")

func die():
	if dead:
		return
	dead = true
	orphan_young()
	drop_brood()
	SoundManager.play_kill(body_material(), is_boss())
	SettingsManager.buzz(14, 0.3) # a tick you feel for each catch
	if juvenile:
		note_behaviour("juvenile")
	if not is_boss():
		drop_biomass()
		if player and is_instance_valid(player) and "kills" in player:
			player.kills += 1
		# Small fleeing prey caught one after another: a feeding rush
		if enemy_type == "skittish" and damage <= 0 and player and is_instance_valid(player):
			preload("res://rooms/FeedingRush.gd").caught(player, self)
			caught_on_the_wing()
		var m = get_tree().get_first_node_in_group("main")
		if m and m.has_method("field_event"):
			m.field_event("eat:" + fauna_name)
			if elder:
				m.field_event("elder")
		if preload("res://data/Codex.gd").note_eaten(fauna_name):
			_announce_fossil(fauna_name)

	# Spawn colorful death burst particles
	spawn_death_particles()

	# A beat of freeze-frame sells the kill; longer for bosses
	var main = get_tree().get_first_node_in_group("main")
	if main and main.has_method("hit_stop"):
		main.hit_stop(0.22 if is_boss() else 0.045)
	if main and main.has_method("shake_camera"):
		main.shake_camera(4.0)
	# Shockwave ring where it popped
	HitFX.pop(get_parent(), global_position, species_burst_color().lerp(Color.WHITE, 0.4), 30.0, 170.0 * max(1.0, base_scale), 0.28)

	HitFX.kill_marks(get_parent(), global_position, species_burst_color(), body_material(), $CollisionShape2D.shape.radius * absf(scale.x))
	kill_effects()
	# Small prey caught up close goes down whole: pulled into your mouth
	if enemy_type == "skittish" and player and is_instance_valid(player) and player.global_position.distance_to(global_position) < GULP_REACH:
		spawn_corpse(player)
		var pb = player.get("body_art")
		if pb and is_instance_valid(pb) and pb.has_method("on_attack"):
			pb.on_attack()
	else:
		spawn_corpse()
	leave_carcass()
	leave_shell()
	enemy_died.emit()
	queue_free()

# Dragonflies hawk: they snatch prey with their legs at full speed. A
# dragonfly-line player who catches small prey on the move gets extra.
static var _hawker_cache: Dictionary = {}

func caught_on_the_wing():
	var form = String(player.get("current_character_id"))
	if not _hawker_cache.has(form):
		_hawker_cache[form] = preload("res://data/Reproduction.gd").ancestry(form).has("dragonfly_line")
	if not _hawker_cache[form] or player.velocity.length() < 250.0 or get_parent() == null:
		return
	var orb = biomass_orb_script.new()
	orb.value = preload("res://data/Biominerals.gd").YIELD
	var els: Array = preload("res://data/Biominerals.gd").fauna_elements(fauna_name)
	orb.element = els.pick_random() if not els.is_empty() else "P"
	orb.position = position
	get_parent().add_child(orb)
	note_behaviour("hawking")

# Scraps for scavengers (rooms/Carcass.gd): from anything but small prey
# A shelled cephalopod leaves its empty shell on the floor: cover for small
# animals, and for you (rooms/EmptyConch.gd). Kept with the room's covers.
const COILED_SHELLS = ["Goniatites", "Waagenoceras"]

func leave_shell():
	if fauna_name not in JETTERS or juvenile or is_boss() or get_parent() == null or not get_parent().get("room_data"):
		return
	var room = get_parent()
	var c = {"pos": position, "size": Vector2(95, 34), "seed": randi(), "conch": true,
		"coiled": fauna_name in COILED_SHELLS, "angle": randf() * TAU}
	room.room_data.covers.append(c)
	room.add_cover.call_deferred(c, floor_num)

func leave_carcass():
	if is_boss() or enemy_type in HARMLESS or get_parent() == null:
		return
	var c = preload("res://rooms/Carcass.gd").new()
	c.radius = clamp($CollisionShape2D.shape.radius * absf(scale.x) * 0.9, 16.0, 48.0)
	c.position = position
	get_parent().add_child(c)

# The body stays a beat: it jolts, curls on its side and sinks into the ink,
# instead of vanishing on the frame it dies
const GULP_REACH := 170.0

# into: a hunter (or you) it is swallowed by: the body is drawn into its jaws
func spawn_corpse(into: Node2D = null):
	var spr: Sprite2D = $Sprite2D
	if spr.texture == null or not spr.visible or get_parent() == null:
		return
	var c = Sprite2D.new()
	c.texture = spr.texture
	c.hframes = spr.hframes
	c.frame = spr.frame
	c.offset = spr.offset
	get_parent().add_child(c)
	c.global_position = spr.global_position
	c.rotation = spr.global_rotation
	c.scale = spr.global_scale * float(spr.get_meta("sheet_scale", 1.0))
	c.skew = 0.0
	c.z_index = z_index - 1
	c.modulate = base_tint
	var mat = ShaderMaterial.new()
	mat.shader = hit_shader
	mat.set_shader_parameter("flash", 0.9)
	mat.set_shader_parameter("stretch", _stretch_s)
	mat.set_shader_parameter("wave", motion.wave)
	mat.set_shader_parameter("waves", motion.get("waves", 1.0))
	mat.set_shader_parameter("wphase", gait_phase)
	c.material = mat
	if into and is_instance_valid(into):
		# Gulped: a flash, then it slides in, shrinking, and is gone
		var start = c.global_position
		var s0 = c.scale
		var gw = c.create_tween().set_parallel(true)
		gw.tween_method(func(v): mat.set_shader_parameter("flash", v), 0.9, 0.0, 0.1)
		# Weak, so the eater dying mid-gulp doesn't leave a freed capture
		var into_ref = weakref(into)
		var pull = func(t: float):
			var to = into_ref.get_ref()
			if to and is_instance_valid(to):
				c.global_position = start.lerp(to.global_position, t * t)
			c.scale = s0 * lerp(1.0, 0.15, t)
			c.modulate.a = 1.0 - t * 0.5
		gw.tween_method(pull, 0.0, 1.0, 0.24)
		gw.chain().tween_callback(c.queue_free)
		return
	var side = 1.0 if randf() < 0.5 else -1.0
	var tw = c.create_tween().set_parallel(true)
	tw.tween_method(func(v): mat.set_shader_parameter("flash", v), 0.9, 0.0, 0.14)
	# Curl: the body bends hard to one side as it goes limp
	tw.tween_method(func(v): mat.set_shader_parameter("curve", v), 0.0, 0.14 * side, 0.45) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "rotation", c.rotation + 0.5 * side, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", c.scale * Vector2(1.12, 0.82), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(c, "scale", c.scale * Vector2(0.9, 0.7), 0.45).set_trans(Tween.TRANS_SINE)
	var ink = Color(0.32, 0.22, 0.14, 0.0)
	var t2 = c.create_tween()
	t2.tween_property(c, "modulate", base_tint.lerp(Color(0.4, 0.3, 0.2), 0.6), 0.25)
	t2.tween_property(c, "modulate", ink, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t2.tween_callback(c.queue_free)

# First time a species is eaten: a note that it joined the fossil record
func _announce_fossil(species: String):
	var main = get_tree().get_first_node_in_group("main")
	if main and main.has_method("note_new_fossil"):
		main.note_new_fossil(species)

# Items that act when prey dies: decomposer clouds and alarm pheromone
func kill_effects():
	if not player or not is_instance_valid(player) or is_boss():
		return
	var pos = global_position
	var room = get_parent()
	if player.get("alarm_freeze") and player.alarm_freeze > 0.0:
		for e in get_tree().get_nodes_in_group("enemies"):
			if e != self and is_instance_valid(e) and not e.dead and e.global_position.distance_to(pos) < 320.0:
				e.apply_stun(player.alarm_freeze)
		HitFX.pop(room, pos, Color(1.0, 0.9, 0.5), 40.0, 320.0, 0.35)
	if player.get("decompose") and player.decompose:
		var dmg = player.damage
		var tree = get_tree()
		# A beat later, so a crowded room goes off in a chain
		tree.create_timer(0.15).timeout.connect(func():
			if not is_instance_valid(room):
				return
			HitFX.pop(room, pos, Color(0.6, 0.85, 0.3), 30.0, 140.0, 0.3)
			for e in tree.get_nodes_in_group("enemies"):
				if is_instance_valid(e) and not e.dead and e.global_position.distance_to(pos) < 140.0:
					e.take_damage(dmg)
		)

# Eaten prey leaves the elements its body was made of (data/Biominerals.gd):
# chasers are worth 1, shooters 2
func kill_worth() -> float:
	var worth = 2.0 if enemy_type == "pacer" else 1.0
	if enemy_type in SPECIAL_STATS:
		worth = SPECIAL_STATS[enemy_type].worth
	if worth_override > 0.0:
		worth = worth_override
	if elder:
		worth *= 3.0
	return worth

# mult: what is left of it (scraps from a hunter's meal are less)
func drop_biomass(mult: float = 1.0):
	var worth = kill_worth() * mult + eaten_worth
	if worth <= 0.0:
		return
	var els: Array = preload("res://data/Biominerals.gd").fauna_elements(fauna_name)
	var units = worth * preload("res://data/Biominerals.gd").YIELD
	var count = clampi(int(ceil(units * 2.0)), 1, 6 if elder else 4)
	var first = randi() % els.size()
	for i in count:
		var orb = biomass_orb_script.new()
		orb.value = units / count
		orb.element = els[(first + i) % els.size()]
		orb.position = position
		get_parent().add_child(orb)

# Average colour of the species sheet's first frame, cached per texture
static var _burst_colors: Dictionary = {}

func species_burst_color() -> Color:
	var tex: Texture2D = $Sprite2D.texture
	var key = tex.resource_path
	if not _burst_colors.has(key):
		var img = tex.get_image()
		var c = Color(0, 0, 0, 0)
		var n = 0
		if img:
			if img.is_compressed():
				img.decompress()
			var fw = img.get_width() / 4
			for x in range(0, fw, 3):
				for y in range(0, img.get_height(), 3):
					var px = img.get_pixel(x, y)
					if px.a > 0.9 and px.get_luminance() > 0.2:
						c += px
						n += 1
		_burst_colors[key] = (c / n).lightened(0.15) if n > 0 else Color(0.9, 0.9, 0.9)
	var base: Color = _burst_colors[key] * base_tint
	return Color(base.r, base.g, base.b, 0.95)

func spawn_death_particles():
	var p = CPUParticles2D.new()
	p.position = global_position
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.98
	p.gravity = Vector2(0, 60)
	p.initial_velocity_min = 80.0
	p.initial_velocity_max = 240.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 10.0
	p.amount = 24
	
	if enemy_type == "fly":
		p.amount = 28
		p.lifetime = 0.8
		p.color = Color(0.9, 0.3, 1.0, 0.95)
	elif enemy_type == "pacer":
		p.amount = 32
		p.lifetime = 0.9
		p.color = Color(0.0, 0.9, 0.8, 0.95)
	if has_species_art:
		# Burst in the animal's own colours rather than the old blob purple/teal
		p.color = species_burst_color()
	if not is_boss():
		var fade = Gradient.new()
		fade.set_color(0, Color(1.4, 1.4, 1.4, 1.0))
		fade.add_point(0.25, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = fade
	elif enemy_type == "boss_stentor":
		p.amount = 70
		p.lifetime = 1.6
		p.initial_velocity_min = 130.0
		p.initial_velocity_max = 380.0
		p.scale_amount_min = 7.0
		p.scale_amount_max = 20.0
		p.color = Color(0.4, 0.1, 1.0, 0.95)  # Indigo burst
	elif enemy_type == "boss_anomalocaris":
		p.amount = 80
		p.lifetime = 1.8
		p.initial_velocity_min = 140.0
		p.initial_velocity_max = 420.0
		p.scale_amount_min = 8.0
		p.scale_amount_max = 22.0
		p.color = Color(0.0, 0.95, 0.9, 0.95)  # Turquoise burst
	elif enemy_type == "boss_cameroceras":
		p.amount = 100
		p.lifetime = 2.0
		p.initial_velocity_min = 150.0
		p.initial_velocity_max = 500.0
		p.scale_amount_min = 10.0
		p.scale_amount_max = 28.0
		p.color = Color(0.7, 0.1, 1.0, 0.95)  # Violet burst
	else:
		p.amount = 60
		p.lifetime = 1.4
		p.initial_velocity_min = 120.0
		p.initial_velocity_max = 400.0
		p.scale_amount_min = 6.0
		p.scale_amount_max = 18.0
		p.color = Color(1.0, 0.2, 0.3, 0.95)
		
		# Secondary white flash burst
		var p2 = CPUParticles2D.new()
		p2.position = global_position
		p2.emitting = true
		p2.one_shot = true
		p2.explosiveness = 1.0
		p2.gravity = Vector2.ZERO
		p2.amount = 20
		p2.lifetime = 0.5
		p2.initial_velocity_min = 60.0
		p2.initial_velocity_max = 180.0
		p2.scale_amount_min = 8.0
		p2.scale_amount_max = 20.0
		p2.color = Color(1.0, 1.0, 1.0, 0.9)
		get_parent().add_child(p2)
		var t2 = get_tree().create_timer(0.6)
		t2.timeout.connect(p2.queue_free)
		
	get_parent().add_child(p)
	var timer = get_tree().create_timer(p.lifetime + 0.1)
	timer.timeout.connect(p.queue_free)

# ═══════════════════════════════════════════════════════════
# FOOD WEB: hunters stalk their real prey (data/FoodWeb.gd)
# ═══════════════════════════════════════════════════════════
# Left alone, a hunter picks out a prey animal it knows and goes after it;
# the prey runs once it sees it coming, until it tires. A caught animal is
# eaten on the spot: the hunter stops to feed, heals and grows a little, and
# is so busy it barely notices you. Hit it then and the first blow lands
# hard. A fed hunter carries its meal: it drops more when you eat it.
const FoodWeb = preload("res://data/FoodWeb.gd")
const HUNT_RANGE := 640.0
const HUNT_GIVE_UP := 9.0
const HUNT_REST := 5.0
const FEED_TIME := 3.2
const FEED_TIME_FIGHTING := 0.9
const FEED_SURPRISE := 1.5
const MAX_MEALS := 2
var hunt_target: Node2D = null
var hunt_timer: float = 0.0
var hunt_scan: float = 0.0
var hunger_cd: float = 0.0
var feed_timer: float = 0.0
var meals: int = 0
var eaten_worth: float = 0.0
var flee_stamina: float = 2.4

func is_hunter() -> bool:
	return FoodWeb.is_hunter(fauna_name) and not is_boss()

func can_be_caught() -> bool:
	return not dead and not elder and not is_burrowed() and not is_enrolled() and ink_hide <= 0.0 and in_cover == null and dead_play <= 0.0 and is_in_group("enemies")

# Too busy with a meal (or the chase) to look round for you
func hunt_focus() -> float:
	if feed_timer > 0.0:
		return 0.45
	if court_time > 0.0:
		return 0.5
	if is_instance_valid(hunt_target):
		return 0.65
	return 1.0

# The nearest prey this hunter eats, in its own room
# Xenacanth sharks ate their own young: Orthacanthus coprolites and gut
# contents hold the teeth of juvenile xenacanths. A grown one will take a
# young one of its kind, though never its own.
const CANNIBALS = ["Orthacanthus", "Xenacanthus"]

func is_cannibal_meal(e: Node) -> bool:
	return fauna_name in CANNIBALS and not juvenile and e.get("fauna_name") == fauna_name \
		and e.get("juvenile") == true and e.get("young_of") != self

func find_prey(radius: float) -> Node2D:
	var best: Node2D = null
	var best_d := radius
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not is_instance_valid(e) or e.get_parent() != get_parent():
			continue
		if not FoodWeb.eats(fauna_name, e.get("fauna_name")) and not is_cannibal_meal(e):
			continue
		# Prey hiding in the very patch a hunter lies in wait in is no safer
		var in_my_patch = lurk_in != null and e.get("in_cover") == lurk_in and not e.dead
		if not e.can_be_caught() and not in_my_patch:
			continue
		var d = e.global_position.distance_to(global_position)
		if d > radius:
			continue
		# Hunters go for the odd one out: a straggler looks much closer
		if e.get("enemy_type") == "skittish" and e.has_method("is_straggler") and e.is_straggler():
			d *= 0.55
		if d < best_d:
			best_d = d
			best = e
	return best

func catch_reach(prey: Node2D) -> float:
	return $CollisionShape2D.shape.radius + prey.get_node("CollisionShape2D").shape.radius + 10.0

# Calm hunters: pick prey, chase, pounce at the end. True while hunting.
func process_hunt(delta: float) -> bool:
	if not is_hunter() or meals >= MAX_MEALS:
		return false
	hunger_cd -= delta
	if not is_instance_valid(hunt_target) or not (hunt_target.can_be_caught() or (lurk_burst > 0.0 and hunt_target.get("in_cover") != null and hunt_target.in_cover == burst_patch and not hunt_target.dead)):
		hunt_target = null
		if hunger_cd > 0.0:
			return false
		hunt_scan -= delta
		if hunt_scan > 0.0:
			return false
		hunt_scan = 0.5
		# Waiting in growth, it lets prey come to it
		hunt_target = find_prey(LURK_STRIKE if lurk_in != null else HUNT_RANGE)
		hunt_timer = 0.0
		if hunt_target == null:
			return false
		if lurk_in != null:
			burst_patch = lurk_in
			leave_lurk()
			lurk_burst = 1.2
			note_behaviour("lurk")
	hunt_timer += delta
	confuse_by_shoal(delta)
	if hunt_timer > HUNT_GIVE_UP:
		# It got away: rest a while before trying again
		hunt_target = null
		hunger_cd = HUNT_REST
		home_pos = global_position
		return false
	var to = hunt_target.global_position - global_position
	var d = to.length()
	if d < catch_reach(hunt_target):
		eat(hunt_target, FEED_TIME)
		return true
	# Creeps in, then the pounce
	var pace = 1.9 if d < 150.0 else 1.05
	if lurk_burst > 0.0:
		lurk_burst -= delta
		pace = 2.4
	velocity = to.normalized() * speed * pace
	move_and_slide()
	face_sprite(velocity, delta, 10.0, idle_face_offset())
	$Sprite2D.scale = Vector2.ONE * base_scale
	$Sprite2D.frame = int(fmod(anim_timer * 12.0, 4.0))
	if body_art == null and idle_style == "ambush":
		$Sprite2D.modulate = base_tint
	return true

# Kleptoparasitism: a bigger hunter that sees a smaller one of another kind
# with its head down in a kill drives it off and takes the meal, as hyenas
# and lions, or big sharks round a carcass, still do.
const STEAL_SEEK := 420.0
var steal_from: Node2D = null
var steal_cd: float = 0.0

func process_steal(delta: float) -> bool:
	if not is_hunter() or meals >= MAX_MEALS or is_boss():
		return false
	steal_cd -= delta
	if steal_from != null and (not is_instance_valid(steal_from) or steal_from.dead or steal_from.feed_timer <= 0.0):
		steal_from = null
	if steal_from == null:
		if steal_cd > 0.0:
			return false
		steal_cd = 1.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e == self or not is_instance_valid(e) or e.get_parent() != get_parent() or e.get("dead"):
				continue
			if e.get("feed_timer") == null or e.feed_timer <= 0.5 or e.fauna_name == fauna_name or e.is_boss():
				continue
			if e.max_health >= max_health * 0.85 or e.global_position.distance_to(global_position) > STEAL_SEEK:
				continue
			steal_from = e
			break
		if steal_from == null:
			return false
	var to = steal_from.global_position - global_position
	if to.length() < catch_reach(steal_from) + 20.0:
		var victim = steal_from
		steal_from = null
		steal_cd = 12.0
		feed_timer = max(victim.feed_timer, 1.6)
		eaten_worth += victim.eaten_worth * 0.5
		victim.eaten_worth *= 0.5
		victim.feed_timer = 0.0
		victim.show_mood("!", Color(1.0, 0.85, 0.3))
		victim.home_pos = victim.global_position - to.normalized() * 240.0
		victim.hunger_cd = HUNT_REST
		drawn_strike()
		note_behaviour("klepto")
		return true
	velocity = to.normalized() * speed * 1.4
	move_and_slide()
	face_sprite(velocity, delta, 10.0, idle_face_offset())
	$Sprite2D.frame = int(fmod(anim_timer * 12.0, 4.0))
	return true

# Sit-and-wait hunters (scorpions, wolf spiders, sea scorpions, Cacops, and
# Tyrannophontes, as mantis shrimps wait in their burrows today) go
# and wait in a patch of growth, dim and still, and let prey wander close;
# then they burst out far faster than their usual chase. Coming near, you
# spoil the wait.
const LURKERS = ["Pulmonoscorpius", "Arthrolycosa", "Megalograptus", "Cacops", "Tyrannophontes"]
const LURK_SEEK := 480.0
const LURK_STRIKE := 230.0
var lurk_in: Node2D = null
var lurk_cd: float = 0.0
var lurk_burst: float = 0.0
var burst_patch: Node2D = null # the patch it burst out of

func process_lurk(delta: float) -> bool:
	if not LURKERS.has(fauna_name) or not is_hunter() or meals >= MAX_MEALS or is_boss():
		return false
	lurk_cd -= delta
	if lurk_in != null and not is_instance_valid(lurk_in):
		lurk_in = null
	if lurk_in == null:
		if lurk_cd > 0.0:
			return false
		lurk_cd = 1.5
		var best: Node2D = null
		var best_d := LURK_SEEK
		for c in get_tree().get_nodes_in_group("covers"):
			if not is_instance_valid(c) or c.get_parent() != get_parent():
				continue
			if player and is_instance_valid(player) and c.contains(player.global_position):
				continue
			var d = c.global_position.distance_to(global_position)
			if d < best_d:
				best_d = d
				best = c
		if best == null:
			return false
		lurk_in = best
		lurk_settled = false
		# Time enough to walk there at its own pace, plus a little
		lurk_walk = -(best_d / max(1.0, speed * 0.3)) - 4.0 # arthropods walk stop-and-go
	# You coming close spoils it
	if player and is_instance_valid(player) and player.global_position.distance_to(global_position) < FLUSH_NEAR:
		leave_lurk()
		lurk_cd = 6.0
		return false
	var to = lurk_in.global_position - global_position
	if not lurk_settled:
		if to.length() > 40.0:
			# Blocked by rock on the way: give that patch up for now
			lurk_walk += delta
			if lurk_walk > 0.0:
				leave_lurk()
				lurk_cd = 8.0
				return false
			velocity = to.normalized() * speed * 0.8
			move_and_slide()
			face_sprite(velocity, delta, 10.0, idle_face_offset())
			$Sprite2D.frame = int(fmod(anim_timer * 8.0, 4.0))
			return true
		lurk_settled = true
		if "push" in lurk_in:
			lurk_in.push = 1.0
		$Sprite2D.modulate = base_tint * Color(1, 1, 1, 0.6)
	velocity = Vector2.ZERO
	$Sprite2D.frame = 0
	return true

var lurk_settled: bool = false
var lurk_walk: float = 0.0

func leave_lurk():
	if lurk_in and is_instance_valid(lurk_in) and "push" in lurk_in:
		lurk_in.push = 1.0
	lurk_in = null
	lurk_settled = false
	$Sprite2D.modulate = base_tint

# The confusion effect: chasing one of a crowd, the hunter keeps losing it
# among the others and switching target, so a shoal often wears it out
# before it catches anything. Once per chase it shows a puzzled "?".
var confuse_cd: float = 0.0
var confused_this_hunt: bool = false

func confuse_by_shoal(delta: float):
	if hunt_timer < delta * 1.5:
		confused_this_hunt = false
	confuse_cd -= delta
	if confuse_cd > 0.0 or hunt_target == null:
		return
	confuse_cd = 0.6
	var mates: Array = hunt_target.get("shoal_mates") if hunt_target.get("shoal_mates") != null else []
	mates = mates.filter(func(m): return is_instance_valid(m) and m.can_be_caught())
	if mates.size() < 3 or randf() > 0.1 * min(mates.size(), 6):
		return
	hunt_target = mates.pick_random()
	if not confused_this_hunt:
		confused_this_hunt = true
		show_mood("?", Color(0.75, 0.85, 1.0))
		note_behaviour("confusion")

# Fighting you, a hunter still snaps up its prey if it strays into reach
func try_snap():
	if not is_hunter() or meals >= MAX_MEALS or charge_state != "" or spray_state != "" or is_burrowed():
		return
	hunt_scan -= get_physics_process_delta_time()
	if hunt_scan > 0.0:
		return
	hunt_scan = 0.25
	var prey = find_prey(140.0)
	if prey and global_position.distance_to(prey.global_position) < catch_reach(prey):
		eat(prey, FEED_TIME_FIGHTING)

func eat(prey: Node2D, feed_for: float):
	hunt_target = null
	hunt_timer = 0.0
	hunger_cd = HUNT_REST
	velocity = Vector2.ZERO
	lunge_state = ""
	face_sprite(prey.global_position - global_position, 1.0, 1.0, idle_face_offset())
	drawn_strike()
	eaten_worth += prey.kill_worth() * 0.5
	last_meal = prey.fauna_name
	dung_timer = randf_range(5.0, 9.0)
	if is_cannibal_meal(prey):
		note_behaviour("cannibal")
	prey.eaten_by(self)
	feed_timer = feed_for
	meals += 1
	# A meal makes it bigger and harder to kill
	var grow_by := 1.08
	max_health *= 1.2
	health = min(max_health, health + max_health * 0.4)
	base_scale *= grow_by
	$CollisionShape2D.shape.radius *= grow_by
	var tw = create_tween()
	tw.tween_property($Sprite2D, "scale", Vector2.ONE * base_scale * 1.18, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property($Sprite2D, "scale", Vector2.ONE * base_scale, 0.25)
	var link = FoodWeb.link(fauna_name, prey.fauna_name)
	var main = get_tree().get_first_node_in_group("main")
	if preload("res://data/Codex.gd").note_hunt(link) and main and main.has_method("note_new_hunt"):
		main.note_new_hunt(fauna_name, prey.fauna_name, global_position)

# Head down in its meal: it tugs and gulps, scraps of ink drift off
func process_feeding(delta: float):
	feed_timer -= delta
	velocity = Vector2.ZERO
	$Sprite2D.rotation += sin(anim_timer * 11.0 + weave_phase) * 0.9 * delta
	$Sprite2D.scale = Vector2.ONE * base_scale * (1.0 + 0.05 * sin(anim_timer * 11.0))
	$Sprite2D.frame = int(fmod(anim_timer * 4.0, 4.0))
	if fmod(anim_timer + weave_phase, 0.7) < delta and get_parent():
		var bit = global_position + Vector2.RIGHT.rotated(randf() * TAU) * $CollisionShape2D.shape.radius * 0.8
		HitFX.pop(get_parent(), bit, species_burst_color().lerp(Color(0.4, 0.28, 0.18), 0.5), 6.0, 34.0, 0.3)
	if feed_timer <= 0.0 and mood == "calm":
		home_pos = global_position
		idle_timer = 0.0

# A calm hunter with nothing to chase goes to a carcass nearby and tears at
# it (rooms/Carcass.gd): head down and slow to notice you, so a kill is bait
# for hunters as well as for the small scavengers
const CARRION_HUNTER_SEEK := 520.0
var carrion: Node2D = null

func process_carrion(delta: float) -> bool:
	if not is_hunter() or meals >= MAX_MEALS or hunger_cd > 0.0:
		return false
	if carrion != null and (not is_instance_valid(carrion) or not carrion.alive()):
		carrion = null
	if carrion == null:
		scav_scan -= delta
		if scav_scan > 0.0:
			return false
		scav_scan = 0.6
		var best_d := CARRION_HUNTER_SEEK
		for c in get_tree().get_nodes_in_group("carcasses"):
			if is_instance_valid(c) and c.get_parent() == get_parent() and c.alive():
				var d = c.global_position.distance_to(global_position)
				if d < best_d:
					best_d = d
					carrion = c
		if carrion == null:
			return false
	var to_c = carrion.global_position - global_position
	if to_c.length() < carrion.radius + $CollisionShape2D.shape.radius + 6.0:
		face_sprite(to_c, 1.0, 1.0, idle_face_offset())
		carrion.left -= 3.0
		carrion = null
		feed_timer = 2.6
		hunger_cd = HUNT_REST
		note_behaviour("scavenge")
		return true
	velocity = to_c.normalized() * speed * 0.8
	move_and_slide()
	face_sprite(velocity, delta, 10.0, idle_face_offset())
	$Sprite2D.frame = int(fmod(anim_timer * 10.0, 4.0))
	return true

# Who is chasing me, if they are this close
func chasing_hunter(radius: float) -> Node2D:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("hunt_target") == self and e.global_position.distance_to(global_position) < radius:
			return e
	return null

# Running drains it; it gets its wind back while it isn't
func flee_pace(delta: float, fleeing: bool) -> float:
	if not fleeing:
		flee_stamina = min(2.4, flee_stamina + delta * 0.5)
		return 1.0
	flee_stamina -= delta
	return 1.0 if flee_stamina > 0.0 else 0.45

# Calm prey: a hunter coming for it sends it running. True while it runs.
func flee_hunter(delta: float) -> bool:
	var h = chasing_hunter(300.0)
	if h == null or is_enrolled():
		flee_pace(delta, false)
		return false
	var away = (global_position - h.global_position).normalized()
	away = away.rotated(sin(anim_timer * 5.0 + weave_phase) * 0.5)
	velocity = away * speed * 0.95 * flee_pace(delta, true)
	if move_and_slide():
		# Pinned on a wall: slide along it
		var n = get_last_slide_collision().get_normal() if get_last_slide_collision() else away
		velocity = n.rotated(PI / 2 * orbit_sign) * speed * 0.8
		move_and_slide()
	face_sprite(velocity, delta, 12.0, idle_face_offset())
	$Sprite2D.scale = Vector2.ONE * base_scale
	$Sprite2D.frame = int(fmod(anim_timer * 12.0, 4.0))
	return true

# Caught by another animal: gone, with only scraps for you
func eaten_by(hunter: Node2D):
	if dead:
		return
	dead = true
	SoundManager.play_kill(body_material(), false)
	drop_biomass(0.4)
	spawn_death_particles()
	HitFX.kill_marks(get_parent(), global_position, species_burst_color(), body_material(), $CollisionShape2D.shape.radius * absf(scale.x))
	# Dragged into the hunter's jaws as it goes limp
	spawn_corpse(hunter)
	enemy_died.emit()
	queue_free()
