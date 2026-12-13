# AmbientLife.gd
# The water (or air) is never empty: tiny drifting life drawn in the room's
# ink, so it reads through the ink-sketch filter where pale glowing motes
# vanish into the paper. Sea eras carry plankton (specks of marine snow,
# diatoms, radiolarians and copepods that hop and glide); the Carboniferous
# air carries spore tetrads and fluff; the Permian carries tumbling ash.
# Everything rides a slow current that wanders over time, and swirls aside
# around you and the animals as you swim through it. A few motes float
# nearer the viewer and slide a little against the camera, for depth.
# One layer per room, just above the floor; one draw call (InkBatch.gd).
extends Node2D

const EraLook = preload("res://data/EraLook.gd")
const InkBatch = preload("res://InkBatch.gd")

enum { SPECK, SNOW, DIATOM, RADIOLARIAN, COPEPOD, TETRAD, FLUFF, ASH }

const PER_SCREEN := 420     # motes in a 1920x1080 room
const REDRAW_STEP := 1.0 / 62.0
const PUSH_REACH := 70.0    # how far past a body the water is stirred

var room: Node2D = null
var kind_name: String = "plankton"
var ink: Color = Color(0.24, 0.15, 0.08)
var time: float = 0.0
var since_draw: float = 1.0
var lo := Vector2.ZERO
var hi := Vector2(1920, 1080)

var pos := PackedVector2Array()
var push := PackedVector2Array()  # extra velocity from stirring and hops
var heading := PackedFloat32Array()
var depth := PackedFloat32Array()  # 0.5 deep (small, faint) .. 1.3 near the viewer
var size := PackedFloat32Array()
var phase := PackedFloat32Array()
var hop := PackedFloat32Array()    # copepods: seconds to the next kick
var kind := PackedInt32Array()

var pen = InkBatch.new()
var cam_rest := Vector2(960, 540)
var cam_now := Vector2(960, 540)

func setup(r: Node2D, floor_num: int, margin: float):
	room = r
	var look: Dictionary = EraLook.get_look(floor_num)
	kind_name = String(look.get("mote_kind", "plankton"))
	lo = Vector2(-margin - 40.0, -40.0)
	hi = Vector2(1920.0 + margin + 40.0, 1120.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(r.room_data.grid_pos) if r.get("room_data") else 0) + floor_num * 31
	var n := int(PER_SCREEN * (hi.x - lo.x) / 2000.0)
	for i in n:
		pos.append(Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y)))
		push.append(Vector2.ZERO)
		heading.append(rng.randf() * TAU)
		var d := rng.randf_range(0.5, 1.0)
		if rng.randf() < 0.1:
			d = rng.randf_range(1.15, 1.35) # a few near the viewer
		depth.append(d)
		phase.append(rng.randf() * TAU)
		hop.append(rng.randf_range(0.2, 2.0))
		var k := _pick_kind(rng)
		kind.append(k)
		size.append(rng.randf_range(1.0, 1.6) * d)

func _pick_kind(rng: RandomNumberGenerator) -> int:
	var x := rng.randf()
	match kind_name:
		"spores":
			return TETRAD if x < 0.45 else (FLUFF if x < 0.7 else SPECK)
		"ash":
			return ASH if x < 0.7 else SPECK
	if x < 0.42:
		return SPECK
	if x < 0.62:
		return SNOW
	if x < 0.78:
		return DIATOM
	if x < 0.88:
		return RADIOLARIAN
	return COPEPOD

func _ready():
	z_index = -3
	ink = EraLook.room_ink()
	set_process(true)

# The slow current: wanders in direction and strength over half a minute
func current() -> Vector2:
	var a := 0.6 + sin(time * 0.045) * 0.9 + sin(time * 0.11 + 1.3) * 0.3
	var s := 7.0 + sin(time * 0.07) * 3.0
	match kind_name:
		"ash":
			return Vector2(cos(a) * 6.0, 13.0 + s * 0.4)
		"spores":
			return Vector2(cos(a), sin(a) * 0.6) * (s * 0.9)
	return Vector2(cos(a), sin(a)) * s

func _stirrers() -> Array:
	var out := []
	var p = get_tree().get_first_node_in_group("player")
	if p and is_instance_valid(p):
		out.append([p.drawn_position() if p.has_method("drawn_position") else p.global_position, p.velocity, 34.0])
	for e in get_tree().get_nodes_in_group("enemies"):
		if out.size() >= 9:
			break
		if not is_instance_valid(e) or e.get("dead"):
			continue
		if InkBatch.fog_radius >= 0.0 and e.global_position.distance_to(InkBatch.fog_center) > InkBatch.fog_radius + 100.0:
			continue
		var r := 30.0
		var cs = e.get_node_or_null("CollisionShape2D")
		if cs and cs.shape is CircleShape2D:
			r = cs.shape.radius * absf(e.scale.x)
		out.append([e.global_position, e.velocity if "velocity" in e else Vector2.ZERO, r])
	return out

func _process(delta: float):
	if room == null or not is_instance_valid(room):
		return
	delta = minf(delta, 0.05)
	time += delta
	var cur := current()
	var stir := _stirrers()
	var origin := room.global_position
	var drag := exp(-delta * 2.2)
	var near_fog := InkBatch.fog_radius >= 0.0
	var fc := InkBatch.fog_center - origin
	var fr := InkBatch.fog_radius + 220.0
	var n := pos.size()
	for i in n:
		var p := pos[i]
		# Out in the black fog nobody sees them: they wait there unmoved
		if near_fog and p.distance_squared_to(fc) > fr * fr:
			continue
		var v := push[i]
		if true:
			for s in stir:
				var d: Vector2 = p - (s[0] - origin)
				var reach: float = s[2] + PUSH_REACH
				var dl := d.length()
				if dl < reach and dl > 0.01:
					var f := 1.0 - dl / reach
					var sv: Vector2 = s[1]
					# Swept aside, and a little carried along in the wake
					v += (d / dl) * f * f * (40.0 + sv.length() * 0.9) * delta * 6.0
					v += sv * f * delta * 1.6
			if kind[i] == COPEPOD:
				hop[i] -= delta
				if hop[i] <= 0.0:
					hop[i] = randf_range(0.9, 2.4)
					var a := heading[i] + randf_range(-1.2, 1.2)
					heading[i] = a
					v += Vector2(cos(a), sin(a)) * randf_range(55.0, 95.0)
		v *= drag
		push[i] = v
		var dp := depth[i]
		var ph := phase[i]
		var wob := Vector2(sin(time * 0.6 + ph), cos(time * 0.47 + ph * 1.7)) * (5.0 * dp)
		p += (cur * (0.55 + 0.45 * dp) + v + wob * 0.5) * delta
		# Wrap round the room so the current never empties it
		if p.x < lo.x: p.x = hi.x
		elif p.x > hi.x: p.x = lo.x
		if p.y < lo.y: p.y = hi.y
		elif p.y > hi.y: p.y = lo.y
		pos[i] = p
		if kind[i] != COPEPOD:
			heading[i] += delta * (0.25 + 0.2 * sin(ph)) * (1.0 if int(ph * 10.0) % 2 == 0 else -1.0)
		elif v.length_squared() > 100.0:
			heading[i] = lerp_angle(heading[i], v.angle(), 1.0 - exp(-delta * 8.0))
	var cam = get_viewport().get_camera_2d()
	if cam:
		cam_now = cam.get_screen_center_position() - origin
	since_draw += delta
	if since_draw >= REDRAW_STEP:
		since_draw = 0.0
		queue_redraw()

func _draw():
	if pos.is_empty():
		return
	pen.begin(self)
	var origin := room.global_position if room else Vector2.ZERO
	var near_fog := InkBatch.fog_radius >= 0.0
	var fc := InkBatch.fog_center - origin
	var fr := InkBatch.fog_radius + 16.0
	var cam_off := cam_now - cam_rest
	for i in pos.size():
		var dp := depth[i]
		# Nearer motes slide against the camera, deeper ones sit on the floor
		var p := pos[i] - cam_off * (dp - 0.75) * 0.35
		if near_fog and p.distance_squared_to(fc) > fr * fr:
			continue
		var s := size[i]
		var c := ink
		c.a = clampf(0.28 + 0.5 * (dp - 0.5), 0.25, 0.7) * (0.75 if dp > 1.1 else 1.0)
		var a := heading[i]
		var fwd := Vector2(cos(a), sin(a))
		var side := Vector2(-fwd.y, fwd.x)
		match kind[i]:
			SPECK:
				pen.draw_circle(p, 1.1 * s, c)
			SNOW:
				pen.draw_circle(p, 1.5 * s, c)
				pen.draw_circle(p + fwd * 1.6 * s, 1.1 * s, c)
				pen.draw_circle(p - side * 1.4 * s, 0.9 * s, c)
			DIATOM:
				# A pillbox seen side-on: a short rod with dotted ends
				pen.draw_line(p - fwd * 4.0 * s, p + fwd * 4.0 * s, c, 1.6 * s)
				pen.draw_circle(p - fwd * 4.0 * s, 1.0 * s, c)
				pen.draw_circle(p + fwd * 4.0 * s, 1.0 * s, c)
			RADIOLARIAN:
				var r := 3.2 * s
				pen.draw_arc(p, r, 0.0, TAU, 12, c, 0.9)
				for k in 6:
					var d := Vector2(cos(a + k * TAU / 6.0), sin(a + k * TAU / 6.0))
					pen.draw_line(p + d * r, p + d * (r + 2.6 * s), c, 0.8)
			COPEPOD:
				# Teardrop body, tail, and two long antennae swept back by speed
				var sweep := clampf(push[i].length() / 90.0, 0.0, 1.0)
				pen.draw_circle(p, 2.0 * s, c)
				pen.draw_circle(p - fwd * 2.6 * s, 1.3 * s, c)
				pen.draw_line(p - fwd * 3.6 * s, p - fwd * 6.0 * s, c, 0.9)
				for sg in [-1.0, 1.0]:
					var tip: Vector2 = p + fwd * 1.5 * s + (side * sg * (6.5 - 3.5 * sweep) + fwd * (2.0 - 5.0 * sweep)) * s
					pen.draw_line(p + fwd * 1.5 * s, tip, c, 0.8)
			TETRAD:
				for k in 3:
					var d := Vector2(cos(a + k * TAU / 3.0), sin(a + k * TAU / 3.0))
					pen.draw_circle(p + d * 1.6 * s, 1.2 * s, c)
			FLUFF:
				pen.draw_circle(p, 1.0 * s, c)
				for k in 4:
					var d := Vector2(cos(a + k * TAU / 4.0), sin(a + k * TAU / 4.0))
					pen.draw_line(p, p + d * 4.5 * s, c, 0.7)
			ASH:
				# A flake tumbling: its width flickers as it turns over
				var w := absf(sin(time * 2.0 + phase[i])) * 2.4 + 0.6
				pen.draw_colored_polygon(PackedVector2Array([
					p + fwd * 3.0 * s, p + side * w * s, p - fwd * 2.4 * s, p - side * w * 0.8 * s]), c)
	pen.flush()
