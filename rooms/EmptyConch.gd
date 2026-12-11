# EmptyConch.gd
# The empty shell of a dead cephalopod lying on the sea floor, used as
# cover (Cover.gd: in the "covers" group). Ordovician trilobites are found
# tucked inside the body chambers of straight nautiloid shells, sheltering
# there, perhaps to molt in safety (Davis, Fortey and Hammann 2001), and
# the Orthoceras limestone of Sweden is packed with such shells. Little
# prey runs into one to hide, a lurker waits in one, and so can you.
# Straight orthocones in the Ordovician; coiled ammonoid shells later.
# Left by a shelled cephalopod when it dies (Enemy.leave_shell), and now
# and then already lying in a room (Room.spawn_covers).
extends "res://Cover.gd"

var coiled: bool = false
var angle: float = 0.0
const LENGTH := 190.0
const WIDTH := 34.0
const COIL := 52.0
var noted: bool = false

func _ready():
	super._ready()
	z_index = 2
	size = Vector2(COIL, COIL) if coiled else Vector2(LENGTH * 0.5, WIDTH)

func contains(world: Vector2) -> bool:
	var l = (world - global_position).rotated(-angle)
	if coiled:
		return l.length() < COIL
	return (l / Vector2(LENGTH * 0.5, WIDTH)).length() < 1.0

# No snails on a shell (Cover._platyceras is for sea lilies)
func _platyceras(_delta: float):
	if not noted and inside > 0.5:
		noted = true
		note_shelter(player.global_position)

func note_shelter(where: Vector2):
	var m = get_tree().get_first_node_in_group("main")
	if m and m.has_method("note_behaviour"):
		m.note_behaviour("shell_shelter", where)

func _draw_patch():
	var a = fade
	var ink = Color(INK, 0.9 * a)
	var faint = Color(INK, 0.5 * a)
	var paper = Color(0.9, 0.84, 0.7, 0.85 * a)
	pen.draw_set_transform(Vector2.ZERO, angle)
	if coiled:
		# A coiled ammonoid shell: whorls round a navel, ribs, the open mouth
		var outer := PackedVector2Array()
		for k in 40:
			var t = TAU * k / 40.0
			outer.append(Vector2.from_angle(t) * COIL * (0.88 + 0.12 * t / TAU))
		pen.draw_colored_polygon(outer, paper)
		outer.append(outer[0])
		pen.draw_polyline(outer, ink, 2.4, true)
		var spiral := PackedVector2Array()
		for k in 60:
			var t = k * 0.21
			spiral.append(Vector2.from_angle(t) * COIL * 0.88 * exp(-t * 0.09))
		pen.draw_polyline(spiral, ink, 1.8, true)
		for k in 18:
			var t = TAU * k / 18.0
			var r0 = COIL * 0.88 * exp(-t * 0.09)
			pen.draw_line(Vector2.from_angle(t) * r0 * 0.62, Vector2.from_angle(t) * r0 * 0.98, faint, 1.2, true)
		# The aperture: a dark opening at the end of the last whorl
		pen.draw_circle(Vector2(COIL * 0.62, -COIL * 0.18), COIL * 0.22, Color(0.25, 0.17, 0.1, 0.45 * a))
	else:
		# A straight orthocone: a long tapering tube, chamber walls (septa)
		# crossing it, the siphuncle down the middle, the body chamber open
		var half = LENGTH * 0.5
		var tube := PackedVector2Array()
		for k in 11:
			var t = k / 10.0
			tube.append(Vector2(-half + t * LENGTH, -WIDTH * (0.25 + 0.75 * t) * 0.62))
		for k in range(10, -1, -1):
			var t = k / 10.0
			tube.append(Vector2(-half + t * LENGTH, WIDTH * (0.25 + 0.75 * t) * 0.62))
		pen.draw_colored_polygon(tube, paper)
		tube.append(tube[0])
		pen.draw_polyline(tube, ink, 2.4, true)
		for k in 9:
			var t = 0.06 + k * 0.075
			var x = -half + t * LENGTH
			var w = WIDTH * (0.25 + 0.75 * t) * 0.62
			pen.draw_arc(Vector2(x - w * 0.6, 0), w * 1.15, -0.95, 0.95, 8, faint, 1.3, true)
		pen.draw_line(Vector2(-half + 6.0, 0), Vector2(half * 0.3, 0), faint, 1.6, true)
		# The open body chamber: dark inside, where something could hide
		pen.draw_colored_polygon(PackedVector2Array([Vector2(half * 0.32, -WIDTH * 0.42), Vector2(half, -WIDTH * 0.55),
			Vector2(half, WIDTH * 0.55), Vector2(half * 0.32, WIDTH * 0.42)]), Color(0.25, 0.17, 0.1, 0.4 * a))
		pen.draw_arc(Vector2(half, 0), WIDTH * 0.6, PI * 0.5, PI * 1.5, 10, ink, 1.4, true)
		pen.draw_arc(Vector2(half, 0), WIDTH * 0.6, -PI * 0.5, PI * 0.5, 10, faint, 1.2, true)
	pen.draw_set_transform(Vector2.ZERO)
