# Main.gd
extends Node2D

@onready var hud = $HUD
@onready var player = $Player
# Not physics-interpolated (Main.tscn): it moves only by tweens and shake,
# so it draws exactly where it is set each frame
@onready var camera = $Camera2D
@onready var transition_rect = $TransitionLayer/ColorRect

var level_gen = preload("res://LevelGenerator.gd")
var room_scene = preload("res://Room.tscn")
var fauna = preload("res://data/Fauna.gd")
var era_look = preload("res://data/EraLook.gd")
const Worlds = preload("res://data/Worlds.gd")
const Endgame = preload("res://data/Endgame.gd")

var floor_number: int = 1
var dungeon_rooms: Dictionary = {}
var current_room_pos: Vector2i = Vector2i(4, 4)
var current_room_node = null
var is_transitioning: bool = false

var camera_shake_amount: float = 0.0

func _ready():
    preload("res://data/ArtStyles.gd").apply_environment($WorldEnvironment.environment, SettingsManager.art_style)
    SettingsManager.art_style_changed.connect(func(id): preload("res://data/ArtStyles.gd").apply_environment($WorldEnvironment.environment, id))
    add_to_group("main")
    setup_inputs()
    
    # Connect player signals to HUD
    player.health_changed.connect(hud.update_health)
    player.health_changed.connect(_on_player_health_feedback)
    Engine.time_scale = 1.0 # in case a restart happened mid hit-stop
    player.stats_changed.connect(hud.update_inventory)
    player.dna_changed.connect(hud.update_dna)
    player.elements_changed.connect(hud.update_elements)
    player.player_died.connect(_on_player_died)
    if hud.has_method("update_discharge_cooldown"):
        player.discharge_updated.connect(hud.update_discharge_cooldown)
    hud.evolution_selected.connect(_on_evolution_selected)
    hud.adaptation_selected.connect(player.apply_adaptation)
    player.creature_changed.connect(_on_player_creature_changed)
    hud.adaptation_selected.connect(func(_id): check_challenges())
    
    SettingsManager.set_brightness(SettingsManager.brightness)
    
    start_new_game()
    # How-to-play card; tools/*.gd drive the game from a script, so skip it there
    if get_tree().get_script() == null:
        hud.show_era_card(1, hud.lineages.get_form(""))

func setup_inputs():
    var inputs = {
        "move_left": [KEY_A, KEY_LEFT],
        "move_right": [KEY_D, KEY_RIGHT],
        "move_up": [KEY_W, KEY_UP],
        "move_down": [KEY_S, KEY_DOWN],
        "shoot_left": [KEY_J],
        "shoot_right": [KEY_L],
        "shoot_up": [KEY_I],
        "shoot_down": [KEY_K],
        "dash": [KEY_SHIFT, KEY_SPACE],
        "discharge": [KEY_E, KEY_Q]
    }
    for action in inputs:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        for key in inputs[action]:
            var ev = InputEventKey.new()
            ev.physical_keycode = key
            InputMap.action_add_event(action, ev)
            
    # Also bind Middle Mouse Button to discharge
    var mouse_ev = InputEventMouseButton.new()
    mouse_ev.button_index = MOUSE_BUTTON_MIDDLE
    InputMap.action_add_event("discharge", mouse_ev)

func is_basin_room(grid_pos: Vector2i) -> bool:
    return dungeon_rooms.has(grid_pos) and preload("res://Room.gd").is_basin(dungeon_rooms[grid_pos])

# The camera's x for a spot in a room: centred on it, but never past the
# room's ends. A room exactly the screen's width pins it at 960; an open
# basin (Room.is_basin) lets it follow the player across.
func camera_x_for(room, x: float) -> float:
    var m: float = room.side_margin if room and is_instance_valid(room) else 0.0
    var half = get_viewport().get_visible_rect().size.x * 0.5
    var lo = -m + half
    var hi = 1920.0 + m - half
    if lo >= hi:
        return 960.0
    return clampf(x, lo, hi)

# Close camera (SettingsManager.close_camera): the view leans in so what you
# can see fills the screen instead of a small lit spot in a black room, then
# glides after you, a little ahead of where you swim. Never past the room.
const CAM_MAX_ZOOM := 1.8
var cam_zoom: float = 1.0
var cam_look := Vector2.ZERO

# How close to frame a sight this wide (world px, VisionFog.light_radius()):
# the soft edge of sight reaches just inside the top and bottom of the screen
func zoom_for_sight(sight: float) -> float:
    if not SettingsManager.close_camera or sight <= 0.0:
        return 1.0
    var half_h = get_viewport().get_visible_rect().size.y * 0.5
    return clampf(half_h * 0.95 / (sight * 1.6), 1.0, CAM_MAX_ZOOM)

# Where the camera sits to frame a spot in a room at a zoom
func camera_pos_for(room, at: Vector2, zoom: float = -1.0) -> Vector2:
    if zoom <= 0.0:
        zoom = cam_zoom
    var m: float = room.side_margin if room and is_instance_valid(room) else 0.0
    var half = get_viewport().get_visible_rect().size * 0.5 / zoom
    var lo = Vector2(-m + half.x, half.y)
    var hi = Vector2(1920.0 + m - half.x, 1080.0 - half.y)
    var out = Vector2(960.0, 540.0)
    if lo.x < hi.x:
        out.x = clampf(at.x, lo.x, hi.x)
    if lo.y < hi.y:
        out.y = clampf(at.y, lo.y, hi.y)
    return out

func _target_zoom() -> float:
    var fog = get_node_or_null("VisionFog")
    if fog == null or not fog.has_method("light_radius"):
        return 1.0
    # The eased sight, ignoring cave/pitch dimming so dark rooms don't lurch
    return zoom_for_sight(fog.radius)

func _process(delta: float):
    # Follow the player across an open basin
    if not is_transitioning and current_room_node and is_instance_valid(current_room_node) and player:
        cam_zoom = lerpf(cam_zoom, _target_zoom(), 1.0 - exp(-delta * 2.5))
        camera.zoom = Vector2(cam_zoom, cam_zoom)
        # Follow the body where it is drawn this frame (it is interpolated)
        # and lean a little toward where it is heading
        var ahead: Vector2 = player.velocity * 0.14 if "velocity" in player else Vector2.ZERO
        cam_look = cam_look.lerp(ahead.limit_length(110.0), 1.0 - exp(-delta * 3.0))
        var want = camera_pos_for(current_room_node, player.drawn_position() + cam_look)
        camera.position = camera.position.lerp(want, 1.0 - exp(-delta * 7.0))
        # Now, so the fog and sense marks drawn this frame use this view
        camera.force_update_scroll()
        # The chart's "you are here" moves along an open basin
        if current_room_node.side_margin > 400.0 and Engine.get_process_frames() % 12 == 0 and hud.minimap_ctrl:
            hud.minimap_ctrl.queue_redraw()
    # Process camera shake
    if camera_shake_amount > 0:
        camera.offset = Vector2(
            randf_range(-camera_shake_amount, camera_shake_amount),
            randf_range(-camera_shake_amount, camera_shake_amount)
        )
        camera_shake_amount = move_toward(camera_shake_amount, 0.0, delta * 40.0)
    else:
        camera.offset = Vector2.ZERO
        
    # Check restart key
    if (hud.game_over_screen.visible or hud.victory_screen.visible) and hud.end_screen_ready():
        if Input.is_key_pressed(KEY_R):
            get_tree().paused = false
            get_tree().reload_current_scene()

func _input(event: InputEvent):
    # Tap anywhere to restart on touch screens (no R key on a phone)
    # A on the gamepad does the same
    var pad_a = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A
    if (event is InputEventScreenTouch and event.pressed) or pad_a:
        if (hud.game_over_screen.visible or hud.victory_screen.visible) and hud.end_screen_ready():
            get_tree().paused = false
            get_tree().reload_current_scene()

func _notification(what: int):
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        hud.back_pressed()
    elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        # Switching apps or tabs mid-fight shouldn't cost the run
        flush_bank()
        if get_tree().get_script() == null and player.health > 0:
            hud.auto_pause()

func shake_camera(amount: float):
    if not SettingsManager.screen_shake:
        return
    # Phones are held close to the eyes; keep the shake gentler there
    if TouchControls.should_show():
        amount *= 0.6
    camera_shake_amount = max(camera_shake_amount, amount)

# Freeze-frame on big impacts: time nearly stops for a moment. The timer runs
# in real time so it always ends; only the newest hit-stop restores the speed.
var hit_stop_id: int = 0

func hit_stop(duration: float, time_scale: float = 0.05):
    if get_tree().paused:
        return
    hit_stop_id += 1
    var my_id = hit_stop_id
    Engine.time_scale = time_scale
    await get_tree().create_timer(duration, true, false, true).timeout
    if my_id == hit_stop_id:
        Engine.time_scale = 1.0

var last_player_health: int = -1

func _on_player_health_feedback(health, _max_health):
    if last_player_health >= 0 and health < last_player_health:
        hit_this_floor = true
        hit_this_room = true
        hit_stop(0.07)
        hud.flash_hurt()
        PadInput.rumble(0.55, 0.18)
    last_player_health = health

var progress = preload("res://data/Progress.gd")
var hit_this_floor: bool = false
var hit_this_room: bool = false

# Lifetime counts that open GROW parts (data/Unlocks.gd). The floor quests
# that used to hang off these events were removed (kuro: too much going on).
func field_event(event: String, amount: int = 1):
    if event.begins_with("eat:"):
        tally(event, amount)
        tally("eat_all", amount)
    elif event == "seep":
        tally("seep", amount)

func start_new_game():
    floor_number = 1
    Worlds.sea = false # floors 1-3 are sea anyway; advance_floor picks 4 and 5
    Worlds.finale = false
    generate_floor()
    # Parts grown into the lineage on the main menu GROW page
    if get_tree().get_script() == null:
        apply_lineage(progress.lineage_ranks())

func apply_lineage(ranks: Dictionary):
    for id in ranks:
        for i in int(ranks[id]):
            player.grant_adaptation(id)
    player.health = player.max_health

# ---- The bank: everything eaten goes to the lineage (data/Progress.gd) ----
# Elements in hand are what you can still spend in this run (healing, the
# clutch); the bank follows them, so spending in the run banks less. Written
# on each cleared room, new floor, run end, quitting and app switch.
var bank_synced: Dictionary = {}

func _exit_tree():
    flush_bank() # quitting to the menu or restarting keeps what you ate

# Counts for the GROW page goals, saved with the bank
var run_tally: Dictionary = {}

func tally(key: String, n: int = 1):
    run_tally[key] = int(run_tally.get(key, 0)) + n

func flush_bank(force: bool = false):
    if (get_tree().get_script() != null and not force) or player == null:
        return
    progress.add_stats(run_tally)
    run_tally = {}
    var delta := {}
    for el in player.elements:
        var d = float(player.elements[el]) - float(bank_synced.get(el, 0.0))
        if absf(d) > 0.001:
            delta[el] = d
    for el in bank_synced:
        if not player.elements.has(el):
            delta[el] = -float(bank_synced[el])
    progress.add_to_bank(delta)
    bank_synced = player.elements.duplicate()

# Saves a challenge and announces it the first time it is completed
func complete_challenge(id: String):
    if get_tree().get_script() != null:
        return # tools/*.gd runs shouldn't fill the real save
    if progress.complete(id):
        var c = progress.get_challenge(id)
        var f = hud.lineages.get_form(c.lineage)
        var nm = String(f.get("name", "")).to_lower().capitalize()
        SoundManager.play_sfx("level_up", 0.9)
        hud.show_item_banner("CHALLENGE: " + c.name, "%s. %s can now be picked on the evolution cards." % [c.goal, nm], true, -1.0, "New lineage: " + nm)

# Codex, form and adaptation challenges, checked whenever they could change
func check_challenges():
    var found = player.codex.load_discovered().size()
    if found >= 10:
        complete_challenge("codex_10")
    if found >= 25:
        complete_challenge("codex_25")
    if player.elements_eaten >= 60.0:
        complete_challenge("well_fed")
    var form = current_form()
    if form.get("clade_path", "").contains("Arthropoda"):
        complete_challenge("arthropod")

func generate_floor():
    hit_this_floor = false
    # The first world moves slower (data/Difficulty.gd FIRST_WORLD_PACE)
    preload("res://data/Difficulty.gd").pace = preload("res://data/Difficulty.gd").pace_for(floor_number)
    # Tests and screenshots can force the world (WORLD=sea / land)
    if Worlds.forced() != "" and Worlds.splits(floor_number):
        Worlds.sea = Worlds.forced() == "sea"
    # A key belongs to its own floor: a spare one never opens the next
    if player.keys > 0:
        player.keys = 0
        player.stats_changed.emit(player.dna_biomass, 0)
    hud.update_floor(floor_number)
    if floor_number == 1:
        SoundManager.new_run()
    SoundManager.play_music(SoundManager.music_for_floor(floor_number))
    
    if floor_number == 1:
        specials_seen = []
        behaviours_seen = {}
    if Endgame.gauntlet():
        # FOSSIL GAUNTLET: each era is its boss and nothing else; healed
        # for every fight (data/Endgame.gd)
        dungeon_rooms = level_gen.generate_gauntlet_level()
        player.health = player.max_health
        player.health_changed.emit(player.health, player.max_health)
    else:
        dungeon_rooms = level_gen.generate_level(floor_number, specials_seen)
        place_lair()
        place_your_fossil()
    for pos in dungeon_rooms:
        if dungeon_rooms[pos].special != "":
            specials_seen.append(dungeon_rooms[pos].special)
    # A follower (rooms/Companion.gd) stays for one era
    for c in get_tree().get_nodes_in_group("companions"):
        c.queue_free()
    current_room_pos = Vector2i(4, 4)
    
    # Position player at 1080p center
    player.global_position = Vector2(960, 540)
    player.velocity = Vector2.ZERO
    player.reset_physics_interpolation() # teleport, don't glide there
    
    load_room(current_room_pos)
    hud.update_minimap(dungeon_rooms, current_room_pos)
    # The era page (HUD.show_era_card) shows the wildlife now;
    # this note stays for the pause screen's "last discovery"
    hud.last_banner = ["WILDLIFE OF THIS ERA", fauna.describe_floor(floor_number, true)]
    if floor_number >= 3:
        complete_challenge("ordovician")

var specials_seen: Array = [] # special room kinds dealt this run (LevelGenerator)
var behaviours_seen: Dictionary = {} # data/Behaviours.gd ids shown this run
var behaviour_quiet_until: int = 0

func load_room(grid_pos: Vector2i):
    hud.hide_boss_health()
    
    if current_room_node:
        if current_room_node.has_method("save_room_state"):
            current_room_node.save_room_state()
        current_room_node.queue_free()
        
    var room_data = dungeon_rooms[grid_pos]
    room_data.visited = true
    hit_this_room = false
    
    current_room_node = room_scene.instantiate()
    current_room_node.position = Vector2.ZERO
    add_child(current_room_node)
    move_child(current_room_node, 0)
    
    current_room_node.setup_room(room_data, floor_number)
    current_room_node.room_transition_requested.connect(_on_room_transition_requested)
    
    update_ambient_lighting(room_data.type)
    
    cam_zoom = _target_zoom()
    camera.zoom = Vector2(cam_zoom, cam_zoom)
    cam_look = Vector2.ZERO
    camera.position = camera_pos_for(current_room_node, player.global_position if player else Vector2(960, 540))
    hud.update_minimap(dungeon_rooms, current_room_pos)

# Mid-fight: no growing until the room is clear (HUD.show_grow_screen)
func in_combat() -> bool:
    if is_transitioning or current_room_node == null or not is_instance_valid(current_room_node):
        return false
    return current_room_node.has_method("in_combat") and current_room_node.in_combat()

func get_room_type(grid_pos: Vector2i) -> int:
    if dungeon_rooms.has(grid_pos):
        return dungeon_rooms[grid_pos].type
    return -1

func is_room_visited(grid_pos: Vector2i) -> bool:
    if dungeon_rooms.has(grid_pos):
        return dungeon_rooms[grid_pos].visited
    return false

func register_boss(boss_node: Node):
    SoundManager.play_sfx("boss_intro")
    SoundManager.play_music(SoundManager.boss_music_for_floor(floor_number))
    boss_node.boss_health_changed.connect(hud.show_boss_health)
    boss_node.enemy_died.connect(hud.hide_boss_health)
    var boss_floor_color = get_boss_floor_color(floor_number)
    if has_node("CanvasModulate"):
        var tween = create_tween()
        tween.tween_property($CanvasModulate, "color", boss_floor_color, 0.6)

func get_boss_floor_color(floor_num: int) -> Color:
    return era_look.get_look(floor_num).boss_tint * (SettingsManager.brightness / 1.2) * finale_tint()

# -------------------------------------------------------------
# Smooth 1080p Sliding Camera Room Transition with Anti-Loop Lock
# -------------------------------------------------------------
func _on_room_transition_requested(direction: Vector2i):
    if is_transitioning or player.door_cooldown > 0:
        return
        
    var target_pos = current_room_pos + direction
    if not dungeon_rooms.has(target_pos):
        return
        
    is_transitioning = true
    player.set_physics_process(false)
    player.door_cooldown = 0.5
    
    # Save current room state (surviving pickups, pedestals, shop items)
    if current_room_node and current_room_node.has_method("save_room_state"):
        current_room_node.save_room_state()
    
    # Delete active projectiles on room transition
    for tear in get_tree().get_nodes_in_group("tears"):
        tear.queue_free()
        
    # 1080p full screen offset
    # Rooms are 1920px plus a side margin on wide screens (Room.side_margin)
    var margin = current_room_node.side_margin if current_room_node else 0.0
    var next_room_data = dungeon_rooms[target_pos]
    next_room_data.visited = true
    
    var next_room_node = room_scene.instantiate()
    add_child(next_room_node)
    move_child(next_room_node, 0)
    next_room_node.entry_dir = direction
    next_room_node.setup_room(next_room_data, floor_number)
    # Open basins are wider than the screen: line the next room's near edge
    # up with this room's far edge, whatever either one's width
    var next_margin: float = next_room_node.side_margin
    var room_offset = Vector2(direction.x * (1920 + margin + next_margin), direction.y * 1080)
    next_room_node.position = room_offset
    margin = next_margin
    
    # Safe entry position inside new room (safely away from door trigger area)
    var local_enter_pos = Vector2(960, 540)
    if direction == Vector2i.UP:
        local_enter_pos = Vector2(960, 840) # Spawn well above bottom door (y=988)
    elif direction == Vector2i.DOWN:
        local_enter_pos = Vector2(960, 240) # Spawn well below top door (y=92)
    elif direction == Vector2i.LEFT:
        local_enter_pos = Vector2(1660 + margin, 540) # Spawn well left of right door
    elif direction == Vector2i.RIGHT:
        local_enter_pos = Vector2(260 - margin, 540) # Spawn well right of left door
        
    var target_player_world_pos = local_enter_pos + room_offset
    cam_look = Vector2.ZERO
    var target_cam_pos = camera_pos_for(next_room_node, local_enter_pos) + room_offset
    
    SoundManager.play_sfx("door_open", 1.1, -4.0)
    
    var target_ambient = get_room_theme_color(next_room_data.type)
    # The tween moves the player every frame; draw it there directly
    player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    var tween = create_tween()
    tween.set_parallel(true)
    tween.tween_property(camera, "position", target_cam_pos, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
    tween.tween_property(player, "global_position", target_player_world_pos, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
    tween.tween_property($CanvasModulate, "color", target_ambient, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
    
    tween.chain().tween_callback(func():
        if current_room_node:
            current_room_node.queue_free()
            
        current_room_node = next_room_node
        current_room_node.position = Vector2.ZERO
        current_room_node.room_transition_requested.connect(_on_room_transition_requested)
        
        camera.position = camera_pos_for(current_room_node, local_enter_pos)
        player.global_position = local_enter_pos
        player.velocity = Vector2.ZERO
        player.door_cooldown = 0.4
        # Both jumped back to the origin together with the camera
        current_room_node.reset_physics_interpolation()
        player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
        player.reset_physics_interpolation()
        player.invincibility_time = 0.8 # Buffer to prevent immediate contact damage
        
        current_room_pos = target_pos
        room_entered_at = Time.get_ticks_msec()
        hud.update_minimap(dungeon_rooms, current_room_pos)
        
        player.set_physics_process(true)
        is_transitioning = false
    )

var advancing: bool = false
var room_entered_at: int = 0 # when the last room change finished (Door.gd hints)

# pick: the world an amphibious form chose at the trapdoor ("sea"/"land")
func advance_floor(pick: String = ""):
    # The trapdoor can report the player more than once during the fade
    if advancing:
        return
    if floor_number >= 5:
        if pick == "finale" and not Worlds.finale:
            enter_finale()
            return
        record_run(true)
        hud.show_victory(player.get_evolution_summary())
        player.set_physics_process(false)
        return
        
    floor_number += 1
    advancing = true
    # From the Carboniferous on, sea animals and land animals go to
    # different worlds (data/Worlds.gd)
    Worlds.sea = Worlds.sea_for(floor_number, current_form().get("id", ""), pick)
    
    transition_rect.visible = true
    transition_rect.color.a = 0.0
    player.set_physics_process(false)
    
    var tween = create_tween()
    tween.tween_property(transition_rect, "color:a", 1.0, 0.4)
    tween.tween_callback(func():
        for tear in get_tree().get_nodes_in_group("tears"):
            tear.queue_free()

        for pickup in get_tree().get_nodes_in_group("pickups"):
            pickup.queue_free()
            
        generate_floor()
    )
    tween.tween_property(transition_rect, "color:a", 0.0, 0.4)
    tween.tween_callback(func():
        transition_rect.visible = false
        advancing = false
        player.set_physics_process(true)
        flush_bank()
        # Arthropods shed their skin for each new era
        player.molt_into_era()
        apply_air()
        if get_tree().get_script() == null:
            hud.show_era_card(floor_number, current_form())
    )

# ---- Secret lairs (data/Endgame.gd LAIRS) ----
# Once open, floor 4 hides a giant in one dead-end fight room
func place_lair():
    if floor_number != Endgame.LAIR_FLOOR or Worlds.finale or not Endgame.is_unlocked("lairs"):
        return
    var want = Endgame.lair_for(Worlds.sea)
    var spots: Array = []
    for pos in dungeon_rooms:
        var r = dungeon_rooms[pos]
        if r.type == 1 and r.special == "" and r.connections.size() == 1 and pos.distance_to(Vector2i(4, 4)) > 1.5:
            spots.append(r)
    if spots.is_empty():
        for pos in dungeon_rooms:
            var r = dungeon_rooms[pos]
            if r.type == 1 and r.special == "":
                spots.append(r)
    if spots.is_empty():
        return
    var r = spots.pick_random()
    r.lair = want
    r.waves_left = 0

# Your last run's creature lies fossilised in one fight room of the era it
# died in (rooms/YourFossil.gd). Only the run just before this one, so it's
# always a fresh body, and only once.
func place_your_fossil():
    if Worlds.finale or Endgame.gauntlet():
        return
    var history: Array = progress.history()
    if history.is_empty():
        return
    var last: Dictionary = history[-1]
    var path: Array = last.get("path", [])
    if last.get("won", false) or last.get("fossil_found", false) or path.is_empty():
        return
    if int(last.get("era", 0)) != floor_number or int(last.get("world_era", floor_number)) != Worlds.era(floor_number):
        return
    var spots: Array = []
    for pos in dungeon_rooms:
        var r = dungeon_rooms[pos]
        if r.type == 1 and r.special == "" and r.lair == "":
            spots.append(r)
    if spots.is_empty():
        return
    spots.pick_random().your_fossil = {
        "form": String(path[-1]), "form_name": String(last.get("form", "")),
        "killer": String(last.get("killer", "")), "era": floor_number, "index": history.size() - 1,
    }

func on_lair_cleared(id: String):
    tally("lair:" + id)
    SoundManager.play_music(SoundManager.music_for_floor(floor_number))
    update_ambient_lighting(1)
    var info = Endgame.LAIRS[id]
    hud.show_item_banner("LAIR CLEARED: " + String(info.name).to_upper(), info.fact, false, 3.2, "An item was left in its lair")

# ---- The Great Dying (data/Endgame.gd) ----
# Once a run has been won, the Permian boss leaves two ways down: one ends
# the run as before, the other goes on into the end-Permian extinction, a
# second floor 5 in the same world with its own last boss
func finale_open() -> bool:
    return Endgame.gauntlet() or Endgame.is_unlocked("great_dying")

func enter_finale():
    advancing = true
    Worlds.finale = true
    transition_rect.visible = true
    transition_rect.color = Color(0.25, 0.05, 0.02, 0.0)
    player.set_physics_process(false)
    SoundManager.play_sfx("boss_roar", 0.45)
    var tween = create_tween()
    tween.tween_property(transition_rect, "color:a", 1.0, 0.9)
    tween.tween_callback(func():
        for tear in get_tree().get_nodes_in_group("tears"):
            tear.queue_free()
        for pickup in get_tree().get_nodes_in_group("pickups"):
            pickup.queue_free()
        generate_floor()
    )
    tween.tween_property(transition_rect, "color:a", 0.0, 0.9)
    tween.tween_callback(func():
        transition_rect.visible = false
        transition_rect.color = Color(0, 0, 0, 0)
        advancing = false
        player.set_physics_process(true)
        flush_bank()
        if get_tree().get_script() == null:
            hud.show_era_card(floor_number, current_form())
    )

# The Carboniferous coal-swamp air held far more oxygen than today's, and
# arthropods, which breathe through fine tubes oxygen has to diffuse along,
# grew to giant sizes: arthropod forms get an extra heart on land in era 4
const AIR_FACT = "Late Carboniferous air was about 35% oxygen, against 21% today. Insects, millipedes and spiders breathe through fine tubes that oxygen has to seep along, so richer air is thought to be why they grew so big: the griffinfly Meganeura spanned 70 cm and Arthropleura grew longer than 2 m."

func apply_air():
    var hp = 2 if Worlds.era(floor_number) == 4 and player.is_arthropod() else 0
    var had = player.air_bonus
    player.set_air_bonus(hp)
    if hp > had:
        player.popup_text(player.global_position + Vector2(0, -80), "OXYGEN-RICH AIR: +1 HEART", Color(0.85, 0.95, 0.75))
        hud.note_journal("HIGH OXYGEN", AIR_FACT)
    elif hp < had:
        player.popup_text(player.global_position + Vector2(0, -80), "THINNER AIR: -1 HEART", Color(0.9, 0.8, 0.7))

# A species eaten for the first time joins the fossil record (main menu)
func note_new_fossil(species: String):
    player.popup_text(player.global_position + Vector2(0, -60), "NEW FOSSIL: " + species.to_upper(), Color(0.98, 0.76, 0.38))

# First time a hunt is watched: a short tag over the hunter; the fossil
# record lists it from now on (data/FoodWeb.gd, MainMenu.fossil_row)
func note_new_hunt(hunter: String, prey: String, pos: Vector2):
    var text = "%s EATS %s" % [hunter.to_upper(), prey.to_upper()]
    # Keep the whole tag inside the room, even when the catch is by a wall
    var o = current_room_node.global_position if current_room_node else Vector2.ZERO
    var w = text.length() * 21.0
    pos.x = clamp(pos.x, o.x + 110.0, o.x + 1860.0 - w)
    pos.y = clamp(pos.y, o.y + 220.0, o.y + 1000.0)
    player.popup_text(pos + Vector2(0, -40), text, Color(0.98, 0.76, 0.38))

# The first time this run you see a real behaviour (data/Behaviours.gd):
# a small tag, and the fact in the field journal. Only if it happened where
# you could see it.
func note_behaviour(id: String, where: Vector2 = Vector2.INF):
    if behaviours_seen.has(id) or player == null or not is_instance_valid(player):
        return
    if where != Vector2.INF and where.distance_to(player.global_position) > 820.0:
        return
    # One at a time, so a burst of new sights doesn't stack up tags
    var now = Time.get_ticks_msec()
    if now < behaviour_quiet_until:
        return
    var b = preload("res://data/Behaviours.gd").ALL.get(id, {})
    if b.is_empty():
        return
    behaviour_quiet_until = now + 6000
    behaviours_seen[id] = true
    preload("res://data/Codex.gd").note_behaviour(id)
    hud.show_item_banner(b.title, b.fact, false, 3.0, b.short, preload("res://data/Behaviours.gd").sheet(id))

# An animal sketched from life (rooms/FieldSketch.gd)
func note_sketch(species: String, fact: String, pic: String = ""):
    tally("sketch")
    hud.show_item_banner("FIELD SKETCH: " + species.to_upper(), fact, false, 3.0, "You know its weak spots: hits on it land harder this run", pic)

# The first time you see a kind of trace being made (rooms/TraceLayer.gd)
func note_new_trace(id: String):
    var t = preload("res://data/Traces.gd").TRACES[id]
    hud.show_item_banner("TRACE FOSSIL: " + String(t.name).to_upper(), t.fact, false, 3.2, t.short)

func display_item_banner(title: String, desc: String, hold: float = -1.0, short: String = ""):
    hud.show_item_banner(title, desc, false, hold, short)

func on_boss_defeated(f_num: int):
    # A poison tick or acid pool can finish the boss after you have died:
    # the game over screen stands, no victory or evolution on top of it
    if player.health <= 0:
        return
    tally("boss:%d" % f_num)
    if Endgame.gauntlet() and current_room_node and not Worlds.finale:
        # The rush has no other rooms to find things in: each boss pays out
        current_room_node.spawn_treasure_pedestal(current_room_node.GAUNTLET_PRIZE_AT)
    if f_num == 1:
        complete_challenge("ediacaran")
    if not hit_this_floor:
        complete_challenge("untouched")
    if f_num >= 5:
        complete_challenge("survivor")
    SoundManager.play_music(SoundManager.music_for_floor(f_num))
    if f_num >= 5 and Worlds.finale:
        # The last giant of the Great Dying is down: the lineage made it
        # through into the Triassic
        tally("gauntlet_won" if Endgame.gauntlet() else "finale_won")
        if Endgame.deep_time() and not Endgame.gauntlet():
            tally("deep_won")
        record_run(true)
        hud.show_victory(player.get_evolution_summary())
        player.set_physics_process(false)
        return
    if f_num >= 5 and finale_open() and current_room_node and current_room_node.has_method("spawn_trapdoor"):
        # Two ways down: the end of the run, or on into the extinction
        # (Room.spawn_trapdoor)
        current_room_node.spawn_trapdoor()
        return
    if f_num >= 5:
        # Ultimate Final Boss Defeated!
        record_run(true)
        hud.show_victory(player.get_evolution_summary())
        player.set_physics_process(false)
        return
        
    # Trigger biological evolution selection for Floors 1 to 4 with current phylogenetic path
    hud.show_evolution_modal(f_num, player.evolution_choices)

func _on_evolution_selected(floor_num: int, choice_index: int):
    player.apply_evolution(floor_num, choice_index)
    check_challenges()
    # The new form and its attack are shown on the next era's card
    if current_room_node and current_room_node.has_method("spawn_trapdoor"):
        current_room_node.spawn_trapdoor()

# The biomass bar is full: after a short beat, offer three adaptations.
# Waits while another card or menu has the game paused.
var adaptation_offer_queued: bool = false

func offer_adaptation():
    if adaptation_offer_queued:
        return
    adaptation_offer_queued = true
    await get_tree().create_timer(0.35).timeout
    while get_tree().paused or hud.is_card_up():
        await get_tree().create_timer(0.25).timeout
    adaptation_offer_queued = false
    if player.health <= 0:
        return
    hud.show_adaptation_modal(player.adaptations.roll(player.adaptations_taken), player.adaptations_taken)

# The player's current form; a refine keeps the last real form on the path
func current_form() -> Dictionary:
    var choices = player.evolution_choices.duplicate()
    while choices.size() > 0 and not hud.lineages.has_form(hud.lineages.path_key(choices)):
        choices.pop_back()
    return hud.lineages.get_form(hud.lineages.path_key(choices))

func _on_player_creature_changed(c_name: String, _c_clade: String, _c_color: Color):
    hud.set_current_creature(c_name)
    $VisionFog.set_vision(player.vision)
    $VisionFog.set_sense(player.sense, player.sense_kind, player.sense_profile)
    hud.update_floor(floor_number)

func get_room_theme_color(room_type: int) -> Color:
    var b = SettingsManager.brightness / 1.2
    # Each era has its own light (data/EraLook.gd); special rooms shade it
    var era_tint: Color = era_look.get_look(floor_number).tint
    match room_type:
        2: return era_tint * Color(0.92, 1.05, 0.95) * b # Treasure
        4: return era_tint * Color(1.05, 0.98, 0.85) * b # Shop
        3: return get_boss_floor_color(floor_number) # Boss
        _: return era_tint * b * finale_tint()

# Ash-red light over the whole of the Great Dying
func finale_tint() -> Color:
    return Color(1.08, 0.82, 0.72) if Worlds.finale else Color.WHITE

func update_ambient_lighting(target_type: int = -1):
    if not has_node("CanvasModulate"):
        return
    var r_type = target_type
    if r_type < 0:
        r_type = get_room_type(current_room_pos)
    $CanvasModulate.color = get_room_theme_color(r_type)

# Furthest era and run count for the main menu (not from tools/*.gd runs)
var run_recorded: bool = false

func record_run(won: bool) -> bool:
    flush_bank()
    if get_tree().get_script() != null or run_recorded or Endgame.gauntlet():
        return false # a boss rush isn't a run on the record
    run_recorded = true
    # How far each branch of the tree you belong to has got
    var reach := {}
    for id in preload("res://data/Reproduction.gd").ancestry(player.current_character_id):
        reach["reach:" + id] = floor_number
    progress.add_stats({}, reach)
    # The lineage you walked, as form ids, for the past-runs page
    var ids: Array = []
    var L = player.lineages
    for n in range(player.evolution_choices.size() + 1):
        var key = L.path_key(player.evolution_choices.slice(0, n))
        if L.has_form(key) and (ids.is_empty() or ids[-1] != L.get_form(key).id):
            ids.append(L.get_form(key).id)
    return progress.record_run(floor_number, player.current_character_name, won, {
        "path": ids,
        "world_era": Worlds.era(floor_number),
        "deep": Endgame.deep_time(),
        # A death in the Great Dying still counts the Permian win
        "finale": ("won" if player.health > 0 else "died") if Worlds.finale else "",
        "killer": player.last_hurt_by if (not won or (Worlds.finale and player.health <= 0)) else "",
        "kills": player.kills,
        "parts": player.adaptations_taken.size(),
    })

# ---- Your clutch (GROW screen, data/Reproduction.gd) ----
# One clutch at a time, left in a cleared room of this floor. Dying on this
# floor hatches it; going down to the next era leaves it behind.
var clutch_floor: int = 0
var clutch_room: Vector2i = Vector2i.ZERO
var clutch_pos: Vector2 = Vector2.ZERO
var hatching: bool = false

func has_clutch() -> bool:
    return clutch_floor == floor_number

func can_lay_clutch() -> bool:
    if has_clutch() or hatching or is_transitioning or player == null or player.health <= 0:
        return false
    if current_room_node == null or in_combat():
        return false
    return current_room_node.room_data != null and current_room_node.room_data.cleared

func lay_clutch(world_pos: Vector2):
    var local = current_room_node.to_local(world_pos)
    # Keep it clear of the walls and doors
    local.x = clamp(local.x, 260.0, 1660.0)
    local.y = clamp(local.y, 230.0, 850.0)
    clutch_floor = floor_number
    clutch_room = current_room_pos
    clutch_pos = local
    current_room_node.room_data.clutch_pos = local
    current_room_node.room_data.clutch_hatched = false
    current_room_node.add_clutch()

# A molted skin stays in the room (rooms/Exuvia.gd)
func add_exuvia(world_pos: Vector2, rot: float, form: String, parts: Dictionary):
    if current_room_node == null or current_room_node.room_data == null:
        return
    var e = {"pos": current_room_node.to_local(world_pos), "rot": rot, "form": form, "parts": parts, "eaten": false}
    current_room_node.room_data.exuviae.append(e)
    current_room_node.add_exuvia(e)

func _hatch_from_clutch():
    hatching = true
    tally("hatch")
    clutch_floor = 0
    var data = dungeon_rooms[clutch_room]
    data.clutch_hatched = true
    await get_tree().create_timer(1.1, true, false, true).timeout
    transition_rect.visible = true
    transition_rect.color.a = 0.0
    var tween = create_tween()
    tween.tween_property(transition_rect, "color:a", 1.0, 0.45)
    await tween.finished
    for tear in get_tree().get_nodes_in_group("tears"):
        tear.queue_free()
    current_room_pos = clutch_room
    player.global_position = clutch_pos
    load_room(clutch_room)
    SoundManager.play_music(SoundManager.music_for_floor(floor_number))
    player.hatch(clutch_pos, preload("res://data/Reproduction.gd").hatch_health(player.current_character_id, player.max_health))
    var t2 = create_tween()
    t2.tween_property(transition_rect, "color:a", 0.0, 0.45)
    await t2.finished
    transition_rect.visible = false
    hatching = false

func _on_player_died():
    if hatching:
        return # a blow landing on the body while the young one hatches
    if has_clutch():
        _hatch_from_clutch()
        return
    # Dying in the Great Dying: the run already beat the Permian
    var record = record_run(Worlds.finale)
    hud.show_game_over({
        "record": record,
        "floor": floor_number,
        "era": Worlds.era(floor_number),
        "form": player.current_character_name,
        "kills": player.kills,
        "killed_by": player.last_hurt_by,
        "rooms": dungeon_rooms.values().filter(func(r): return r.cleared and r.type == 1).size(),
    })
