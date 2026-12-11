# Player.gd
extends CharacterBody2D

signal health_changed(health, max_health)
signal stats_changed(dna, keys)
signal dna_changed(current_dna, max_dna, level)
signal elements_changed(elements, growable)
signal dash_updated(current_cooldown, max_cooldown)
signal discharge_updated(current_cooldown, max_cooldown)
signal player_died
signal creature_changed(character_name, clade, color)

@export var max_health: int = 6
@export var health: int = 6

# Base stats (Scaled for 1080p)
@export var speed: float = 390.0
@export var damage: float = 3.5
@export var fire_delay: float = 0.28
@export var range_lifetime: float = 0.85
@export var shot_speed: float = 720.0

# Organism Evolution & Inventory
var dna_biomass: int = 0 # old coin count; unused since the shop was removed
var keys: int = 0
var evolution_choices: Array = [] # Tracks chosen path index per floor [0 or 1, ...]
var kills: int = 0 # animals eaten this run (Enemy.die), shown at game over
var evolution_history: Array = [] # [{ "floor": 1, "title": "...", "clade": "...", "choice": 0 }]

# Active Creature State (Transforms on every floor into a distinct character)
var current_character_id: String = ""
var current_character_name: String = ""
var current_character_clade: String = ""
var current_living_example: String = ""
var current_modulate: Color = Color(0.0, 0.95, 1.0)
var current_accessory: String = "cilia"
# Per-lineage art: assets/lineages/<id>_sheet.png (4 frames of 256px, facing up).
# The default player_sheet.png needs a -90 degree turn; lineage sheets need +90.
var default_texture: Texture2D = null
var has_lineage_art: bool = false
# Forms drawn and animated in code (PlayerBody.gd); the sheet is only a fallback
const PlayerBody = preload("res://PlayerBody.gd")
const BODY_ART_SCALE := 1.35
var body_art: Node2D = null
var heading_offset: float = -PI/2
var current_attack_type: String = "single"
# Weapon style from data/Lineages.gd WEAPONS (ranged projectile or melee swing)
var current_weapon: String = "vesicle"
var current_weapon_name: String = "Engulf (phagocytosis)"
var melee_arc_bonus: float = 0.0
var current_tear_perks: Dictionary = {}
var current_dash_perks: Dictionary = {}
var current_passive: String = "none"
var vision: int = 1 # 1-10, see Lineages.VISION; Main.gd passes it to VisionFog
var sense: int = 1 # 1-10, best non-visual sense, see Lineages.SENSES
# How close animals must come before they notice you (Lineages.STEALTH times
# the Cryptic Colouring adaptation); see notice_mult()
var stealth: float = 1.0
var cloak_time: float = 0.0 # ink, smoke or a camouflage dash: hard to see
var sense_kind: String = ""
# Every non-visual sense the form has, {name: 1-10} (Lineages.SENSE_PROFILES);
# the best one also takes the +sense bonuses. SenseHints.gd turns each into its own effect.
var sense_profile: Dictionary = {}

# The current form's own stats; recompute_stats() adds items and adaptations
var form_stats: Dictionary = {}
# Flat bonuses from treasure items and refines, kept through evolution
var flat_damage: float = 0.0
var flat_speed: float = 0.0
var flat_fire: float = 0.0
var item_fire_mult: float = 1.0
var item_triple: bool = false
# Treasure-room finds (data/Items.gd), in the order found
var items = preload("res://data/Items.gd")
var items_found: Array = []
var stun_chance: float = 0.0 # Enemy.take_damage stuns this share of hits
var photo_interval: float = 0.0 # stolen chloroplasts: seconds per half heart
var photo_timer: float = 0.0
var ink_on_hurt: float = 0.0
var decompose: bool = false # kills burst into a harmful cloud (Enemy.die)
var alarm_freeze: float = 0.0 # kills freeze animals nearby (Enemy.die)
var ram_mult: float = 0.0 # dashing hits animals for this x damage
var ram_hit: Array = [] # animals already rammed this dash
var paralyse: bool = false # spine pricks stun

# Adaptations (data/Adaptations.gd) stack and survive evolution. Eating prey
# leaves the elements its body was made of (data/Biominerals.gd), which you
# spend on the GROW screen to build hard parts and body chemistry.
var adaptations = preload("res://data/Adaptations.gd")
var biominerals = preload("res://data/Biominerals.gd")
var elements: Dictionary = {} # "Ca" -> amount eaten and not yet spent
var growable_count: int = 0
var elements_eaten: float = 0.0 # everything eaten this run (Well Fed challenge)
var biomass: float = 0.0
var adapt_level: int = 0
var adapt_pending: bool = false
var adaptations_taken: Dictionary = {} # id -> times taken
var range_mult: float = 1.0
var biomass_mult: float = 1.0
var armour: int = 0
var regen_on_clear: int = 0
var autotomy: bool = false # shed the first hit after each cleared room
var autotomy_ready: bool = false
var iframe_bonus: float = 0.0 # extra untouchable time on dash or escape
var crit_chance: float = 0.0 # Enemy.take_damage doubles this share of hits
# Kinds of animal sketched from life this run (rooms/FieldSketch.gd): hit harder
var sketched: Dictionary = {}
var symbionts: float = 0.0 # each stack heals half a heart per 12 biomass
var symbiont_meter: float = 0.0
var thorns: float = 0.0 # enemies pressing against you take this x damage
var zap_power: float = 0.0
# Snared by velvet-worm slime or slowed by venom (Enemy.gd)
var slow_timer: float = 0.0
var slow_mult: float = 1.0

# Passive timer
var regen_timer: float = 0.0
var regen_interval: float = 8.0

# Where the creature faces: the aim while attacking, else where it moves.
# Kept when standing still, so it doesn't snap back to pointing up.
var face_dir: Vector2 = Vector2.UP
var aim_hold: float = 0.0

# Tear counter for burst cadences
var shot_counter: int = 0
# Shot feel: a short shove backwards and a squash that lasts a few frames
var recoil_velocity: Vector2 = Vector2.ZERO
# Walking speed, eased toward the stick (see ACCEL_TIME)
var walk_velocity: Vector2 = Vector2.ZERO
const ACCEL_TIME := 0.06
const STOP_TIME := 0.045
var shot_kick: float = 0.0
const HitFX = preload("res://HitFX.gd")
const InkCloud = preload("res://rooms/InkCloud.gd")
const Difficulty = preload("res://data/Difficulty.gd")
const TearScript = preload("res://Tear.gd")

# Bio-Hydro Dash
var is_dashing: bool = false
var escape_style: String = "dart" # Lineages.ESCAPES: forms that can't dash
var rooted_time: float = 0.0 # holding still during a withdraw/bristle escape
var dash_timer: float = 0.0
var dash_duration: float = 0.22
var dash_speed: float = 900.0
var dash_direction: Vector2 = Vector2.UP
var dash_cooldown: float = 0.0
var max_dash_cooldown: float = 0.9

# Bio-Electric Discharge (Replaces legacy bombs with tactical ability)
var discharge_cooldown: float = 0.0
var max_discharge_cooldown: float = 4.5
var discharge_radius: float = 290.0

# Visual animation & cooldowns
var swim_time: float = 0.0
var shoot_cooldown: float = 0.0
var invincibility_time: float = 0.0
var door_cooldown: float = 0.0

# Preloads
var tear_scene = preload("res://Tear.tscn")
var melee_swing_script = preload("res://MeleeSwing.gd")

# Playable forms live in data/Lineages.gd, keyed by the path of evolution choices
var lineages = preload("res://data/Lineages.gd")
var codex = preload("res://data/Codex.gd")

func _ready():
    add_to_group("player")
    var start_form = lineages.get_form("")
    apply_form(start_form)
    codex.discover(start_form.id)
    call_deferred("emit_all_signals")

func emit_all_signals():
    health_changed.emit(health, max_health)
    stats_changed.emit(dna_biomass, keys)
    emit_biomass()
    dash_updated.emit(dash_cooldown, max_dash_cooldown)
    discharge_updated.emit(discharge_cooldown, max_discharge_cooldown)
    creature_changed.emit(current_character_name, current_character_clade, current_modulate)

# Physics interpolation draws the player between its last two physics ticks.
# Godot has no 2D getter for that drawn position, so keep the previous tick's
# and blend the same way; the vision fog centres on it.
var prev_tick_position: Vector2 = Vector2.ZERO

func drawn_position() -> Vector2:
    if not is_physics_interpolated_and_enabled():
        return global_position
    return prev_tick_position.lerp(global_position, Engine.get_physics_interpolation_fraction())

func _notification(what: int):
    if what == NOTIFICATION_RESET_PHYSICS_INTERPOLATION:
        prev_tick_position = global_position

func _physics_process(delta: float):
    prev_tick_position = global_position
    # Dynamic redraw for animated creature anatomical accessories
    queue_redraw()

    # Cooldowns
    if shoot_cooldown > 0:
        shoot_cooldown -= delta
        
    if dash_cooldown > 0:
        dash_cooldown -= delta
        dash_updated.emit(dash_cooldown, max_dash_cooldown)
        
    if discharge_cooldown > 0:
        discharge_cooldown = max(0.0, discharge_cooldown - delta)
        discharge_updated.emit(discharge_cooldown, max_discharge_cooldown)
        
    if rooted_time > 0:
        rooted_time -= delta
    if cloak_time > 0:
        cloak_time -= delta
    if bite_chain_time > 0:
        bite_chain_time -= delta
    if filter_hold > 0.0 or filter_open > 0.0:
        filter_tick(delta)
    if fan_twist == "shed" and not autotomy_ready:
        arm_regrow += delta
        if arm_regrow >= ARM_REGROW_TIME:
            arm_regrow = 0.0
            autotomy_ready = true
            popup_text(global_position, "ARM REGROWN", Color(1.0, 0.8, 0.5))
    if slow_timer > 0:
        slow_timer -= delta
    # Spiny bodies (the spines weapon or the Defensive Spines adaptation)
    # hurt whatever presses against them
    if current_weapon == "spines" or thorns > 0.0:
        spine_aura_timer -= delta
        if spine_aura_timer <= 0.0:
            spine_aura_timer = 0.5
            var prick = damage * ((0.4 if current_weapon == "spines" else 0.0) + 0.3 * thorns)
            for e in get_tree().get_nodes_in_group("enemies"):
                if is_instance_valid(e) and reach_dist(e, global_position) < body_radius(e, 30.0) + 55.0:
                    e.take_damage(prick)
                    # Tetrodotoxin: the prick shuts its nerves down for a moment
                    if paralyse and is_instance_valid(e) and e.has_method("apply_stun"):
                        e.apply_stun(0.8)

    # Stolen chloroplasts: slow, steady healing from sunlight
    if photo_interval > 0.0 and health < max_health:
        photo_timer += delta
        if photo_timer >= photo_interval:
            photo_timer = 0.0
            heal(1)
            popup_text(global_position, "+½ ♥", Color(0.55, 0.95, 0.45))

    if cover_time > 0.0:
        cover_time -= delta
    if shoal_time > 0.0:
        shoal_time -= delta
    # Ambush hunters: a while hidden in growth readies a strike, which keeps
    # for a moment after you burst out
    if cover_time > 0.0:
        cover_hidden += delta
        if cover_hidden > 0.8 and is_ambusher():
            if ambush_ready <= 0.0:
                # Tell the player the strike is ready, once per wait
                popup_text(global_position + Vector2(0, -70), "POISED", Color(1.0, 0.8, 0.4))
            ambush_ready = 1.0
    else:
        cover_hidden = 0.0
        ambush_ready = max(0.0, ambush_ready - delta)
    if slime_cd > 0.0:
        slime_cd -= delta
    if prick_cd > 0.0:
        prick_cd -= delta
    if invincibility_time > 0:
        invincibility_time -= delta
        $Sprite2D.visible = sin(invincibility_time * 32.0) > 0.0
    else:
        $Sprite2D.visible = true
        
    if door_cooldown > 0:
        door_cooldown -= delta

    # Passive cellular oxygen regeneration (Tiktaalik, Diplocaulus)
    if current_passive == "regen" and health < max_health:
        regen_timer += delta
        if regen_timer >= regen_interval:
            regen_timer = 0.0
            heal(1)

    # Passive tear reflection (Prismatic Bastion Ammonite)
    if current_passive == "damage_reduction_plus_reflect":
        var enemy_tears = get_tree().get_nodes_in_group("enemy_tears")
        for tear in enemy_tears:
            if is_instance_valid(tear) and global_position.distance_to(tear.global_position) < 65.0:
                if not tear.get_meta("reflected", false):
                    tear.set_meta("reflected", true)
                    tear.is_enemy_tear = false
                    tear.remove_from_group("enemy_tears")
                    tear.add_to_group("tears")
                    tear.collision_layer = 8
                    tear.collision_mask = 2 + 4
                    tear.direction = -tear.direction
                    tear.velocity = tear.direction * tear.speed * 1.2
                    if tear.has_node("Sprite2D"):
                        tear.get_node("Sprite2D").modulate = Color(0.3, 1.2, 1.5)

    # 1. Movement & Bio-Hydro Dash
    var move_dir = Vector2.ZERO
    move_dir.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
    move_dir.y = Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
    
    if move_dir != Vector2.ZERO:
        dash_direction = move_dir.normalized()

    # Latched on (lampreys): the dash button lets go
    if latch_on != null and Input.is_action_just_pressed("dash"):
        end_latch()
    # Trigger Bio-Dash (Spacebar / Shift / Right-Click)
    if (Input.is_action_just_pressed("dash") or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) and dash_cooldown <= 0 and not is_dashing:
        perform_bio_dash()

    # Trigger Bio-Electric Discharge (E / Q / Middle-Click)
    if (Input.is_action_just_pressed("discharge") or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)) and discharge_cooldown <= 0:
        perform_bio_discharge()

    if is_dashing:
        dash_timer -= delta
        velocity = dash_direction * (lineages.ESCAPE_STYLES.crawl.speed if escape_style == "crawl" else dash_speed)
        move_and_slide()
        if escape_style != "crawl":
            spawn_dash_particles()
        
        # Slipstream shockwave
        if current_dash_perks.get("slipstream", false):
            var enemies = get_tree().get_nodes_in_group("enemies")
            for e in enemies:
                if is_instance_valid(e) and reach_dist(e, global_position) < 120.0:
                    var push = (e.global_position - global_position).normalized()
                    if e.has_method("apply_knockback"):
                        e.apply_knockback(push * 420.0, 0.25)

        # Bony head shield: ram each animal once per dash
        if ram_mult > 0.0:
            for e in get_tree().get_nodes_in_group("enemies"):
                if is_instance_valid(e) and not ram_hit.has(e) and reach_dist(e, global_position) < body_radius(e, 30.0) + 40.0:
                    ram_hit.append(e)
                    e.take_damage(damage * ram_mult)
                    HitFX.impact(get_parent(), e.global_position, dash_direction, Color(0.95, 0.85, 0.6), 1.4)
                    if is_instance_valid(e) and e.has_method("apply_knockback"):
                        e.apply_knockback(dash_direction * 380.0, 0.3)

        # Lampreys fasten onto a bigger animal with their sucker mouth
        if is_latcher() and latch_cd <= 0.0 and latch_on == null:
            for e in get_tree().get_nodes_in_group("enemies"):
                if is_instance_valid(e) and not e.get("dead") and not (e.has_method("is_boss") and e.is_boss()) \
                        and reach_dist(e, global_position) < body_radius(e, 30.0) + 42.0:
                    start_latch(e)
                    break

        # Contact dash damage (Bastion, Arthropleura, Scolopendra, Roller Titan)
        var slam_dmg = current_dash_perks.get("slam_damage", 0.0)
        if slam_dmg > 0:
            var enemies = get_tree().get_nodes_in_group("enemies")
            for e in enemies:
                if is_instance_valid(e) and reach_dist(e, global_position) < 100.0:
                    if e.has_method("take_damage"):
                        e.take_damage(slam_dmg)

        # Poison acid slime trail (Eurypterid, Pulmonoscorpius, Plague Scorpion)
        if current_dash_perks.get("poison_trail", false) and randf() < 0.35:
            spawn_dash_acid_pool()

        if dash_timer <= 0:
            is_dashing = false
            # Come out of the dash still moving, not from a standstill
            walk_velocity = dash_direction * speed
    else:
        var slowed = slow_mult if slow_timer > 0 else 1.0
        var want = Vector2.ZERO if rooted_time > 0 else move_dir.normalized() * speed * slowed
        if rooted_time > 0:
            walk_velocity = Vector2.ZERO
        else:
            # A short ramp instead of instant on/off: full speed in about
            # 0.06 s, stopped or turned round in about 0.045 s. Enough to give
            # the body weight (and the legs and fins a clean start), too short
            # to feel slow to dodge.
            var reverse = want.length_squared() < 1.0 or want.dot(walk_velocity) < 0.0
            var rate = speed / (STOP_TIME if reverse else ACCEL_TIME)
            walk_velocity = walk_velocity.move_toward(want, rate * delta)
        velocity = walk_velocity + recoil_velocity
        move_and_slide()
    recoil_velocity = recoil_velocity.move_toward(Vector2.ZERO, delta * 900.0)
    if latch_cd > 0.0:
        latch_cd -= delta
    if latch_on != null:
        process_latch(delta)

    # Dynamic Swimming Squash & Stretch + Multi-Frame Cilia Animation
    var prev_scale: Vector2 = $Sprite2D.scale
    if rooted_time > 0:
        # Hunkered down during an escape: drawn small and still (withdraw)
        # or puffed up (bristle, tubules)
        var hunker = 0.72 if escape_style == "withdraw" else 1.2
        $Sprite2D.scale = $Sprite2D.scale.lerp(Vector2(hunker, hunker), min(1.0, delta * 20.0))
    elif move_dir != Vector2.ZERO:
        swim_time += delta * 11.0
        # Drawn bodies animate their own limbs, so they only flex a little
        var flex = 0.04 if body_art and body_art.visible else 0.15
        var stretch_x = 1.0 + sin(swim_time) * flex
        var stretch_y = 1.0 - sin(swim_time) * flex
        $Sprite2D.scale = Vector2(stretch_x, stretch_y)
        $Sprite2D.frame = int(fmod(swim_time, 4.0))
    else:
        swim_time += delta * 3.5
        var pulse = 1.0 + sin(swim_time) * (0.015 if body_art and body_art.visible else 0.06)
        $Sprite2D.scale = Vector2(pulse, pulse)
        $Sprite2D.frame = int(fmod(swim_time, 4.0))
    # Recoil squash on top of the swim animation, so it is seen for more than a frame
    # Drawn bodies get only a light kick: PlayerBody animates the strike itself
    var kick = 0.35 if body_art and body_art.visible else 1.0
    if shot_kick > 0.0:
        $Sprite2D.scale *= Vector2(1.0 + 0.22 * shot_kick * kick, 1.0 - 0.18 * shot_kick * kick)
        shot_kick = max(0.0, shot_kick - delta / 0.12)
    if body_art and body_art.visible:
        # Ease between swimming, idling and hunkering instead of snapping
        $Sprite2D.scale = prev_scale.lerp($Sprite2D.scale, 1.0 - exp(-delta * 18.0))

    # Face the aim while attacking, otherwise the way we swim
    if aim_hold > 0:
        aim_hold -= delta
    elif move_dir != Vector2.ZERO and rooted_time <= 0:
        face_dir = move_dir.normalized()
    if not is_dashing:
        $Sprite2D.rotation = lerp_angle($Sprite2D.rotation, face_dir.angle() + heading_offset, delta * (16.0 if aim_hold > 0 else 9.0))

    # 2. Shooting: 8-Direction Keyboard + Mouse Aim
    handle_shooting()

func _draw():
    # Render rich creature anatomical accessories that physically animate with swimming
    if has_lineage_art:
        return
    var t = swim_time
    
    match current_accessory:
        "fin":
            var fin_col = current_modulate * Color(1.2, 1.2, 1.2, 0.85)
            # Dorsal fin
            var fin_pts = PackedVector2Array([
                Vector2(-6, -26), Vector2(0, -42 - sin(t * 8.0) * 4.0), Vector2(6, -26)
            ])
            draw_colored_polygon(fin_pts, fin_col)
            # Caudal tail
            var tail_pts = PackedVector2Array([
                Vector2(-14, 26), Vector2(0, 20), Vector2(14, 26), Vector2(0, 42 + sin(t * 10.0) * 6.0)
            ])
            draw_colored_polygon(tail_pts, fin_col)
            
        "carapace":
            var shell_col = current_modulate * Color(0.8, 0.8, 0.8, 0.9)
            for r in [18.0, 24.0, 30.0]:
                draw_arc(Vector2.ZERO, r, -PI * 0.7, PI * 0.7, 12, shell_col, 3.0, true)
            # Lateral spines
            draw_line(Vector2(-26, -10), Vector2(-38, -16), shell_col, 3.0, true)
            draw_line(Vector2(26, -10), Vector2(38, -16), shell_col, 3.0, true)
            draw_line(Vector2(-28, 10), Vector2(-42, 14), shell_col, 3.0, true)
            draw_line(Vector2(28, 10), Vector2(42, 14), shell_col, 3.0, true)
            
        "tentacles":
            var tent_col = current_modulate * Color(1.3, 1.1, 1.4, 0.85)
            for i in range(6):
                var base_angle = (float(i) / 6.0) * TAU
                var start = Vector2(cos(base_angle), sin(base_angle)) * 22.0
                var mid = start + Vector2(cos(base_angle + sin(t * 6.0 + i) * 0.5), sin(base_angle + sin(t * 6.0 + i) * 0.5)) * 18.0
                var tip = mid + Vector2(cos(base_angle + cos(t * 8.0 + i) * 0.7), sin(base_angle + cos(t * 8.0 + i) * 0.7)) * 14.0
                draw_polyline(PackedVector2Array([start, mid, tip]), tent_col, 3.0, true)
                draw_circle(tip, 2.5, Color.WHITE, true, -1.0, true)
                
        "shell":
            var shell_col = current_modulate * Color(1.1, 1.0, 0.8, 0.9)
            draw_arc(Vector2.ZERO, 32.0, 0, TAU, 24, shell_col, 4.0, true)
            draw_arc(Vector2(-6, 2), 22.0, 0, TAU * 0.85, 20, shell_col * 0.85, 3.0, true)
            draw_arc(Vector2(-10, 4), 14.0, 0, TAU * 0.75, 16, shell_col * 0.7, 2.5, true)
            
        "wings":
            var wing_col = Color(0.3, 0.95, 1.0, 0.65)
            var flutter = sin(t * 24.0) * 12.0
            draw_line(Vector2(-16, -6), Vector2(-54, -28 + flutter), wing_col, 3.0, true)
            draw_line(Vector2(-16, 6), Vector2(-48, 18 - flutter), wing_col, 2.5, true)
            draw_line(Vector2(16, -6), Vector2(54, -28 + flutter), wing_col, 3.0, true)
            draw_line(Vector2(16, 6), Vector2(48, 18 - flutter), wing_col, 2.5, true)
            
        "stinger":
            var sting_col = current_modulate * Color(0.9, 1.2, 0.8, 0.95)
            var p1 = Vector2(0, 24)
            var p2 = Vector2(sin(t * 5.0) * 6.0, 38)
            var p3 = Vector2(sin(t * 5.0) * 10.0, 52)
            var p4 = Vector2(sin(t * 5.0) * 8.0, 62)
            draw_polyline(PackedVector2Array([p1, p2, p3, p4]), sting_col, 5.0, true)
            draw_circle(p4, 5.5, Color(0.4, 1.0, 0.2, 1.0), true, -1.0, true)
            draw_line(p4, p4 + Vector2(4, -8), Color.WHITE, 2.0, true)
            
        "horns":
            var horn_col = current_modulate * Color(1.1, 1.2, 1.0, 0.9)
            var left_horn = PackedVector2Array([
                Vector2(-16, -14), Vector2(-55, -2), Vector2(-22, 16)
            ])
            var right_horn = PackedVector2Array([
                Vector2(16, -14), Vector2(55, -2), Vector2(22, 16)
            ])
            draw_colored_polygon(left_horn, horn_col)
            draw_colored_polygon(right_horn, horn_col)
            
        "scythe":
            var scythe_col = current_modulate * Color(1.3, 0.8, 1.2, 0.95)
            draw_arc(Vector2(-26, -14), 22.0, -PI*0.8, -PI*0.2, 12, scythe_col, 4.0, true)
            draw_line(Vector2(-44, -26), Vector2(-36, -34), Color.WHITE, 2.0, true)
            draw_arc(Vector2(26, -14), 22.0, -PI*0.8, -PI*0.2, 12, scythe_col, 4.0, true)
            draw_line(Vector2(44, -26), Vector2(36, -34), Color.WHITE, 2.0, true)
            
        "clubs":
            var club_col = Color(1.0, 0.2, 0.6, 0.95)
            var p_l = Vector2(-22, -24 + sin(t * 8.0) * 4.0)
            var p_r = Vector2(22, -24 + sin(t * 8.0) * 4.0)
            draw_line(Vector2(-14, -10), p_l, club_col, 5.0, true)
            draw_line(Vector2(14, -10), p_r, club_col, 5.0, true)
            draw_circle(p_l, 7.0, Color(1.0, 0.9, 0.2), true, -1.0, true)
            draw_circle(p_r, 7.0, Color(1.0, 0.9, 0.2), true, -1.0, true)
            
        _:
            var cilia_col = current_modulate * Color(1.0, 1.0, 1.0, 0.5)
            for i in range(12):
                var a = (float(i) / 12.0) * TAU
                var p1 = Vector2(cos(a), sin(a)) * 26.0
                var p2 = p1 + Vector2(cos(a + sin(t * 7.0 + i) * 0.4), sin(a + sin(t * 7.0 + i) * 0.4)) * 9.0
                draw_line(p1, p2, cilia_col, 2.0, true)

func perform_bio_dash():
    if escape_style != "dart":
        perform_escape()
        return
    is_dashing = true
    dash_timer = dash_duration
    dash_cooldown = max_dash_cooldown
    ram_hit.clear()
    
    var iframe_dur = current_dash_perks.get("invulnerable_duration", 0.28) + iframe_bonus
    invincibility_time = iframe_dur
    
    SoundManager.play_sfx("dash")
    
    # Camouflage active stealth (Phantom Cuttlefish)
    if current_dash_perks.get("camouflage", false):
        hide_from_animals(1.5)
        $Sprite2D.modulate.a = 0.25
        var tw = create_tween()
        tw.tween_interval(1.5)
        tw.tween_property($Sprite2D, "modulate:a", 1.0, 0.3)
    
    # Seismic Room Quake (Scolopendra Earth-Crusher)
    if current_dash_perks.get("seismic", false):
        var enemies = get_tree().get_nodes_in_group("enemies")
        for e in enemies:
            if is_instance_valid(e) and e.has_method("apply_stun"):
                e.apply_stun(2.0)
        var main = get_tree().get_first_node_in_group("main")
        if main and main.has_method("shake_camera"):
            main.shake_camera(18.0)
        SoundManager.play_sfx("explosion", 0.8, 3.0)

    # Cavitation Burst (Mantis, Stomatopod Supernova)
    if current_dash_perks.get("cavitation_burst", false):
        var enemies = get_tree().get_nodes_in_group("enemies")
        for e in enemies:
            if is_instance_valid(e) and reach_dist(e, global_position) < 160.0:
                if e.has_method("take_damage"):
                    e.take_damage(12.0)
                if e.has_method("apply_stun"):
                    e.apply_stun(1.5)
        SoundManager.play_sfx("explosion", 1.4, 2.0)
        var main = get_tree().get_first_node_in_group("main")
        if main and main.has_method("shake_camera"):
            main.shake_camera(12.0)

    # Smoke / Ink Cloud (Abyssal Kraken Squid, Architeuthis Void Squid)
    if current_dash_perks.get("smoke_cloud", false):
        spawn_dash_smoke_cloud()

    # Web Snare (Trapdoor Silk Reaper)
    if current_dash_perks.get("web_snare", false):
        spawn_dash_web_snare()

    # Rolling Boulder (Ironclad Roller Titan)
    if current_dash_perks.get("rolling_boulder", false):
        invincibility_time = max(invincibility_time, dash_duration + 0.15)
        var tw = create_tween()
        tw.tween_property($Sprite2D, "rotation", $Sprite2D.rotation + TAU * 2.0, dash_duration)

    $Sprite2D.scale = Vector2(1.45, 0.65)
    $Sprite2D.rotation = dash_direction.angle() + heading_offset
    face_dir = dash_direction
    aim_hold = 0.0

# The dash button for forms that can't dart (see Lineages.ESCAPES): a clam
# clamps shut, an urchin raises its spines, a sea cucumber throws sticky
# threads, a sea hare inks.
func perform_escape():
    var st: Dictionary = lineages.ESCAPE_STYLES[escape_style]
    if escape_style == "crawl":
        # Let go of the sea floor and scramble off on the arms: a short,
        # slow dart in the stick direction, dragging the stalk
        is_dashing = true
        dash_timer = st.time
        dash_cooldown = max_dash_cooldown
        ram_hit.clear()
        invincibility_time = max(invincibility_time, st.invulnerable + iframe_bonus)
        SoundManager.play_sfx("dash", 0.6)
        face_dir = dash_direction
        aim_hold = 0.0
        return
    dash_cooldown = max_dash_cooldown
    invincibility_time = max(invincibility_time, st.invulnerable + iframe_bonus)
    rooted_time = st.rooted
    SoundManager.play_sfx("dash", 0.7)
    var radius: float = st.get("radius", 0.0)
    var hit: float = damage * st.get("damage", 0.0) + current_dash_perks.get("slam_damage", 0.0)
    # Ramming items (Bony Head Shield) work through the escape too: the
    # spines, shell or clamp-down jolt everything close by
    if ram_mult > 0.0:
        hit += damage * ram_mult
        radius = max(radius, 120.0)
    for e in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(e) or reach_dist(e, global_position) > radius:
            continue
        if hit > 0 and e.has_method("take_damage"):
            e.take_damage(hit)
        if not is_instance_valid(e):
            continue
        if st.has("knockback") and e.has_method("apply_knockback"):
            e.apply_knockback((e.global_position - global_position).normalized() * st.knockback, 0.3)
        if st.has("stun") and e.has_method("apply_stun"):
            e.apply_stun(st.stun)
    match escape_style:
        "withdraw":
            spawn_escape_ring(radius, current_modulate)
        "bristle":
            spawn_escape_ring(radius, Color(1.0, 0.85, 0.6))
        "tubules":
            spawn_dash_web_snare()
            spawn_escape_ring(radius, Color(1.0, 1.0, 0.9))
        "ink":
            spawn_dash_smoke_cloud()
            $Sprite2D.modulate.a = 0.35
            var tw = create_tween()
            tw.tween_interval(1.2)
            tw.tween_property($Sprite2D, "modulate:a", 1.0, 0.3)

# What the dash button says for this form (DASH, HIDE, SPINE, STICK, INK)
func dash_label() -> String:
    return lineages.ESCAPE_STYLES[escape_style].label if escape_style != "dart" else "DASH"

func spawn_escape_ring(radius: float, col: Color):
    var ring = Line2D.new()
    ring.width = 4.0
    ring.default_color = col
    var pts = PackedVector2Array()
    for i in range(25):
        var a = (float(i) / 24.0) * TAU
        pts.append(Vector2(cos(a), sin(a)) * 12.0)
    ring.points = pts
    ring.position = global_position
    get_parent().add_child(ring)
    var tw = ring.create_tween()
    tw.set_parallel(true)
    tw.tween_property(ring, "scale", Vector2.ONE * (radius / 12.0), 0.25)
    tw.tween_property(ring, "modulate:a", 0.0, 0.25)
    tw.chain().tween_callback(ring.queue_free)

# Multiplier on how close animals must come to notice you (Enemy.process_mood).
# Most animals spot movement first, so holding still helps; so does hiding in
# a shell or behind ink.
# Seconds left hidden in a patch of growth (Cover.gd refreshes it)
var cover_time: float = 0.0
# Species that bit you and learned you taste foul (Enemy.taste_player)
var avoided_by: Dictionary = {}
const DISTASTEFUL = ["millipede", "nudibranch", "sea_slug_line"]
var _distasteful_form: String = "?"
var _distasteful: bool = false

var _snail_form: String = "?"
var _snail: bool = false

func is_snail() -> bool:
    if _snail_form != current_character_id:
        _snail_form = current_character_id
        _snail = preload("res://data/Reproduction.gd").ancestry(current_character_id).has("sea_snail")
    return _snail

func is_distasteful() -> bool:
    if _distasteful_form != current_character_id:
        _distasteful_form = current_character_id
        var line: Array = preload("res://data/Reproduction.gd").ancestry(current_character_id)
        _distasteful = DISTASTEFUL.any(func(c): return line.has(c))
    return _distasteful
# Shell crushers: ratfish grind shellfish with tooth plates, horseshoe crabs
# crack clams between the spiny bases of their legs. Armour and rolled-up
# trilobites don't stop them (Enemy.take_damage, Enemy.armour_blocks).
const CRUSHERS = ["chimaera", "horseshoe_crab", "mantis_shrimp_line"]
var _crusher_form := "?"
var _crusher := false

func is_crusher() -> bool:
    if _crusher_form != current_character_id:
        _crusher_form = current_character_id
        var line: Array = preload("res://data/Reproduction.gd").ancestry(current_character_id)
        _crusher = CRUSHERS.any(func(c): return line.has(c))
    return _crusher

# Lampreys (and their sea and pouched kin) dash onto another animal and
# hang on by the toothed sucker of their mouth, rasping a wound and feeding
# on blood and flesh. Fossil lampreys like Priscomyzon (360 million years
# old) already had the sucker. Hanging on, the host can't bite you: it
# thrashes about with you on its flank. Dash again to let go.
const LATCHERS = ["lamprey"]
const LATCH_TIME := 3.2
const LATCH_TICK := 0.5
var latch_on: Node2D = null
var latch_offset: Vector2 = Vector2.ZERO
var latch_time: float = 0.0
var latch_tick: float = 0.0
var latch_cd: float = 0.0
var _latcher_form: String = "?"
var _latcher: bool = false

func is_latcher() -> bool:
    if _latcher_form != current_character_id:
        _latcher_form = current_character_id
        var line: Array = preload("res://data/Reproduction.gd").ancestry(current_character_id)
        _latcher = LATCHERS.any(func(c): return line.has(c))
    return _latcher

func start_latch(e: Node2D):
    latch_on = e
    latch_time = LATCH_TIME
    latch_tick = LATCH_TICK
    var off = global_position - e.global_position
    latch_offset = off.normalized() * max(10.0, body_radius(e, 30.0) * 0.85) if off.length() > 0.1 else Vector2(body_radius(e, 30.0) * 0.85, 0)
    is_dashing = false
    dash_timer = 0.0
    walk_velocity = Vector2.ZERO
    popup_text(global_position + Vector2(0, -60), "LATCHED", Color(1.0, 0.6, 0.5))
    SoundManager.play_sfx("atk_bite", 0.8, -4.0)
    if e.has_method("become_hostile"):
        e.become_hostile()
    var m = get_tree().get_first_node_in_group("main")
    if m and m.has_method("note_behaviour"):
        m.note_behaviour("latch", global_position)

func end_latch():
    latch_on = null
    latch_cd = 1.2

func process_latch(delta: float):
    var e = latch_on
    if not is_instance_valid(e) or e.get("dead") or health <= 0:
        end_latch()
        return
    latch_time -= delta
    if latch_time <= 0.0:
        end_latch()
        return
    # Hanging on: carried along wherever it goes
    global_position = e.global_position + latch_offset
    velocity = Vector2.ZERO
    walk_velocity = Vector2.ZERO
    latch_tick -= delta
    if latch_tick <= 0.0:
        latch_tick = LATCH_TICK
        e.take_damage(damage * 0.45)
        HitFX.impact(get_parent(), e.global_position + latch_offset * 0.9, -latch_offset.normalized(), Color(0.7, 0.2, 0.15), 0.6)
        if randf() < 0.3:
            var orb = load("res://BiomassOrb.gd").new()
            orb.value = 0.03
            orb.element = "Fe" # blood
            orb.position = get_parent().to_local(global_position)
            get_parent().add_child(orb)

# Hagfish slime (Enemy.slime_attacker): a hunter that bites you gets a
# mouthful of slime that clogs its gills, and reels off gagging
const SLIMERS = ["hagfish"]
const SLIME_COOLDOWN := 6.0
var slime_cd: float = 0.0
var _slimer_form := "?"
var _slimer := false

func is_slimer() -> bool:
    if _slimer_form != current_character_id:
        _slimer_form = current_character_id
        var line: Array = preload("res://data/Reproduction.gd").ancestry(current_character_id)
        _slimer = SLIMERS.any(func(c): return line.has(c))
    return _slimer
var shoal_time: float = 0.0 # among a shoal of your own kind (Enemy.KIN)
var cover_hidden: float = 0.0 # seconds in cover so far
var ambush_ready: float = 0.0 # a strike from hiding is ready (ambush lineages)
const AMBUSHERS = ["octopus_line", "scorpion", "mantis_shrimp_line"]
var _ambusher_form := ""
var _ambusher := false

func is_ambusher() -> bool:
    if current_character_id != _ambusher_form:
        _ambusher_form = current_character_id
        var line: Array = preload("res://data/Reproduction.gd").ancestry(current_character_id)
        _ambusher = AMBUSHERS.any(func(c): return line.has(c))
    return _ambusher

# Spent on the first blow that lands
func take_ambush() -> bool:
    if ambush_ready <= 0.0:
        return false
    ambush_ready = 0.0
    cover_hidden = 0.0
    return true

func notice_mult() -> float:
    var m = stealth
    if cover_time > 0.0:
        m *= preload("res://Cover.gd").HIDE
    if shoal_time > 0.0:
        m *= 0.6 # one face in the crowd
    if velocity.length() < 20.0:
        m *= 0.7
    if rooted_time > 0:
        m *= 0.5
    if cloak_time > 0:
        m *= 0.3
    return m

# Ink, smoke or a sudden change of colour: animals close by lose track of you
func hide_from_animals(duration: float):
    cloak_time = max(cloak_time, duration)
    for e in get_tree().get_nodes_in_group("enemies"):
        if is_instance_valid(e) and e.has_method("lose_track") and e.global_position.distance_to(global_position) < 380.0:
            e.lose_track()

func squirt_ink(duration: float):
    hide_from_animals(duration)
    popup_text(global_position, "INK", Color(0.75, 0.7, 0.95))
    var cloud = InkCloud.new()
    cloud.position = global_position
    cloud.radius = 120.0
    cloud.life = max(0.4, duration - 0.6)
    cloud.fade = 0.6
    cloud.hides_animals = false
    get_parent().add_child(cloud)

func spawn_dash_smoke_cloud():
    hide_from_animals(1.2)
    var cloud = Area2D.new()
    cloud.position = global_position
    cloud.collision_layer = 0
    cloud.collision_mask = 2
    
    var col = CollisionShape2D.new()
    var shape = CircleShape2D.new()
    shape.radius = 65.0
    col.shape = shape
    cloud.add_child(col)
    
    var ink = InkCloud.new()
    ink.radius = 90.0
    ink.life = 1.6
    ink.fade = 0.6
    ink.hides_animals = false
    cloud.add_child(ink)
    
    get_parent().add_child(cloud)
    
    var timer_node = Timer.new()
    timer_node.wait_time = 0.35
    timer_node.autostart = true
    cloud.add_child(timer_node)
    timer_node.timeout.connect(func():
        for body in cloud.get_overlapping_bodies():
            if body.is_in_group("enemies"):
                if body.has_method("take_damage"):
                    body.take_damage(2.5)
                if body.has_method("apply_stun") and randf() < 0.4:
                    body.apply_stun(0.8)
    )
    var tw = get_tree().create_timer(3.5)
    tw.timeout.connect(cloud.queue_free)

func spawn_dash_web_snare():
    var web = Area2D.new()
    web.position = global_position
    web.collision_layer = 0
    web.collision_mask = 2
    
    var col = CollisionShape2D.new()
    var shape = CircleShape2D.new()
    shape.radius = 55.0
    col.shape = shape
    web.add_child(col)
    
    # Visual web silk rings
    var line = Line2D.new()
    line.width = 2.0
    line.default_color = Color(0.9, 0.9, 1.0, 0.7)
    var pts = PackedVector2Array()
    for i in range(13):
        var a = (float(i) / 12.0) * TAU
        pts.append(Vector2(cos(a), sin(a)) * 50.0)
    line.points = pts
    web.add_child(line)
    
    get_parent().add_child(web)
    
    var timer_node = Timer.new()
    timer_node.wait_time = 0.25
    timer_node.autostart = true
    web.add_child(timer_node)
    timer_node.timeout.connect(func():
        for body in web.get_overlapping_bodies():
            if body.is_in_group("enemies") and body.has_method("apply_stun"):
                body.apply_stun(1.5)
    )
    var tw = get_tree().create_timer(4.0)
    tw.timeout.connect(web.queue_free)

func spawn_dash_acid_pool():
    var pool = Area2D.new()
    pool.position = global_position
    pool.collision_layer = 0
    pool.collision_mask = 2
    
    var col = CollisionShape2D.new()
    var shape = CircleShape2D.new()
    shape.radius = 45.0
    col.shape = shape
    pool.add_child(col)
    
    var p = CPUParticles2D.new()
    p.amount = 14
    p.lifetime = 1.8
    p.color = Color(0.4, 1.2, 0.1, 0.8)
    p.initial_velocity_min = 5.0
    p.initial_velocity_max = 20.0
    pool.add_child(p)
    
    get_parent().add_child(pool)
    
    var timer_node = Timer.new()
    timer_node.wait_time = 0.3
    timer_node.autostart = true
    pool.add_child(timer_node)
    timer_node.timeout.connect(func():
        for body in pool.get_overlapping_bodies():
            if body.is_in_group("enemies") and body.has_method("take_damage"):
                body.take_damage(2.0)
    )
    var tw = get_tree().create_timer(3.0)
    tw.timeout.connect(pool.queue_free)

func spawn_dash_particles():
    var p = CPUParticles2D.new()
    p.position = global_position
    p.emitting = true
    p.one_shot = true
    p.explosiveness = 0.85
    p.amount = 8
    p.lifetime = 0.25
    p.spread = 60.0
    p.direction = -dash_direction
    p.initial_velocity_min = 40.0
    p.initial_velocity_max = 120.0
    p.scale_amount_min = 2.0
    p.scale_amount_max = 5.5
    p.color = current_modulate * Color(1, 1, 1, 0.75)
    get_parent().add_child(p)
    var tw = get_tree().create_timer(0.3)
    tw.timeout.connect(p.queue_free)

func perform_bio_discharge():
    discharge_cooldown = max_discharge_cooldown
    discharge_updated.emit(discharge_cooldown, max_discharge_cooldown)
    
    SoundManager.play_sfx("zap")
    
    var main = get_tree().get_first_node_in_group("main")
    if main and main.has_method("shake_camera"):
        main.shake_camera(8.0)
        
    spawn_discharge_fx()
    
    # Clear enemy projectiles
    var enemy_tears = get_tree().get_nodes_in_group("enemy_tears")
    for tear in enemy_tears:
        if is_instance_valid(tear):
            var dist = global_position.distance_to(tear.global_position)
            if dist <= discharge_radius:
                spawn_electric_spark_line(global_position, tear.global_position)
                if tear.has_method("destroy_tear"):
                    tear.destroy_tear()
                else:
                    tear.queue_free()
                    
    var all_tears = get_tree().get_nodes_in_group("tears")
    for tear in all_tears:
        if is_instance_valid(tear) and tear.get("is_enemy_tear") == true:
            if global_position.distance_to(tear.global_position) <= discharge_radius:
                spawn_electric_spark_line(global_position, tear.global_position)
                if tear.has_method("destroy_tear"):
                    tear.destroy_tear()
                else:
                    tear.queue_free()

    # Damage nearby enemies
    var enemies = get_tree().get_nodes_in_group("enemies")
    for e in enemies:
        if is_instance_valid(e):
            var dist = reach_dist(e, global_position)
            if dist <= discharge_radius:
                spawn_electric_spark_line(global_position, e.global_position)
                if e.has_method("take_damage"):
                    e.take_damage(damage * 1.8 * (1.0 + zap_power))
                if e.has_method("apply_knockback"):
                    var push_dir = (e.global_position - global_position).normalized()
                    e.apply_knockback(push_dir * 500.0, 0.35 * (1.0 + 2.0 * zap_power))

func spawn_electric_spark_line(from_pos: Vector2, to_pos: Vector2):
    var line = Line2D.new()
    line.width = 3.5
    line.default_color = current_modulate * Color(1.2, 1.2, 1.5, 0.95)
    
    var pts = PackedVector2Array()
    var segs = 4
    for i in range(segs + 1):
        var t = float(i) / float(segs)
        var p = from_pos.lerp(to_pos, t)
        if i > 0 and i < segs:
            p += Vector2(randf_range(-14, 14), randf_range(-14, 14))
        pts.append(p)
        
    line.points = pts
    get_parent().add_child(line)
    
    var tween = create_tween()
    tween.tween_property(line, "modulate:a", 0.0, 0.16)
    tween.tween_callback(line.queue_free)

func spawn_discharge_fx():
    var ring = Line2D.new()
    ring.width = 4.0
    ring.default_color = current_modulate * Color(1.2, 1.2, 1.5, 0.9)
    var num_pts = 36
    var pts = PackedVector2Array()
    for i in range(num_pts + 1):
        var a = (float(i) / float(num_pts)) * TAU
        pts.append(Vector2(cos(a), sin(a)) * 12.0)
    ring.points = pts
    ring.position = global_position
    get_parent().add_child(ring)
    
    var tween = create_tween()
    tween.set_parallel(true)
    tween.tween_property(ring, "scale", Vector2.ONE * (discharge_radius / 12.0), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(ring, "modulate:a", 0.0, 0.28)
    tween.chain().tween_callback(ring.queue_free)

func handle_shooting():
    if shoot_cooldown > 0:
        return
        
    var shoot_dir = Vector2.ZERO
    shoot_dir.x = Input.get_action_strength("shoot_right") - Input.get_action_strength("shoot_left")
    shoot_dir.y = Input.get_action_strength("shoot_down") - Input.get_action_strength("shoot_up")
    
    if shoot_dir != Vector2.ZERO:
        var aim = shoot_dir.normalized()
        if (TouchControls.should_show() or PadInput.using_pad) and SettingsManager.aim_assist:
            aim = aim_assist(aim)
        shoot_tear(aim)
    # On touch screens taps are also reported as left clicks, so mouse aiming
    # would fire at the move-stick thumb; TouchControls drives shooting there
    elif not TouchControls.should_show() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        var mouse_pos = get_global_mouse_position()
        var to_mouse = (mouse_pos - global_position).normalized()
        if to_mouse != Vector2.ZERO:
            shoot_tear(to_mouse)

# Thumbs aim roughly: on touch screens a shot within a narrow cone of an
# animal bends onto it (the nearest one in the cone, within range)
const AIM_ASSIST_CONE := 0.3 # radians, about 17 degrees each side
const AIM_ASSIST_RANGE := 900.0

func aim_assist(dir: Vector2) -> Vector2:
    var best_dir := dir
    var best_score := INF
    for e in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(e) or e.get("dead") or (e.has_method("is_burrowed") and e.is_burrowed()):
            continue
        if e.get("dead_play") and e.dead_play > 0.0:
            continue # lying still on its back: nothing moving to lock onto
        if InkCloud.covering(get_tree(), e.global_position) or ((e.get("in_cover") != null or e.get("lurk_settled")) and sense_kind != "Electroreception"):
            continue # hidden in ink or growth: you can't lock onto what you can't see (unless you feel its heartbeat)
        var to_e: Vector2 = e.global_position - global_position
        var dist = to_e.length()
        if dist < 1.0 or dist > AIM_ASSIST_RANGE:
            continue
        var off = absf(dir.angle_to(to_e))
        if off > AIM_ASSIST_CONE:
            continue
        # Prefer what is closest to the aim line, then what is near
        var score = off * 600.0 + dist
        if score < best_score:
            best_score = score
            best_dir = to_e / dist
    return best_dir

func shoot_tear(dir: Vector2):
    face_dir = dir
    aim_hold = 0.4
    if current_weapon == "filter":
        filter_fan(dir)
        return
    if body_art:
        body_art.on_attack()
    if lineages.weapon_stats(current_weapon).melee:
        melee_attack(dir)
        return
    shoot_cooldown = fire_delay
    SoundManager.play_attack(current_weapon, 1.0 + randf_range(-0.06, 0.06))
    shot_kick = 1.0
    recoil_velocity = -dir * 110.0
    var glow: Color = TearScript.PROJECTILE_GLOW.get(current_weapon, Color(0.0, 0.95, 1.0))
    HitFX.muzzle(get_parent(), global_position + dir * muzzle_distance(), glow)
    
    shot_counter += 1
    var is_alpha = (shot_counter % 3 == 0) and (current_attack_type == "needle")

    match current_attack_type:
        "triple":
            for angle in [-0.22, 0.0, 0.22]:
                spawn_tear(dir.rotated(angle), is_alpha)
        "5way":
            for angle in [-0.36, -0.18, 0.0, 0.18, 0.36]:
                spawn_tear(dir.rotated(angle), is_alpha)
        "7way":
            for angle in [-0.48, -0.32, -0.16, 0.0, 0.16, 0.32, 0.48]:
                spawn_tear(dir.rotated(angle), is_alpha)
        "boomerang":
            for angle in [-0.15, 0.15]:
                spawn_tear(dir.rotated(angle), false, true)
        _:
            if current_weapon == "spray":
                # Bombardier-style spray comes out as a hot, spreading cone
                for angle in [-0.2, 0.0, 0.2]:
                    spawn_tear(dir.rotated(angle + randf_range(-0.05, 0.05)), is_alpha)
            else:
                spawn_tear(dir, is_alpha)

# Shots leave from the front of the body rather than its middle
func muzzle_distance() -> float:
    # Lysosomes leave from the cell's own membrane, which is wider than the
    # old sprite
    return 30.0 if current_weapon == "vesicle" else 24.0

func spawn_tear(dir: Vector2, alpha: bool = false, boomerang: bool = false):
    var tear = tear_scene.instantiate()
    # A touch of spread keeps streams of shots from looking like one rigid line
    dir = dir.rotated(randf_range(-0.035, 0.035))
    tear.position = global_position + dir * muzzle_distance()
    tear.damage = damage * (2.0 if alpha else 1.0)
    tear.lifetime = range_lifetime * (1.3 if alpha else 1.0)
    tear.speed = shot_speed * (1.3 if alpha else 1.0)
    tear.velocity = dir * tear.speed + velocity * 0.25
    
    # Configure tear traits from active character archetype
    tear.is_piercing = current_tear_perks.get("piercing", false) or alpha
    tear.is_electric = current_tear_perks.get("electric", false)
    tear.is_homing = current_tear_perks.get("homing", false)
    tear.is_caustic = current_tear_perks.get("caustic", false)
    tear.is_vampiric = current_tear_perks.get("vampiric", false)
    tear.is_explosive = current_tear_perks.get("explosive", false)
    tear.is_shrapnel = current_tear_perks.get("shrapnel", false)
    tear.is_stun = current_tear_perks.get("stun", false)
    tear.is_boomerang = boomerang or current_tear_perks.get("boomerang", false)
    tear.knockback_force = current_tear_perks.get("knockback", 0.0)

    # Projectile look and handling from the form's weapon (lysosome, venom spit...)
    var w = lineages.weapon_stats(current_weapon)
    tear.projectile_kind = current_weapon
    tear.speed *= w.get("speed", 1.0)
    tear.lifetime *= w.get("life", 1.0)
    tear.velocity = dir * tear.speed + velocity * 0.25
    tear.is_stun = tear.is_stun or w.get("stun", false)
    tear.is_caustic = tear.is_caustic or w.get("caustic", false)
    # Ranged signatures: water jets shove, spitting venom blinds, cone snail
    # harpoons pass through and paralyse
    tear.damage *= w.get("shot_damage", 1.0)
    match current_weapon:
        "jet":
            tear.knockback_force = max(tear.knockback_force, 240.0)
        "spit":
            tear.is_blinding = true
        "harpoon":
            tear.is_piercing = true
            tear.is_stun = true

    if tear.has_node("Sprite2D"):
        tear.get_node("Sprite2D").modulate = Color(1.15, 1.15, 1.15)
        if alpha:
            tear.get_node("Sprite2D").scale = Vector2(1.8, 1.8)
    
    get_parent().add_child(tear)

# Close-range attack for forms whose real weapon is a mouth, claw or arm.
# Hits every enemy (and chips any obstacle) in an arc toward dir, and swats
# enemy shots inside it, so melee forms can fight back against spitters.
# Bite or grab a spiny animal and you get a mouthful of spines: Wiwaxia's
# sclerite blades, a sea urchin's spines. Shoot them from afar instead.
const SPINY = ["Wiwaxia", "Archaeocidaris", "Miocidaris"]
var prick_cd: float = 0.0

func prick_on_spines(e: Node):
    if prick_cd > 0.0 or not is_instance_valid(e) or e.get("fauna_name") not in SPINY or invincibility_time > 0.0:
        return
    prick_cd = 2.5
    take_damage(1, "the spines of " + str(e.fauna_name))
    popup_text(global_position + Vector2(0, -50), "SPINES!", Color(1.0, 0.7, 0.5))
    var m = get_tree().get_first_node_in_group("main")
    if m and m.has_method("note_behaviour"):
        m.note_behaviour("spines")

func melee_attack(dir: Vector2):
    var w = lineages.weapon_stats(current_weapon)
    shoot_cooldown = fire_delay * w.cooldown
    SoundManager.play_attack(current_weapon, 1.0 + randf_range(-0.05, 0.05))
    shot_kick = 1.0
    # Strikes and their marks are drawn in the colour of the form's own body
    var body_col: Color = body_art.main_color if body_art and body_art.visible else current_modulate

    var reach: float = w.reach * range_mult
    var half_arc: float = min(PI, w.arc * 0.5 + melee_arc_bonus)
    var dmg: float = damage * w.damage
    var perk_knock: float = current_tear_perks.get("knockback", 0.0) * 0.6
    var knock: float = w.get("knockback", 0.0)
    if knock >= 0.0:
        knock = max(knock, perk_knock)
    var stun: float = w.get("stun", 0.0) + (0.5 if current_tear_perks.get("stun", false) else 0.0)
    var venom: bool = w.get("venom", false) or current_tear_perks.get("caustic", false)
    var drain: bool = w.get("drain", false) or current_tear_perks.get("vampiric", false)

    # Claws pounce and jaws lunge a little into the strike
    var step = {"claw": 110.0, "bite": 40.0, "smash": 30.0}.get(current_weapon, 0.0)
    if step > 0.0:
        move_and_collide(dir * step)

    var victims: Array = []
    var struck_at := {} # instance id -> [centre, radius] of the part hit
    for e in get_tree().get_nodes_in_group("enemies"):
        if is_instance_valid(e) and e.has_method("take_damage"):
            var part = melee_part(e, dir, reach, half_arc)
            if not part.is_empty():
                victims.append(e)
                struck_at[e.get_instance_id()] = part
    var special_hit := false
    var struck_body := "soft"
    if not victims.is_empty() and victims[0].has_method("body_material"):
        struck_body = victims[0].body_material()
    var marks := 0
    if current_weapon == "bite":
        bite_chain = bite_chain + 1 if bite_chain_time > 0.0 else 1
        bite_chain_time = 1.6
    for e in victims:
        if not is_instance_valid(e):
            continue
        var part: Array = struck_at[e.get_instance_id()]
        var away = (part[0] - global_position).normalized()
        var mult = weapon_special(e, away, reach)
        if mult < 0.0:
            special_hit = true
            continue # devoured or swallowed whole
        if mult > 1.0:
            special_hit = true
        if e.has_method("apply_knockback") and (knock != 0.0 or stun > 0.0):
            var k = knock * (1.8 if current_weapon == "lash" and mult > 1.0 else 1.0)
            e.apply_knockback(away * k, max(stun, 0.15))
        elif e.has_method("apply_hit_push"):
            e.apply_hit_push(away * 260.0)
        var er: float = min(part[1], 90.0)
        var at: Vector2 = part[0] - away * (part[1] - er)
        HitFX.impact(get_parent(), at - away * er * 0.6, away, current_modulate, 1.2)
        # The weapon's own mark on the first few animals it lands on
        if marks < 3:
            marks += 1
            HitFX.strike(get_parent(), at - away * er * 0.25, away, current_weapon, body_col, er, mult > 1.0)
        e.take_damage(dmg * mult)
        prick_on_spines(e)
        if venom:
            apply_venom(e, dmg * 0.25)
        if current_weapon == "tongue" and is_instance_valid(e):
            e.set("grabbed_time", 1.2)
        if current_weapon == "arms" and is_instance_valid(e) and e.get("health") != null and e.health > 0:
            grip_grab(e, body_col)
        if current_weapon == "rasp":
            # The radula keeps grinding: two quick follow-up scrapes
            for i in 2:
                get_tree().create_timer(0.11 * (i + 1)).timeout.connect(e.take_damage_if_alive.bind(dmg * 0.3))
    for o in get_tree().get_nodes_in_group("obstacles"):
        if is_instance_valid(o) and o.has_method("take_damage") and in_melee_arc(o.global_position, 40.0, dir, reach, half_arc):
            o.take_damage(dmg)
    var swatted := 0
    for t in get_tree().get_nodes_in_group("enemy_tears"):
        if is_instance_valid(t) and in_melee_arc(t.global_position, 14.0, dir, reach + 10.0, half_arc) and t.has_method("destroy_tear"):
            if swatted < 2:
                HitFX.strike(get_parent(), t.global_position, (t.global_position - global_position).normalized(), "vesicle", body_col, 12.0)
            swatted += 1
            t.destroy_tear()
    if swatted > 0:
        SoundManager.play_sfx("parry", randf_range(0.95, 1.1))

    if not victims.is_empty():
        SoundManager.play_hit(struck_body, special_hit)
        var first = victims[0]
        var hit_pos: Vector2 = struck_at[first.get_instance_id()][0] if is_instance_valid(first) else global_position + dir * reach
        if drain and randf() < 0.3:
            heal(1)
        if current_tear_perks.get("electric", false):
            melee_electric_arc(hit_pos, victims)
        if current_tear_perks.get("explosive", false):
            melee_blast(hit_pos, dmg * 0.5)
        if w.get("cavitation", false):
            # Mantis shrimp strikes boil the water: a collapsing bubble hits again
            get_tree().create_timer(0.09).timeout.connect(func():
                for v in victims:
                    if is_instance_valid(v) and v.get("health") != null and v.health > 0:
                        v.take_damage(dmg * 0.4)
            )
        var main = get_tree().get_first_node_in_group("main")
        if main and main.has_method("shake_camera"):
            main.shake_camera((9.0 if special_hit else 0.0) + (5.0 if w.damage >= 2.5 else 2.5))
        # A tiny freeze on every connecting strike gives melee its crunch
        if main and main.has_method("hit_stop"):
            main.hit_stop(0.06 if special_hit else 0.03)

    var swing = melee_swing_script.new()
    swing.style = current_weapon
    swing.reach = reach
    swing.half_arc = half_arc
    swing.color = body_col
    swing.rotation = dir.angle()
    add_child(swing)

# ---- Filter fan (crinoids) ----
# A sea lily never strikes: it holds its feathery arms up in a fan and
# whatever drifts in sticks to the tube feet and is passed down to the mouth.
# Hold attack and the fan stays spread, catching and digesting everything in
# it several times a second; keep still and it opens wider.
const FilterFanScript = preload("res://FilterFan.gd")
var filter_hold: float = 0.0   # seconds the fan stays up after the last tick
var filter_open: float = 0.0   # 0..1, how far it has opened (grows while still)
var filter_dir: Vector2 = Vector2.RIGHT
var filter_sound_t: float = 0.0
var filter_marked: Dictionary = {} # animal id -> seconds until its next ink mark
var filter_node: Node2D = null
var fan_twist: String = ""      # Lineages.FAN_TWISTS: what this crinoid adds
var fan_shots_caught: int = 0   # bowl fan: shots caught toward the next meal
var arm_regrow: float = 0.0     # shed an arm: seconds until a new one is ready
const ARM_REGROW_TIME := 8.0

func filter_reach() -> float:
    return lineages.weapon_stats("filter").reach * range_mult * (1.0 + 0.35 * filter_open)

func filter_half_arc() -> float:
    var many_arms = 0.3 if fan_twist == "shed" else 0.0
    return min(PI, lineages.weapon_stats("filter").arc * 0.5 + melee_arc_bonus + many_arms + 0.4 * filter_open)

func filter_tick(delta: float):
    filter_hold = max(0.0, filter_hold - delta)
    filter_sound_t -= delta
    for k in filter_marked.keys():
        filter_marked[k] -= delta
    # Spread and still, the arms open out; moving or let go, they fold.
    # A feather star swims with its arms, so they stay spread on the move.
    if filter_hold > 0.0 and (velocity.length() < 90.0 or fan_twist == "swim"):
        filter_open = min(1.0, filter_open + delta * 1.2)
    elif filter_hold > 0.0:
        filter_open = max(0.25, filter_open - delta * 2.0) if filter_open > 0.25 else min(0.25, filter_open + delta * 2.0)
    else:
        filter_open = max(0.0, filter_open - delta * 4.0)
    if filter_node == null or not is_instance_valid(filter_node):
        filter_node = FilterFanScript.new()
        filter_node.player = self
        add_child(filter_node)

func filter_fan(dir: Vector2):
    var w = lineages.weapon_stats("filter")
    shoot_cooldown = fire_delay * w.cooldown
    filter_hold = 0.25
    filter_dir = dir
    filter_tick(0.0)
    var reach = filter_reach()
    var half_arc = filter_half_arc()
    var dmg: float = damage * w.damage * (1.0 + 0.3 * filter_open)
    var body_col: Color = body_art.main_color if body_art and body_art.visible else current_modulate
    var caught := 0
    var struck_body := "soft"
    for e in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(e) or e.get("dead") or not e.has_method("take_damage"):
            continue
        var part = melee_part(e, dir, reach, half_arc)
        if part.is_empty():
            continue
        caught += 1
        if caught == 1 and e.has_method("body_material"):
            struck_body = e.body_material()
        var away = (e.global_position - global_position).normalized()
        # Tangled: drawn in toward the mouth, and held a moment
        if e.has_method("apply_knockback"):
            e.apply_knockback(-away * w.pull, 0.12)
        var key = e.get_instance_id()
        if filter_marked.get(key, 0.0) <= 0.0:
            filter_marked[key] = 0.45
            var pr: float = min(part[1], 90.0)
            HitFX.strike(get_parent(), part[0] - away * pr * 0.3, -away, "lash", body_col, pr * 0.7)
        e.take_damage(dmg)
        if current_tear_perks.get("vampiric", false) and randf() < 0.04:
            heal(1)
    # The arms scrape at rock too (fossil slabs: "hit to dig"), a few
    # scrapes a second rather than every digesting tick
    for o in get_tree().get_nodes_in_group("obstacles"):
        if not is_instance_valid(o) or not o.has_method("take_damage") or not in_melee_arc(o.global_position, 40.0, dir, reach, half_arc):
            continue
        var okey = "o%d" % o.get_instance_id()
        if filter_marked.get(okey, 0.0) <= 0.0:
            filter_marked[okey] = 0.4
            o.take_damage(dmg)
    # Drifting shots stick in the arms too
    for t in get_tree().get_nodes_in_group("enemy_tears"):
        if is_instance_valid(t) and t.has_method("destroy_tear") and in_melee_arc(t.global_position, 14.0, dir, reach, half_arc):
            t.destroy_tear()
            # Bowl fan: caught plankton and shots alike are passed to the mouth
            if fan_twist == "bowl":
                fan_shots_caught += 1
                if fan_shots_caught >= 5:
                    fan_shots_caught = 0
                    if health < max_health:
                        heal(1)
                        popup_text(global_position, "+½ ♥ FED", Color(0.55, 0.95, 0.45))
    if filter_sound_t <= 0.0:
        filter_sound_t = 0.32
        SoundManager.play_attack("lash", 1.25 + randf_range(-0.05, 0.05))
        if caught > 0:
            SoundManager.play_hit(struck_body, false, -6.0)
    if filter_node:
        filter_node.caught = caught

# Each attack's signature move (Lineages.WEAPONS "special" describes them).
# Returns the damage multiplier for this victim, or -1 when it was eaten whole.
var bite_chain: int = 0
var spine_aura_timer: float = 0.0
var bite_chain_time: float = 0.0

const CEPHALOPODS = ["cephalopod", "nautilus", "coleoid", "squid_line", "palau_nautilus", "crusty_nautilus"]
const GRIP_TIME = 1.2
var grip_tether_script = preload("res://GripTether.gd")

# First arms hit grabs: an inked tentacle wraps the animal and (unless it is a
# boss or too big) reels it in and holds it still. The hold is not refreshed
# by later hits, so it goes grab, bite, bite, let go, grab again.
func grip_grab(e: Node, col: Color):
    if e.get("grabbed_time") == null or e.grabbed_time > 0.0:
        return
    e.set("grabbed_time", GRIP_TIME)
    popup_text(e.global_position, "GRABBED", Color(1.0, 0.7, 0.95))
    var tether = grip_tether_script.new()
    tether.player = self
    tether.target = e
    tether.color = col
    tether.last_end = e.global_position
    var boss = e.has_method("is_boss") and e.is_boss()
    var big = e.get("enemy_type") in ["tank", "frond", "colony"]
    var hidden = (e.has_method("is_burrowed") and e.is_burrowed()) or (e.has_method("is_enrolled") and e.is_enrolled())
    tether.hold = not boss and not big and not hidden and e.get("knockback_velocity") != null
    get_parent().add_child(tether)

func weapon_special(e: Node, away: Vector2, reach: float) -> float:
    var boss = e.has_method("is_boss") and e.is_boss()
    var hp_frac = e.health / max(1.0, e.max_health)
    match current_weapon:
        "engulf":
            # Phagocytosis: a weakened prey is wrapped up and digested whole
            if not boss and hp_frac <= 0.35:
                popup_text(e.global_position, "DEVOUR", Color(0.4, 1.0, 0.8))
                add_biomass(1.0)
                e.take_damage(e.health + 1.0)
                return -1.0
        "tongue":
            # Frogs swallow small prey whole
            if not boss and hp_frac <= 0.4:
                popup_text(e.global_position, "GULP", Color(1.0, 0.55, 0.65))
                heal(1)
                e.take_damage(e.health + 1.0)
                return -1.0
            if e.get("grabbed_time") and e.grabbed_time > 0.0:
                return 1.8
        "arms":
            # Arms hold the prey; the next strikes are the bite (a beak for
            # cephalopods, the everted stomach for a sea star)
            if e.get("grabbed_time") and e.grabbed_time > 0.0:
                popup_text(e.global_position, "BEAK BITE" if current_character_id in CEPHALOPODS else "GRIP", Color(1.0, 0.7, 0.95))
                return 1.8
        "bite":
            if bite_chain >= 3:
                popup_text(e.global_position, "CRUNCH", Color(1.0, 0.85, 0.4))
                return 2.5
        "pincer", "clamp":
            # A second pinch on a stunned animal crushes it
            if e.get("stun_timer") and e.stun_timer > 0.05:
                popup_text(e.global_position, "CRUSH", Color(1.0, 0.6, 0.3))
                return 2.0
        "lash":
            # The tip of a whip moves fastest: hits at the far end crack
            if reach_dist(e, global_position) > reach * 0.6:
                popup_text(e.global_position, "CRACK", Color(0.8, 0.95, 1.0))
                return 2.0
        "sting":
            # Venom builds up; the third sting floods the wound
            e.set("venom_stacks", e.get("venom_stacks") + 1)
            if e.venom_stacks >= 3:
                e.venom_stacks = 0
                popup_text(e.global_position, "VENOM", Color(0.6, 1.0, 0.3))
                return 3.0
        "smash":
            popup_text(e.global_position, "SMASH", Color(1.0, 1.0, 1.0))
            return 1.0
    return 1.0

# Short floating word over a special hit
func popup_text(pos: Vector2, text: String, col: Color):
    var l = Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", 34)
    l.add_theme_color_override("font_color", col)
    l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
    l.add_theme_constant_override("outline_size", 8)
    l.z_index = 20
    l.self_modulate = Color(1.9, 1.9, 1.9) # stay readable under the room's dark tint
    l.position = pos + Vector2(-50, -70)
    get_parent().add_child(l)
    var tw = l.create_tween()
    tw.set_parallel(true)
    tw.tween_property(l, "position:y", l.position.y - 50.0, 0.6)
    tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.25)
    tw.chain().tween_callback(l.queue_free)

func in_melee_arc(target: Vector2, radius: float, dir: Vector2, reach: float, half_arc: float) -> bool:
    var to = target - global_position
    var dist = to.length()
    if dist > reach + radius:
        return false
    if half_arc >= PI or dist < radius + 20.0:
        return true
    return abs(dir.angle_to(to)) <= half_arc + atan2(radius, dist)

# Every part of an animal that can be hit, as [global centre, radius]. A boss
# reports the circles along its whole drawn body (BossBase.hurt_parts), so
# its tail, shell and limbs take hits like its head.
func hurt_parts(e: Node2D) -> Array:
    if e.has_method("hurt_parts"):
        return e.hurt_parts()
    return [[e.global_position, body_radius(e, 30.0)]]

# Distance from p to an animal, measured as if its nearest part were its
# centre: the plain distance for small animals, and for a boss the gap to
# the closest part of its drawn body plus its main body radius.
func reach_dist(e: Node2D, p: Vector2) -> float:
    if not e.has_method("gap_to"):
        return e.global_position.distance_to(p)
    var r0: float = e.hurt_parts()[0][1]
    return e.gap_to(p) + r0

# The part of an animal a melee strike lands on, as [centre, radius], or an
# empty array on a miss. A boss is struck at the nearest point of its drawn
# body toward you or toward the middle of the swing.
func melee_part(e: Node2D, dir: Vector2, reach: float, half_arc: float) -> Array:
    if not e.has_method("nearest_point"):
        var r = body_radius(e, 30.0)
        return [e.global_position, r] if in_melee_arc(e.global_position, r, dir, reach, half_arc) else []
    var best: Array = []
    var best_d := INF
    var probes = [global_position, global_position + dir * reach * 0.6, global_position + dir * reach]
    for part in hurt_parts(e):
        probes.append(part[0])
    for probe in probes:
        var q: Vector2 = e.nearest_point(probe)
        if in_melee_arc(q, 6.0, dir, reach, half_arc):
            var d = global_position.distance_to(q)
            if d < best_d:
                best_d = d
                best = [q, 24.0]
    return best

func body_radius(node: Node2D, fallback: float) -> float:
    var cs = node.get_node_or_null("CollisionShape2D")
    if cs and cs.shape is CircleShape2D:
        return cs.shape.radius * max(abs(node.scale.x), abs(node.scale.y)) * max(abs(cs.scale.x), abs(cs.scale.y))
    return fallback

# Venom keeps hurting for a moment after the sting or bite
func apply_venom(enemy: Node, per_tick: float):
    if not enemy.has_method("take_damage_if_alive"):
        return
    for i in 3:
        # Bound to the enemy, so the timer is dropped if it dies first
        get_tree().create_timer(0.45 * (i + 1)).timeout.connect(enemy.take_damage_if_alive.bind(per_tick))

func melee_electric_arc(from_pos: Vector2, already_hit: Array):
    for e in get_tree().get_nodes_in_group("enemies"):
        if is_instance_valid(e) and not already_hit.has(e) and not e.get("dead") and not (e.has_method("is_burrowed") and e.is_burrowed()) and reach_dist(e, from_pos) < 260.0:
            e.take_damage(2.5)
            spawn_electric_spark_line(from_pos, e.global_position)
            break

func melee_blast(pos: Vector2, amount: float):
    for e in get_tree().get_nodes_in_group("enemies"):
        if is_instance_valid(e) and reach_dist(e, pos) < 120.0:
            e.take_damage(amount)
    var p = CPUParticles2D.new()
    p.position = pos
    p.one_shot = true
    p.emitting = true
    p.amount = 18
    p.lifetime = 0.35
    p.explosiveness = 0.95
    p.spread = 180.0
    p.color = Color(1.0, 0.55, 0.15, 1.0)
    p.initial_velocity_min = 60.0
    p.initial_velocity_max = 160.0
    p.scale_amount_min = 3.0
    p.scale_amount_max = 6.0
    get_parent().add_child(p)
    get_tree().create_timer(0.4).timeout.connect(p.queue_free)
    SoundManager.play_sfx("explosion", 1.3, -4.0)

func emit_biomass():
    var n := 0
    for r in biominerals.run_recipes():
        if can_grow_part(r):
            n += 1
    if n > growable_count:
        SoundManager.play_sfx("level_up", 1.4, -6.0)
    growable_count = n
    elements_changed.emit(elements, n)

# BiomassOrb.gd calls this when an orb from a kill reaches the player
func add_element(el: String, amount: float):
    var got = amount * biomass_mult * biominerals.yield_of(el)
    elements[el] = elements.get(el, 0.0) + got
    elements_eaten += got
    add_biomass(amount / biominerals.YIELD)

# Spend elements on a part from data/Biominerals.gd (the GROW screen)
# Affordable, and for a healing part only when you are hurt
func can_grow_part(r: Dictionary) -> bool:
    if r.has("heal") and health >= max_health:
        return false
    return biominerals.can_grow(r, elements, adaptations_taken)

# Only healing parts are grown in a run now: the others are grown into the
# lineage on the main menu (data/Progress.gd), and granted at the start
func grow(id: String) -> bool:
    var r = biominerals.get_recipe(id)
    if r.is_empty() or not r.has("heal") or not can_grow_part(r):
        return false
    var cost = biominerals.cost_of(r, biominerals.times_for_cost(r, adaptations_taken))
    for el in cost:
        elements[el] = elements.get(el, 0.0) - cost[el]
    if r.has("heal"):
        heal(int(r.heal))
        emit_biomass()
        return true
    if is_arthropod() and molt_from.is_empty():
        molt_from = adaptations_taken.duplicate() # the skin it will shed
        molt_from["_"] = true
    adapt_level += 1
    grant_adaptation(id)
    SoundManager.play_sfx("evolve", 1.2)
    emit_biomass()
    return true

# ---- Molting (arthropods) ----
# An arthropod can only grow by shedding its stiff skin. It molts once at the
# start of each new era (Main.advance_floor): the old skin stays behind
# (rooms/Exuvia.gd), and lost limbs grow back, as they do in crabs and
# spiders, so a hurt arthropod heals half a heart.
var molt_from: Dictionary = {}

func molt_into_era():
    if not is_arthropod() or health <= 0:
        return
    molt_from = adaptations_taken.duplicate()
    molt_from["_"] = true
    molt()

func is_arthropod() -> bool:
    return preload("res://data/Reproduction.gd").ancestry(current_character_id).has("early_arthropod")

func molt():
    if molt_from.is_empty() or health <= 0:
        molt_from = {}
        return
    var parts = molt_from.duplicate()
    parts.erase("_")
    molt_from = {}
    var main = get_tree().get_first_node_in_group("main")
    if main and main.has_method("add_exuvia"):
        main.add_exuvia(global_position, $Sprite2D.global_rotation, current_character_id, parts)
    # It squeezes out forward
    var out = Vector2.RIGHT.rotated($Sprite2D.global_rotation - heading_offset) * 46.0
    var tw = create_tween()
    tw.tween_property(self, "global_position", global_position + out, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    if body_art:
        var bt = create_tween()
        bt.tween_property(body_art, "scale", Vector2(1.25, 0.8) * BODY_ART_SCALE, 0.12)
        bt.tween_property(body_art, "scale", Vector2.ONE * BODY_ART_SCALE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
    SoundManager.play_sfx("dash", 0.7, -6.0)
    if health < max_health:
        heal(1)
        popup_text(global_position + Vector2(0, -60), "MOLTED  +½ ♥", Color(0.96, 0.92, 0.8))
    else:
        popup_text(global_position + Vector2(0, -60), "MOLTED", Color(0.96, 0.92, 0.8))

# ---- Laying a clutch (data/Reproduction.gd) ----
const REPRO = preload("res://data/Reproduction.gd")

func clutch_cost() -> Dictionary:
    return REPRO.mode_for(current_character_id).cost

func can_lay_clutch() -> bool:
    var main = get_tree().get_first_node_in_group("main")
    if main == null or not main.has_method("can_lay_clutch") or not main.can_lay_clutch():
        return false
    var cost = clutch_cost()
    for el in cost:
        if elements.get(el, 0.0) + 0.001 < cost[el]:
            return false
    return true

func lay_clutch() -> bool:
    if not can_lay_clutch():
        return false
    var cost = clutch_cost()
    for el in cost:
        elements[el] = elements.get(el, 0.0) - cost[el]
    get_tree().get_first_node_in_group("main").lay_clutch(global_position)
    SoundManager.play_sfx("evolve", 0.8)
    emit_biomass()
    return true

# A young one of your lineage hatches from the clutch: the run goes on
func hatch(at: Vector2, hp: int):
    global_position = at
    velocity = Vector2.ZERO
    reset_physics_interpolation()
    health = clampi(hp, 1, max_health)
    invincibility_time = 2.5
    slow_timer = 0.0
    $Sprite2D.modulate = Color(1, 1, 1, 1)
    set_physics_process(true)
    set_process(true)
    health_changed.emit(health, max_health)
    # It grows up out of the egg
    if body_art:
        body_art.scale = Vector2.ONE * BODY_ART_SCALE * 0.45
        var tw = create_tween()
        tw.tween_property(body_art, "scale", Vector2.ONE * BODY_ART_SCALE, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
    popup_text(global_position + Vector2(0, -60), "HATCHED", Color(0.98, 0.76, 0.38))

# What has been eaten, counted for gut symbionts (no longer offers picks)
func add_biomass(amount: float):
    biomass += amount * biomass_mult
    # Gut symbionts: digestion pays back in health
    if symbionts > 0.0:
        symbiont_meter += amount * biomass_mult * symbionts
        if symbiont_meter >= 12.0:
            symbiont_meter -= 12.0
            if health < max_health:
                heal(1)
                popup_text(global_position, "+½ ♥", Color(0.62, 0.93, 0.5))
    emit_biomass()

# Called by Main.gd with the id the player picked
func apply_adaptation(id: String):
    var a = adaptations.get_adaptation(id)
    biomass = max(0.0, biomass - adaptations.biomass_needed(adapt_level))
    adapt_level += 1
    adapt_pending = false
    grant_adaptation(id)
    SoundManager.play_sfx("level_up", 1.2)
    emit_biomass()

# Adds an adaptation without spending biomass (also the menu's starting trait)
func grant_adaptation(id: String):
    var a = adaptations.get_adaptation(id)
    if a.is_empty():
        return
    adaptations_taken[id] = adaptations_taken.get(id, 0) + 1
    if a.mods.has("autotomy"):
        autotomy_ready = true
    var hp = a.mods.get("hp", 0)
    if hp > 0:
        add_max_health(hp)
    recompute_stats()
    creature_changed.emit(current_character_name, current_character_clade, current_modulate)

# Sum of every adaptation taken, e.g. {"damage": 0.4, "perk": ["caustic"]}
func adaptation_mods() -> Dictionary:
    var total = {"perk": []}
    for id in adaptations_taken:
        var a = adaptations.get_adaptation(id)
        for k in a.get("mods", {}):
            var v = a.mods[k]
            if k == "perk":
                total.perk.append(v)
            else:
                total[k] = total.get(k, 0.0) + v * adaptations_taken[id]
    for id in items_found:
        var it = items.get_item(id)
        for k in it.get("mods", {}):
            if k != "gift":
                total[k] = total.get(k, 0.0) + it.mods[k]
    return total

# Form stats, then items and refines, then adaptations
func recompute_stats():
    if form_stats.is_empty():
        return
    var m = adaptation_mods()
    damage = (form_stats.damage + flat_damage) * (1.0 + m.get("damage", 0.0))
    speed = (form_stats.speed + flat_speed) * (1.0 + m.get("speed", 0.0))
    fire_delay = max(0.06, max(0.08, form_stats.fire_delay - flat_fire) * item_fire_mult / (1.0 + m.get("fire", 0.0)))
    shot_speed = form_stats.shot_speed
    range_mult = 1.0 + m.get("range", 0.0)
    range_lifetime = 0.85 * range_mult
    max_dash_cooldown = form_stats.dash_cd / (1.0 + m.get("dash_cd", 0.0))
    max_discharge_cooldown = 4.5 / (1.0 + m.get("zap_cd", 0.0))
    discharge_radius = 290.0 * (1.0 + m.get("zap_radius", 0.0))
    vision = clampi(form_stats.vision + int(m.get("vision", 0)), 0, 10)
    sense = clampi(form_stats.sense + int(m.get("sense", 0)), 1, 10)
    sense_profile = form_stats.get("senses", {}).duplicate()
    if sense_kind != "":
        sense_profile[sense_kind] = sense
    stealth = form_stats.get("stealth", 1.0) * max(0.4, 1.0 - m.get("stealth", 0.0))
    biomass_mult = 1.0 + m.get("biomass", 0.0)
    armour = int(m.get("armour", 0))
    regen_on_clear = int(m.get("regen", 0))
    autotomy = m.get("autotomy", 0.0) > 0.0
    iframe_bonus = m.get("iframes", 0.0)
    crit_chance = m.get("crit", 0.0)
    symbionts = m.get("symbiont", 0.0)
    thorns = m.get("thorns", 0.0)
    zap_power = m.get("zap_power", 0.0)
    stun_chance = m.get("stun", 0.0)
    photo_interval = m.get("photo", 0.0)
    ink_on_hurt = m.get("ink", 0.0)
    decompose = m.get("decompose", 0.0) > 0.0
    alarm_freeze = m.get("alarm", 0.0)
    ram_mult = m.get("ram", 0.0)
    paralyse = m.get("paralyse", 0.0) > 0.0

    current_tear_perks = form_stats.perks.duplicate()
    for perk in m.perk:
        current_tear_perks[perk] = true
    if m.get("knockback", 0.0) > 0.0:
        current_tear_perks["knockback"] = current_tear_perks.get("knockback", 0.0) + m.knockback
    current_attack_type = form_stats.attack_type
    if item_triple and current_attack_type == "single":
        current_attack_type = "triple"

# Room.gd calls this when the last enemy in a room dies
func on_room_cleared():
    if regen_on_clear > 0 and health < max_health:
        heal(regen_on_clear)
    if autotomy:
        autotomy_ready = true

func add_dna(amount: int):
    dna_biomass += amount
    SoundManager.play_sfx("dna_pickup", 1.0 + (dna_biomass % 10) * 0.05)
    stats_changed.emit(dna_biomass, keys)
    emit_biomass()

# Called by Main.gd after the player picks an evolution on the choice screen.
# choice is the index of the card picked; a form with no real split known
# shows a single "refine" card, which keeps the form and strengthens it.
func apply_evolution(floor_num: int, choice: int):
    evolution_choices.append(choice)
    SoundManager.play_sfx("level_up", 1.0)

    var path_key = lineages.path_key(evolution_choices)
    var refined = not lineages.has_form(path_key)
    var data: Dictionary
    if refined:
        # In-clade upgrade: same form, stronger
        flat_damage += 1.5
        flat_speed += 20.0
        flat_fire += 0.02
        recompute_stats()
        add_max_health(2)
        heal(2)
    else:
        data = lineages.get_form(path_key)
        apply_form(data)
        var hp_add = data.get("max_health_add", 0)
        if hp_add > 0:
            add_max_health(hp_add)
            heal(hp_add)
        codex.discover(data.id)

    evolution_history.append({
        "floor": floor_num,
        "title": current_character_name if not refined else "REFINED " + current_character_name,
        "clade": current_character_clade,
        "living": current_living_example,
        "choice": choice
    })

    var main = get_tree().get_first_node_in_group("main")
    if main and main.has_method("display_item_banner"):
        if refined:
            main.display_item_banner("REFINED " + current_character_name, "No real split is known here, so your lineage adapts: +damage, +speed, +2 health", -1.0, "+damage, +speed, +2 health")
        else:
            main.display_item_banner(current_character_name, data.fact)

    creature_changed.emit(current_character_name, current_character_clade, current_modulate)
    emit_biomass()
    health_changed.emit(health, max_health)

# Copies a form from data/Lineages.gd onto the player
func apply_form(data: Dictionary):
    current_character_id = data.id
    current_character_name = data.name
    current_character_clade = data.clade
    current_living_example = data.living_example
    current_modulate = data.color
    current_accessory = data.accessory
    current_weapon = data.get("weapon", "vesicle")
    current_weapon_name = data.get("weapon_name", "Engulf (phagocytosis)")
    current_dash_perks = data.dash_perks
    current_passive = data.passive
    vision = lineages.get_vision(data)
    sense = lineages.get_sense(data)
    sense_kind = lineages.SENSES.get(data.id, [1, "Touch"])[1]
    sense_profile = lineages.sense_profile(data)

    escape_style = lineages.get_escape(data)[0]
    var tw_: Array = lineages.fan_twist(data.id)
    fan_twist = tw_[0] if not tw_.is_empty() else ""
    fan_shots_caught = 0
    arm_regrow = 0.0
    if fan_twist == "shed":
        autotomy_ready = true
    rooted_time = 0.0
    form_stats = {
        "speed": data.speed, "damage": data.damage, "fire_delay": data.fire_delay,
        "shot_speed": data.shot_speed, "attack_type": data.attack_type,
        "perks": data.tear_perks, "vision": vision, "sense": sense,
        "stealth": lineages.get_stealth(data),
        "senses": lineages.sense_profile(data),
        "dash_cd": dash_cooldown_for_speed(data.speed) if escape_style == "dart" \
            else lineages.ESCAPE_STYLES[escape_style].cooldown,
    }
    recompute_stats()

    # Flight collision mask
    if current_passive == "flight":
        set_collision_mask_value(3, false) # Fly over obstacle layer
    else:
        set_collision_mask_value(3, true)

    update_creature_visuals()

# Slow forms (sea lilies, clams, sea cucumbers) recharge their dash sooner and
# fast swimmers later, so a slow body can still dart out of trouble.
# 0.54 s at 270 speed, 0.9 s at 440, 1.03 s from 505 up.
static func dash_cooldown_for_speed(spd: float) -> float:
    return 0.9 * clamp(spd / 440.0, 0.6, 1.15)

func update_creature_visuals():
    if default_texture == null:
        default_texture = $Sprite2D.texture
    if body_art == null:
        body_art = PlayerBody.new()
        body_art.name = "Body"
        body_art.player = self
        # Drawn a bit larger than the old sprites so faces and details read
        # clearly on a phone screen
        body_art.scale = Vector2.ONE * BODY_ART_SCALE
        $Sprite2D.add_child(body_art)
    var drawn = PlayerBody.has_form(current_character_id)
    body_art.visible = drawn
    body_art.set_form(current_character_id)
    var sheet_path = "res://assets/lineages/%s_sheet.png" % current_character_id
    has_lineage_art = drawn or ResourceLoader.exists(sheet_path)
    if drawn:
        $Sprite2D.texture = null
    else:
        $Sprite2D.texture = load(sheet_path) if has_lineage_art else default_texture
    $Sprite2D.hframes = 4
    # Drawn bodies face +X; sheets face up; the old default sheet faces down
    heading_offset = 0.0 if drawn else (PI/2 if has_lineage_art else -PI/2)
    # Lineage art carries its own colours and anatomy, so no tint or drawn accessory
    $Sprite2D.modulate = Color.WHITE if has_lineage_art else current_modulate
    queue_redraw()
    if has_node("PointLight2D"):
        # Off: the coloured glow washed the creature's colours out
        $PointLight2D.enabled = false
    if has_node("SwimParticles"):
        $SwimParticles.color = current_modulate * Color(1, 1, 1, 0.6)

func get_evolution_summary() -> Dictionary:
    return {
        "title": current_character_name,
        "clade": current_character_clade,
        "history": evolution_history
    }

func add_coin(amount: int):
    add_dna(amount)

# Who or what dealt the last hit, for the game over screen ("killed by")
var last_hurt_by: String = ""

func nearest_attacker() -> String:
    var best = ""
    var best_d = 420.0
    for e in get_tree().get_nodes_in_group("enemies"):
        if is_instance_valid(e) and not e.dead and e.has_method("killer_name"):
            var d = e.global_position.distance_to(global_position) - (300.0 if e.is_boss() else 0.0)
            if d < best_d:
                best_d = d
                best = e.killer_name()
    return best

# ── Where you are drawn (ArtShape.gd) ──
# Hits on you test your drawn body, not a circle: an animal, a lash, a spit
# or a blast hurts only where it touches the drawing. Hairline feelers and
# flagella are left out (ArtShape.body_pieces): brushing those is no hit. Code-drawn forms use
# the strokes PlayerBody recorded last frame (HitPen.gd), sheet forms the
# painted pixels of their frame, at where the body is now.
const ArtShape = preload("res://ArtShape.gd")
var _art_frame := -1
var _art_samples: Array = []
var _art_gap := Callable()
var _art_reach := 0.0
var _art_body: Array = [] # drawn pieces without hairlines

func _art_update():
    var f := Engine.get_physics_frames()
    if f == _art_frame:
        return
    _art_frame = f
    _art_samples_frame = -1
    if body_art and body_art.visible and not body_art.hits.is_empty():
        var xf: Transform2D = body_art.get_global_transform()
        _art_body = ArtShape.body_pieces(body_art.hits)
        _art_gap = ArtShape.pieces_gapper(_art_body, xf)
        _art_reach = ArtShape.pieces_reach(_art_body, xf, global_position)
    elif $Sprite2D.texture and not ArtShape.mask($Sprite2D).is_empty():
        _art_samples = ArtShape.sprite_samples($Sprite2D)
        _art_gap = ArtShape.sprite_gapper($Sprite2D)
        _art_reach = ArtShape.sprite_reach($Sprite2D)
    else:
        var r := body_radius(self, 26.0)
        var c := global_position
        _art_samples = [[c, r]]
        _art_gap = func(p: Vector2) -> float: return max(0.0, p.distance_to(c) - r)
        _art_reach = r

# World distance from p to your drawn body (0 when on it)
func art_gap(p: Vector2) -> float:
    _art_update()
    return _art_gap.call(p)

# Circles round the outline of your drawing, worked out only when asked
var _art_samples_frame := -1
func art_samples() -> Array:
    _art_update()
    if _art_samples_frame != _art_frame:
        _art_samples_frame = _art_frame
        if body_art and body_art.visible and not body_art.hits.is_empty():
            _art_samples = ArtShape.outline_of(ArtShape.dedupe(ArtShape.pieces_samples(_art_body, body_art.get_global_transform(), 4.0)))
    return _art_samples

# Furthest drawn point from your position
func art_reach() -> float:
    _art_update()
    return _art_reach

# A round strike (bite, blast, spit, fumarole) of radius r at c touches you
func hit_by_circle(c: Vector2, r: float) -> bool:
    if c.distance_to(global_position) > r + art_reach():
        return false
    return art_gap(c) <= r

# A drawn area touches you: gap(p) gives the world distance from p to it
# (0 inside); samples further than `bound` from `centre` can't reach it
func touched_by_gap(gap: Callable, centre: Vector2, bound: float) -> bool:
    if centre.distance_to(global_position) > bound + art_reach() + 2.0:
        return false
    return ArtShape.touches(art_samples(), gap, centre, bound)

# Another drawing touches yours. `other` gives art_gapper() (Callable p ->
# gap), art_reach() and global_position, like Enemy.gd
func touched_by(other: Node2D) -> bool:
    var their_reach: float = other.art_reach()
    var c: Vector2 = other.art_centre() if other.has_method("art_centre") else other.global_position
    if c.distance_to(global_position) > their_reach + art_reach() + 2.0:
        return false
    if ArtShape.touches(art_samples(), other.art_gapper(), c, their_reach):
        return true
    # A small animal right over your middle, inside your outline
    return art_gap(c) <= 0.0

func take_damage(amount: int, source: String = ""):
    if invincibility_time > 0 or is_dashing or health <= 0:
        return
    # Autotomy: drop a limb or tail tip instead of taking the hit
    if autotomy_ready:
        autotomy_ready = false
        invincibility_time = 1.0
        SoundManager.play_sfx("hit", 0.7)
        popup_text(global_position, "ARM SHED" if fan_twist == "shed" else "AUTOTOMY", Color(1.0, 0.8, 0.4))
        HitFX.impact(get_parent(), global_position, Vector2.UP, Color(1.0, 0.8, 0.5), 1.2)
        return
    
    var actual_amount = amount
    
    # Passive damage reduction (Ammonite, Prismatic Ammonite)
    if (current_passive == "damage_reduction" or current_passive == "damage_reduction_plus_reflect") and actual_amount > 1:
        actual_amount = max(1, actual_amount - 1)
    # Mineralised armour adaptation
    if armour > 0 and actual_amount > 1:
        actual_amount = max(1, actual_amount - armour)
        
    health = max(0, health - actual_amount)
    last_hurt_by = source if source != "" else nearest_attacker()
    
    # Invincibility frames (doubled for heavy carapace)
    invincibility_time = Difficulty.PLAYER_IFRAMES * (2.0 if current_passive == "double_iframes" else 1.0)
    
    SoundManager.play_sfx("player_hurt", 1.0)
    SoundManager.play_sfx("hurt_thud", randf_range(0.9, 1.05))
    HitFX.hurt(get_parent(), global_position, body_radius(self, 26.0))
    $Sprite2D.scale = Vector2(0.7, 1.4)
    
    # White flash tween
    $Sprite2D.modulate = Color(2.5, 2.5, 2.5, 1.0)
    var flash_tween = create_tween()
    flash_tween.tween_property($Sprite2D, "modulate", Color.WHITE if has_lineage_art else current_modulate, 0.25)
    
    var main = get_tree().get_first_node_in_group("main")
    if main and main.has_method("shake_camera"):
        main.shake_camera(9.0)
        
    # Ink sac: a dark cloud to slip away behind
    if ink_on_hurt > 0.0 and health > 0:
        squirt_ink(ink_on_hurt)

    # Retaliatory spine darts (Trilobita)
    if current_passive == "retaliatory_spines":
        for angle_deg in [0, 90, 180, 270]:
            var a = deg_to_rad(angle_deg)
            spawn_tear(Vector2(cos(a), sin(a)))
        
    health_changed.emit(health, max_health)
    
    if health <= 0:
        die()

# Slime or venom: slower movement for a while (mult 0.5 = half speed)
func apply_slow(duration: float, mult: float, label: String = ""):
    if invincibility_time > 0 or is_dashing:
        return
    if slow_timer <= 0 and label != "":
        popup_text(global_position, label, Color(0.75, 1.0, 0.7))
    slow_timer = max(slow_timer, duration)
    slow_mult = mult

func heal(amount: int):
    if health <= 0:
        return # too late: the game over screen is up
    health = min(max_health, health + amount)
    SoundManager.play_sfx("heart_pickup", 1.0)
    health_changed.emit(health, max_health)

# Oxygen-rich air (Main.apply_air): extra health for arthropods in the
# Carboniferous coal swamp, taken away again when the air thins
var air_bonus: int = 0

func set_air_bonus(hp: int):
    if hp == air_bonus:
        return
    max_health = max(2, max_health + hp - air_bonus)
    health = clampi(health + max(0, hp - air_bonus), 1, max_health)
    air_bonus = hp
    health_changed.emit(health, max_health)

func add_max_health(amount: int):
    max_health += amount
    health += amount
    SoundManager.play_sfx("heart_pickup", 1.1)
    health_changed.emit(health, max_health)

func add_key(amount: int):
    keys = min(99, keys + amount)
    SoundManager.play_sfx("dna_pickup", 0.9)
    stats_changed.emit(dna_biomass, keys)

func apply_item_upgrade(item_id: String):
    # Kept as bonuses so they survive the next evolution
    if item_id == "onion":
        flat_fire += 0.08
    elif item_id == "eye":
        item_triple = true
        item_fire_mult *= 1.15
        melee_arc_bonus += 0.25
    elif item_id == "hormones":
        flat_damage += 2.0
        flat_speed += 50.0
    elif item_id == "cells":
        add_max_health(2)
        heal(2)
    if not items_found.has(item_id):
        items_found.append(item_id)
    # Plasmid: genes handed over by another organism
    var gift = int(items.get_item(item_id).get("mods", {}).get("gift", 0))
    for a in adaptations.roll(adaptations_taken, gift):
        grant_adaptation(a.id)
    recompute_stats()

    health_changed.emit(health, max_health)
    stats_changed.emit(dna_biomass, keys)

func die():
    SoundManager.play_sfx("player_hurt", 0.7)
    player_died.emit()
    set_physics_process(false)
    set_process(false)
    
    var burst = CPUParticles2D.new()
    burst.position = global_position
    burst.amount = 48
    burst.lifetime = 1.2
    burst.one_shot = true
    burst.explosiveness = 0.95
    burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
    burst.emission_sphere_radius = 10.0
    burst.initial_velocity_min = 80.0
    burst.initial_velocity_max = 320.0
    burst.gravity = Vector2(0, 0)
    burst.scale_amount_min = 3.0
    burst.scale_amount_max = 8.0
    burst.color = current_modulate * Color(1, 1, 1, 0.9)
    get_parent().add_child(burst)
    burst.restart()
    
    var tween = create_tween()
    tween.tween_property($Sprite2D, "modulate", Color(1.0, 1.0, 1.0, 0.0), 0.5)

# 0 when the form lacks that sense, else its 1-10 rating
func sense_of(kind: String) -> int:
    return int(sense_profile.get(kind, 0))

# Touch: feelers brush aside some shots before they land (Tear.gd), 3% a level
func feelers_deflect() -> bool:
    return randf() < sense_of("Touch") * 0.03

# Chemical sense: blood in the water, wounded prey takes 3% more a level
func taste_bonus() -> float:
    return sense_of("Chemical sense") * 0.03
