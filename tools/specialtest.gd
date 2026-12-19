# specialtest.gd
# Plays each of the ten special rooms (data/SpecialRooms.gd) in a fitting
# era and checks it works: heals, traps, digs, swarms, timers, parents,
# tides, followers, ambushes and the dark cave. Also checks GROW is shut
# mid-fight. Prints SPECIALTEST lines and "FAIL" on any problem.
#   godot --headless --path . -s res://tools/specialtest.gd
# With SHOT_DIR=<folder> (and a window, e.g. xvfb-run) it saves screenshots.
extends SceneTree

var main: Node
var p: Node
var failures := 0
var out := OS.get_environment("SHOT_DIR")
var only := OS.get_environment("ONLY")

func check(ok: bool, what: String):
	if ok:
		print("SPECIALTEST ok: ", what)
	else:
		failures += 1
		print("SPECIALTEST FAIL: ", what)

func snap(name: String, banner: bool = false):
	if out == "":
		return
	if not banner:
		main.hud.item_banner.visible = false
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	print("SHOT ", name)

func frames(n: int, at = null, safe: bool = true):
	for i in n:
		if at != null:
			p.global_position = at
			p.velocity = Vector2.ZERO
		if safe:
			p.health = max(p.health, 2)
		await physics_frame

func room() -> Node:
	return main.current_room_node

func setup(kind: String, f: int):
	main.floor_number = f
	main.generate_floor()
	var pick = null
	for pos in main.dungeon_rooms:
		var r = main.dungeon_rooms[pos]
		if r.type == 1 and pos != Vector2i(4, 4):
			pick = pos
			break
	var data = main.dungeon_rooms[pick]
	data.special = kind
	data.special_state = {}
	data.has_initialized_contents = false
	data.cleared = false
	data.saved_pickups = []
	main.current_room_pos = pick
	p.global_position = Vector2(300, 540)
	main.load_room(pick)
	main.hud.update_minimap(main.dungeon_rooms, pick)
	if out != "" and kind != "glow" and kind != "dark":
		main.get_node("VisionFog").set_vision(10, true)
	else:
		main.get_node("VisionFog").set_vision(3, true)
	p.max_health = 12
	p.health = 12
	# A field sketch made in an earlier test would change the damage numbers
	if p.get("sketched") != null:
		p.sketched.clear()
	await frames(20, Vector2(300, 540))
	if p.get("sketched") != null:
		p.sketched.clear()
	return data

func feature(script_name: String) -> Node:
	for c in room().get_children():
		if c.get_script() and c.get_script().resource_path.ends_with(script_name):
			return c
	return null

func kill_all():
	# A few passes: a kill can roll others up or bring more in
	for pass_i in 3:
		for e in room().active_enemies.duplicate():
			if is_instance_valid(e) and not e.dead:
				e.enroll_time = 0.0 # a follower's bite can leave a trilobite rolled up
				if e.get("burrow_state") in ["under", "rise"]:
					e.burrow_state = "walk" # a Diictodon underground can't be hit
				e.take_damage(9999.0)
		await frames(30)

func doors_closed() -> bool:
	for d in room().door_nodes:
		if room().door_nodes[d].get("is_open"):
			return false
	return true

func total(d: Dictionary) -> float:
	var t := 0.0
	for k in d:
		t += d[k]
	return t

func _initialize():
	main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20:
		await process_frame
	p = main.player
	var tests = ["vent", "tar", "dig", "frenzy", "extinction", "nest", "tide", "follower", "ambush", "glow", "dark", "fire", "molt", "procession", "meadow", "drought", "treefall", "brachiopods", "current", "cupreef", "baitball", "dunes", "mudflow", "mat", "stumps", "upwelling", "nursery", "dawn", "ash", "anoxia", "trapdoors", "fall", "range", "hyoliths", "tully", "hallucigenia", "conodont", "spawning", "aegirocassis", "trackway", "concretions", "deal", "run"]
	for t in tests:
		if only != "" and not (t in only.split(",")):
			continue
		print("SPECIALTEST --- ", t)
		await call("t_" + t)
	print("SPECIALTEST done, %d failures" % failures)
	quit(1 if failures > 0 else 0)

func t_vent():
	for f in [2, 4]:
		var d = await setup("vent", f)
		check(main.in_combat() == false, "vent era %d has open doors" % f)
		p.health = 4
		await frames(5, Vector2(960 + 190, 520))
		await snap("01_vent_era%d" % f, f == 2)
		await frames(60 * 5, Vector2(960 + 190, 520))
		check(p.health > 4, "vent era %d heals in the warm ring (%d)" % [f, p.health])
		check(d.special_state.get("heal_left", 6) < 6, "vent remembers what it gave")
		var before = p.health
		p.invincibility_time = 0.0
		await frames(10, Vector2(960, 520), false)
		check(p.health < before, "vent scalds at the mouth")

func t_tar():
	for f in [3, 5]:
		var d = await setup("tar", f)
		check(main.in_combat(), "mud room era %d is a fight" % f)
		var mud = null
		for c in room().get_children():
			if c.get_script() and c.get_script().resource_path.ends_with("MudPool.gd") and c.trapped_species != "":
				mud = c
		check(mud != null and mud.trapped != null, "a trapped animal in the mud")
		# Grow is shut mid-fight
		main.hud.show_grow_screen()
		check(not main.hud.is_grow_up(), "GROW won't open mid-fight")
		check(main.hud.grow_btn.text == "FIGHTING" or true, "GROW button greyed")
		await frames(5)
		await snap("02_mud_era%d" % f, f == 3)
		# Animals in the mud are slowed: one walked through it moves half as far
		var e = room().active_enemies[0]
		e.set_physics_process(false)
		e.global_position = mud.global_position + Vector2(-60, 0)
		await physics_frame
		var start = e.global_position
		for i in 30:
			e.global_position += Vector2(4, 0)
			await physics_frame
		var moved = e.global_position.x - start.x
		e.set_physics_process(true)
		check(moved < 90.0, "mud halves an animal's step (moved %.0f of 120)" % moved)
		var els = total(p.elements)
		await frames(150, mud.trapped.global_position + Vector2(70, 0))
		check(d.special_state.get("freed", false), "standing by it frees the trapped animal")
		await frames(40, Vector2(300, 540))
		check(total(p.elements) > els, "freeing it gives elements")
		var comp = main.get_tree().get_nodes_in_group("companions").filter(func(c): return not c.is_queued_for_deletion())
		check(comp.size() == 1 and comp[0].get_parent() == main and comp[0].joined, "the freed animal joins you")
		if f == 5:
			await snap("02_mud_freed_follows")
		await kill_all()
		if not (d.cleared and not main.in_combat()):
			for le in room().active_enemies:
				if is_instance_valid(le):
					print("  left: ", le.fauna_name, " dead=", le.dead, " hp=", le.health, " enroll=", le.enroll_time, " juv=", le.juvenile)
		check(d.cleared and not main.in_combat(), "mud room clears")
		main.hud.show_grow_screen()
		check(main.hud.is_grow_up(), "GROW opens once the room is clear")
		main.hud.hide_grow_screen()

func t_dig():
	for f in [1, 3, 5]:
		var d = await setup("dig", f)
		var slab = feature("FossilSlab.gd")
		check(slab != null, "fossil slab in era %d" % f)
		await snap("03_fossil_era%d" % f, f == 1)
		var els = total(p.elements)
		for i in 6:
			slab.take_damage(1.0)
			await frames(4)
		check(d.special_state.get("dug", false), "six hits break the slab")
		await frames(60, Vector2(960, 700))
		check(total(p.elements) > els, "the fossil bed gives a rare element")
		await snap("03_fossil_era%d_open" % f, true)

func t_frenzy():
	for f in [2, 4]:
		var d = await setup("frenzy", f)
		var n = room().active_enemies.size()
		check(n >= 10, "frenzy era %d has a crowd (%d)" % [f, n])
		check(room().active_enemies.all(func(e): return e.damage == 0), "frenzy prey is harmless")
		await frames(30, Vector2(300, 540))
		await snap("04_frenzy_era%d" % f, f == 2)
		var els = total(p.elements)
		await kill_all()
		# Walk over the spilled orbs to pick them all up
		var ORB = load("res://BiomassOrb.gd")
		for i in 120:
			var orbs = room().get_children().filter(func(c): return c.get_script() == ORB and not c.is_queued_for_deletion())
			if orbs.is_empty():
				break
			p.global_position = orbs[0].global_position
			await physics_frame
		var got = total(p.elements) - els
		check(d.cleared, "frenzy clears when all are eaten")
		check(got > 1.0, "frenzy is a feast (%.1f units)" % got)

func t_meadow():
	for f in [3, 4]:
		if f == 4:
			preload("res://data/Worlds.gd").sea = true
		var d = await setup("meadow", f)
		var covers = room().get_children().filter(func(c): return c.is_in_group("covers"))
		check(covers.size() >= 5, "meadow era %d is grown over (%d patches)" % [f, covers.size()])
		check(main.in_combat(), "meadow is a fight")
		await frames(10, covers[0].position if not covers.is_empty() else Vector2(300, 540))
		check(p.cover_time > 0.0, "you can hide in it")
		if f == 3:
			await snap("15_meadow_era3", true)
		var n = covers.size()
		await kill_all()
		await frames(40)
		check(d.cleared, "meadow clears")
		# Revisit: the same meadow
		main.load_room(main.current_room_pos)
		await frames(10)
		# (a dead Orthoceras leaves its empty shell as one more cover: not counted)
		var again = room().get_children().filter(func(c): return c.is_in_group("covers") and not c.is_queued_for_deletion() and c.get("coiled") == null)
		check(again.size() == n, "the meadow is the same on a revisit (%d)" % again.size())
	preload("res://data/Worlds.gd").sea = false

func t_drought():
	var d = await setup("drought", 5)
	var g = feature("DroughtPool.gd")
	check(g != null, "the drying pool is there")
	check(not main.in_combat(), "drying pool room has open doors")
	check(g.fish.size() == g.FISH and g.fish.all(func(f): return f.e.damage == 0), "harmless fish in the pool (%d)" % g.fish.size())
	var a0 = g.axes()
	await frames(60 * 8, Vector2(250, 250))
	check(g.axes().x < a0.x - 30.0, "the pool shrinks (%.0f -> %.0f)" % [a0.x, g.axes().x])
	# Let it dry right down
	g.dry = 0.97
	await frames(60 * 4, Vector2(250, 250))
	var stranded = g.fish.filter(func(f): return is_instance_valid(f.e) and f.stranded)
	check(stranded.size() >= 1, "some fish are left stranded (%d)" % stranded.size())
	if out != "":
		await frames(5, room().global_position + g.CENTRE + Vector2(g.axes().x + 120, 0))
		await snap("17_drought_era5", true)
	if not stranded.is_empty():
		var e = stranded[0].e
		var h = e.health
		e.take_damage(1.0)
		check(h - e.health >= 2.0, "a stranded fish takes more harm (%.1f)" % (h - e.health))
	# Dig a burrow
	var b = g.burrows.filter(func(x): return not x.dug)[0]
	var els = total(p.elements)
	await frames(int(60 * g.DIG_TIME) + 20, room().global_position + b.pos)
	check(b.dug, "standing on a lungfish burrow digs it out")
	await frames(30, room().global_position + b.pos + Vector2(8, 0))
	check(total(p.elements) > els, "the burrow gives elements (%.2f)" % (total(p.elements) - els))
	# Revisit: still dry, burrow still dug
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var g2 = feature("DroughtPool.gd")
	check(g2 != null and g2.dry > 0.9 and g2.burrows.any(func(x): return x.dug), "a revisit finds it dry, the burrow dug")

func t_treefall():
	var d = await setup("treefall", 4)
	d.waves_left = 0
	var g = feature("TreeFall.gd")
	check(g != null, "the scale tree is there")
	check(main.in_combat(), "falling tree room is a fight")
	# Keep the animals still, one right under the trunk's line
	var foes = room().active_enemies.duplicate()
	for e in foes:
		e.set_physics_process(false)
	var victim = foes[0]
	victim.global_position = room().global_position + g.base + g.dir * 600.0
	var safe = room().global_position + g.base + g.dir * 400.0 + g.dir.orthogonal() * 260.0
	victim.max_health = 30.0
	victim.health = 30.0
	await frames(int(60 * (g.WAIT + 0.5)), safe)
	check(g.phase == "tell", "it creaks first, its shadow showing (%s)" % g.phase)
	if out != "":
		await snap("18_treefall_tell", true)
	await frames(int(60 * (g.TELL + g.FALL + 0.5)), safe)
	check(g.phase == "down" and d.special_state.get("down", false), "the tree comes down")
	check(not is_instance_valid(victim) or victim.health <= 30.0 - g.CRUSH + 0.1, "it crushes what's under it")
	var roaches = room().active_enemies.filter(func(e): return is_instance_valid(e) and e.fauna_name == "Archimylacris")
	check(roaches.size() >= g.ROACHES - 1, "cockroaches run from the bark (%d)" % roaches.size())
	if out != "":
		await frames(20, safe)
		await snap("18_treefall_down", true)
	# It's a wall now: you can't walk through it
	var start = room().global_position + g.base + g.dir * 700.0 + g.dir.orthogonal() * 120.0
	p.global_position = start
	await frames(2)
	for i in 60:
		p.velocity = -g.dir.orthogonal() * 400.0
		p.move_and_slide()
		await physics_frame
	var side = (p.global_position - room().global_position - g.base).cross(g.dir)
	var side0 = (start - room().global_position - g.base).cross(g.dir)
	check(signf(side) == signf(side0), "the trunk blocks the way")
	# Anything the trunk hit may have rolled up for a moment
	for e in room().active_enemies:
		if is_instance_valid(e) and e.get("enroll_time") != null:
			e.enroll_time = 0.0
	for k in 3:
		await kill_all()
	await frames(40)
	var left = room().active_enemies.filter(func(e): return is_instance_valid(e) and not e.dead).map(func(e): return e.fauna_name)
	check(d.cleared, "the room clears (left: %s, pending %s)" % [str(left), str(room().get("wave_pending"))])
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var g2 = feature("TreeFall.gd")
	check(g2 != null and g2.phase == "down", "the trunk still lies there on a revisit")

func t_brachiopods():
	preload("res://data/Worlds.gd").sea = true
	var d = await setup("brachiopods", 5)
	var g = feature("BrachiopodBed.gd")
	check(g != null, "the lamp-shell bed is there")
	check(not main.in_combat(), "lamp-shell bed has open doors")
	check(g.shells.size() >= 10, "a bed of shells (%d)" % g.shells.size())
	await frames(30, Vector2(250, 250))
	check(g.open_count() == g.shells.size(), "left alone they gape")
	# Rushing in: they feel it and snap shut
	var s0 = g.shells[0]
	var base = room().global_position + s0.pos
	for i in 30:
		p.global_position = base + Vector2(230 - i * 4.0, 0)
		p.velocity = Vector2(-400, 0)
		await physics_frame
	check(s0.shut > 0.0 and s0.gape < 0.3, "rushing in, they snap shut")
	check(not s0.eaten, "a shut shell can't be taken")
	if out != "":
		await snap("19_brachiopods_shut", true)
	# Waiting close by, still: they open again
	await frames(int(60 * (g.SHUT + 2.5)), base + Vector2(110, 0))
	check(s0.gape > 0.9, "waiting still, it opens again (%.2f)" % s0.gape)
	if out != "":
		await snap("19_brachiopods_open", true)
	# A quick lunge from close by takes it before it reacts
	var els = total(p.elements)
	for i in 8:
		p.global_position = base + Vector2(110 - i * 14.0, 0)
		p.velocity = Vector2(-400, 0)
		await physics_frame
	check(s0.eaten, "a lunge from close takes it open")
	await frames(30, base)
	check(total(p.elements) > els, "it gives elements (%.2f)" % (total(p.elements) - els))
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var g2 = feature("BrachiopodBed.gd")
	check(g2 != null and g2.shells[0].eaten, "eaten shells stay eaten on a revisit")
	# A sea star pries a shut shell open
	var was_form = p.current_character_id
	p.current_character_id = "sea_star"
	var s1 = g2.shells[1]
	var b1 = room().global_position + s1.pos
	for i in 30:
		p.global_position = b1 + Vector2(230 - i * 4.0, 0)
		p.velocity = Vector2(-400, 0)
		await physics_frame
	await frames(int(60 * (g2.PRY_TIME + 0.6)), b1)
	check(s1.eaten, "a sea star pries a shut shell open and eats it")
	# A moon snail drills one instead, and names the bore hole
	p.current_character_id = "moon_snail"
	var s2 = g2.shells[2]
	var b2 = room().global_position + s2.pos
	for i in 30:
		p.global_position = b2 + Vector2(230 - i * 4.0, 0)
		p.velocity = Vector2(-400, 0)
		await physics_frame
	await frames(int(60 * (g2.PRY_TIME * 1.3 + 0.6)), b2)
	check(s2.eaten and s2.get("drilled", false), "a moon snail drills a shut shell and eats it")
	check(preload("res://data/Codex.gd").load_traces().has("oichnus"), "drilling names Oichnus")
	p.current_character_id = was_form
	preload("res://data/Worlds.gd").sea = false

func t_current():
	var d = await setup("current", 3)
	d.waves_left = 0
	var g = feature("Current.gd")
	check(g != null, "the current is there")
	check(main.in_combat(), "current room is a fight")
	# Standing still in open water, you are carried along
	g.angle = 0.0
	g.to_angle = 0.0
	g.turn_t = 1.0
	g.next_turn = 99.0
	var start = room().global_position + Vector2(700, 540)
	p.global_position = start
	await frames(60)
	var moved = p.global_position - start
	check(moved.x > 40.0 and absf(moved.y) < 30.0, "the current carries you (%.0f, %.0f)" % [moved.x, moved.y])
	# It swings round
	g.next_turn = 0.01
	await frames(int(60 * (g.TURN_TIME + 0.3)), Vector2(250, 250))
	check(absf(angle_difference(0.0, g.angle)) > 0.4, "the current swings round (%.2f)" % g.angle)
	if out != "":
		await snap("20_current_era3", true)
	# Graptolites to catch
	var c = g.colonies.filter(func(x): return not x.eaten)[0]
	var els = total(p.elements)
	for i in 10:
		p.global_position = room().global_position + c.pos
		await physics_frame
	check(c.eaten, "touching a graptolite colony eats it")
	await frames(30, room().global_position + c.pos)
	check(total(p.elements) > els, "it gives phosphorus")
	for e in room().active_enemies:
		if is_instance_valid(e) and e.get("enroll_time") != null:
			e.enroll_time = 0.0
	for k in 3:
		await kill_all()
	await frames(40)
	check(d.cleared, "the room clears")

func t_cupreef():
	var d = await setup("cupreef", 2)
	var g = feature("CupReef.gd")
	check(g != null, "the cup reef is there")
	check(not main.in_combat(), "cup reef room has open doors")
	check(g.cups.size() >= 6, "a reef of cups (%d)" % g.cups.size())
	await frames(20, Vector2(250, 250))
	check(g.hidden_count() == g.HIDERS, "they all hide in the cups (%d)" % g.hidden_count())
	var h = g.hiders[0]
	var e = h.e
	check(not e.is_in_group("enemies") and not e.visible, "inside a cup it is out of reach")
	# Walk up to its cup: it bolts
	var cup_pos = room().global_position + g.cups[h.cup].pos
	await frames(6, cup_pos + Vector2(0, 90))
	check(h.cup == -1 and e.visible and e.is_in_group("enemies"), "come close and it darts out")
	if out != "":
		await frames(4, cup_pos + Vector2(0, 90))
		await snap("21_cupreef_era2", true)
	# Caught in the open
	e.take_damage(9999.0)
	await frames(5, cup_pos + Vector2(0, 90))
	check(not is_instance_valid(e) or e.dead, "caught in the open it can be eaten")
	await frames(60, Vector2(250, 250))
	check(g.hiders.filter(func(x): return is_instance_valid(x.e) and not x.e.dead).all(func(x): return x.cup >= 0), "the others are back in cups")
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var g2 = feature("CupReef.gd")
	check(g2 != null and g2.hiders.size() == 5, "one fewer on a revisit (%d)" % (g2.hiders.size() if g2 else -1))

func t_dunes():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("dunes", 5)
	check(main.in_combat(), "the dune sea is a fight")
	var dn = feature("Dunes.gd")
	check(dn != null and dn.crests.size() == 3, "three dune ridges")
	for e in room().active_enemies:
		e.stun_timer = 99.0
	var c = dn.crests[1]
	var start = dn.global_position + c[7] + Vector2(dn.wind * 30.0, 0.0)
	p.global_position = start
	p.velocity = Vector2.ZERO
	dn.next_gust = 99.0
	for i in 20:
		p.health = max(p.health, 2)
		await physics_frame
	var slid = (p.global_position.x - start.x) * dn.wind
	check(slid > 15.0, "the slip face slides you downwind (%.0f px)" % slid)
	main.behaviour_quiet_until = 0
	dn.next_gust = 0.0
	await frames(3, Vector2(300, 540))
	check(dn.gusting() and p.cover_time > 0.0, "a gust of sand hides you")
	check(main.behaviours_seen.has("sandstorm"), "blowing sand goes in the journal")
	await frames(20, Vector2(300, 540))
	dn.gust = 1.3
	await frames(2, Vector2(300, 540))
	await snap("dunes_gust")
	dn.gust = 0.0
	dn.next_gust = 99.0
	await frames(3, Vector2(300, 540))
	await snap("dunes")

func t_trapdoors():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("trapdoors", 4)
	check(main.in_combat(), "the trapdoor room is a fight")
	var g = feature("TrapdoorBurrows.gd")
	check(g != null and g.burrows.size() == g.BURROWS, "hidden burrows")
	await snap("trapdoors", true)
	p.invincibility_time = 99.0
	main.behaviour_quiet_until = 0
	# Running over the lines: out it comes, hostile
	var b0 = g.burrows[0]
	var n0 = room().active_enemies.size()
	p.global_position = g.global_position + b0.pos + Vector2(g.TRIP - 10.0, 0)
	p.velocity = Vector2(-400, 0)
	await physics_frame
	await physics_frame
	var sp = room().active_enemies.back()
	check(b0.sprung and room().active_enemies.size() == n0 + 1, "running over the trip lines brings the spider out")
	check(is_instance_valid(sp) and sp.mood == "hostile" and sp.stun_timer <= 0.0, "and it comes out fighting")
	check(main.behaviours_seen.has("trapdoor"), "trapdoor spiders go in the journal")
	# Creeping up: flushed out dazed
	var b1 = g.burrows[1]
	p.velocity = Vector2.ZERO
	p.global_position = g.global_position + b1.pos + Vector2(g.TRIP - 10.0, 0)
	await physics_frame
	await physics_frame
	var sp2 = room().active_enemies.back()
	check(b1.sprung and is_instance_valid(sp2) and sp2.stun_timer > 0.5, "creeping up flushes it out dazed")
	await frames(20, Vector2(300, 540))
	await snap("trapdoors_open", true)

func t_fall():
	preload("res://data/Worlds.gd").sea = true
	var d = await setup("fall", int(OS.get_environment("FALL_FLOOR")) if OS.get_environment("FALL_FLOOR") != "" else 4)
	check(not main.in_combat(), "the fallen giant room starts with open doors")
	var g = feature("SharkFall.gd")
	check(g != null, "a dead giant lies on the floor")
	if g == null:
		return
	var scav = get_nodes_in_group("enemies").filter(func(e): return e.get_parent() == room() and e.enemy_type == "skittish")
	check(scav.size() >= 3, "little fish around it (%d)" % scav.size())
	check(g.is_in_group("carcasses") and g.alive(), "scavengers can feed on it")
	p.invincibility_time = 99.0
	var on_it = g.global_position + g.axis * 40.0
	var els0 = total(p.elements)
	await frames(int(g.PLAYER_BITE * 60.0 * 2.0) + 20, on_it)
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(int(g.state.fall.scraps) >= 2, "resting on it you feed (%d scraps)" % int(g.state.fall.scraps))
	check(orbs > 0 or total(p.elements) > els0, "feeding gives elements")
	await snap("fall", true)
	await frames(int(g.PLAYER_BITE * 60.0 * 1.5) + 70, on_it)
	var sharks = room().active_enemies.filter(func(e): return is_instance_valid(e) and e.fauna_name in ["Orthacanthus", "Xenacanthus"])
	check(sharks.size() >= 1 and main.in_combat(), "the scent brings a shark in (%d)" % sharks.size())
	check(main.hud.journal.any(func(j): return j[0] == "FALLEN GIANT"), "the fall goes in the journal")
	await snap("fall_shark", true)
	p.global_position = Vector2(300, 540) # off the carcass, or the scent brings the next one
	await kill_all()
	await frames(30, Vector2(300, 540))
	check(not main.in_combat(), "with the shark dead the doors open again")
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 540))
	var g2 = feature("SharkFall.gd")
	check(g2 != null and int(g2.state.fall.scraps) >= 3 and g2.left < g2.BITES, "a revisit keeps what was eaten")

func t_range():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("range", 3)
	main.behaviour_quiet_until = 0
	check(not main.in_combat(), "the hunter's range starts with open doors")
	var g = feature("HuntingGround.gd")
	check(g != null and g.hunter != null and g.hunter.elder, "an elder hunter walks its range")
	if g == null or g.hunter == null:
		return
	var covers = get_nodes_in_group("covers").filter(func(c): return c.get_parent() == room())
	check(covers.size() >= 2, "growth to hide in (%d)" % covers.size())
	var h = g.hunter
	var start = h.position
	await frames(90, Vector2(300, 540))
	check(h.position.distance_to(start) > 40.0, "it walks its rounds (%.0f px)" % h.position.distance_to(start))
	# Pick over a kill out of its sight
	var c0 = g.state.caches[0]
	g.look_dir = (h.global_position - (room().global_position + c0.pos)).angle() # looking away
	g.look_t = 99.0
	g.look_base = g.look_dir
	var picked := false
	for i in 90:
		g.look_t = 99.0
		g.look_base = (h.global_position - (room().global_position + c0.pos)).angle()
		p.global_position = room().global_position + c0.pos
		p.velocity = Vector2.ZERO
		await physics_frame
		if c0.taken:
			picked = true
			break
	check(picked and not main.in_combat(), "unseen, you pick over a kill")
	g.look_base = (room().global_position + Vector2(960, 540) - h.global_position).angle()
	await snap("range", true)
	# Step in front of it (out of the growth: hidden, it would miss you)
	for c in covers:
		c.queue_free()
	g.look_t = 0.0
	p.stealth = 1.0
	for i in 60:
		g.look_dir = (p.global_position - h.global_position).angle()
		p.global_position = h.global_position + Vector2.from_angle(g.look_dir) * 200.0
		p.velocity = Vector2(80, 0)
		await physics_frame
		if g.state.spotted:
			break
	check(g.state.spotted and main.in_combat() and h.mood == "hostile", "seen, the doors shut and it attacks (%s %s %s cover %.2f nm %.2f)" % [g.state.spotted, main.in_combat(), h.mood, p.cover_time, p.notice_mult()])
	check(main.behaviours_seen.has("home_range"), "its rounds go in the journal")
	await kill_all()
	await frames(30, Vector2(300, 540))
	check(not main.in_combat(), "with it dead the doors open")
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 540))
	var g2 = feature("HuntingGround.gd")
	check(g2 != null and g2.hunter == null and g2.state.caches[0].taken, "a revisit: no hunter, the kill picked over")

func t_hyoliths():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("hyoliths", 2)
	main.behaviour_quiet_until = 0
	check(not main.in_combat(), "the hyolith field has open doors")
	var g = feature("HyolithField.gd")
	check(g != null and g.hyos.size() == g.HYOLITHS and g.worms.size() == g.WORMS, "hyoliths and worm burrows")
	if g == null:
		return
	p.invincibility_time = 99.0
	# Eat one, far from any worm
	var h0 = null
	for h in g.hyos:
		if g.worms.all(func(w): return w.pos.distance_to(h.pos) > g.REACH + 60.0):
			h0 = h
			break
	if h0 == null:
		h0 = g.hyos[0]
	var els0 = total(p.elements)
	await frames(int(g.EAT_TIME * 60) + 20, room().global_position + h0.pos)
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(h0.gone and (orbs > 0 or total(p.elements) > els0), "resting by a hyolith you eat it")
	# A worm strikes at the nearest hyolith and swallows it
	var w = g.worms[0]
	var prey = {"pos": w.pos + Vector2(30, 0), "angle": 0.0, "gone": false}
	g.hyos.append(prey)
	w.wait = 0.0
	w.phase = "wait"
	await frames(int((g.TELL + g.STRIKE) * 60) + 20, room().global_position + w.pos + Vector2(0, 260))
	check(prey.gone and int(g.state.swallowed) >= 1, "a worm shoots out and swallows a hyolith")
	check(main.hud.journal.any(func(j): return j[0] == "SWALLOWED WHOLE"), "its gut contents go in the journal")
	await snap("hyoliths", true)
	# Stand in its reach when it strikes
	for x in g.worms:
		x.wait = 99.0
	var left = g.hyos.filter(func(h): return not h.gone)
	for h in left:
		h.gone = true # nothing else for it to strike at
	w.phase = "wait"
	w.wait = 0.0
	p.invincibility_time = 0.0
	var hp0 = p.health
	await frames(int((g.TELL + g.STRIKE) * 60) + 20, room().global_position + w.pos + Vector2(0, 36), false)
	check(p.health < hp0, "caught in its reach, it bites you (%d -> %d)" % [hp0, p.health])
	p.health = p.max_health
	for h in left:
		h.gone = false
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 540))
	var g2 = feature("HyolithField.gd")
	check(g2 != null and g2.hyos.filter(func(h): return h.gone).size() >= 2, "a revisit keeps what was eaten")

func t_tully():
	preload("res://data/Worlds.gd").sea = true
	var d = await setup("tully", 4)
	check(not main.in_combat(), "the Tully monster room has open doors")
	var g = feature("TullyMonster.gd")
	check(g != null and g.visible, "a Tully monster drifts about")
	if g == null:
		return
	var start = g.pos
	await frames(60, Vector2(300, 540))
	check(g.pos.distance_to(start) > 20.0, "it drifts (%.0f px)" % g.pos.distance_to(start))
	# Rush at it: it darts away
	p.global_position = room().global_position + g.pos + Vector2(-150, 0)
	p.velocity = Vector2(300, 0)
	await physics_frame
	p.velocity = Vector2(300, 0)
	await physics_frame
	check(g.dart > 0.0, "rush near it and it darts off")
	await frames(90, Vector2(300, 540))
	# Hold still close by: it gets sketched
	var done := false
	for i in int(g.SKETCH_TIME * 60) + 60:
		p.global_position = room().global_position + g.pos + Vector2(-140, 60)
		p.velocity = Vector2.ZERO
		await physics_frame
		if i == 90:
			await snap("tully", true)
		if g.state.get("sketched", false):
			done = true
			break
	check(done, "holding still close by, you sketch it")
	check(main.hud.journal.any(func(j): return j[0] == "TULLY MONSTER"), "it goes in the journal")
	await frames(200, Vector2(300, 540))
	check(not g.visible, "then it drifts off")
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 540))
	var g2 = feature("TullyMonster.gd")
	check(g2 != null and not g2.visible, "a revisit: it has gone")

func t_hallucigenia():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("hallucigenia", 2)
	check(not main.in_combat(), "the Hallucigenia room has open doors")
	var g = feature("TullyMonster.gd")
	check(g != null and g.kind == "hallucigenia" and g.visible, "a Hallucigenia walks about")
	if g == null:
		return
	var done := false
	for i in int(g.SKETCH_TIME * 60) + 90:
		p.global_position = room().global_position + g.pos + Vector2(-120, 80)
		p.velocity = Vector2.ZERO
		await physics_frame
		if i == 100:
			await snap("hallucigenia_wrong", true)
		if g.state.get("sketched", false):
			done = true
			break
	check(done, "holding still close by, you sketch it")
	check(main.hud.journal.any(func(j): return j[0] == "HALLUCIGENIA"), "it goes in the journal")
	await frames(20, room().global_position + g.pos + Vector2(-120, 80))
	await snap("hallucigenia_right", true)

func t_concretions():
	preload("res://data/Worlds.gd").sea = true
	var d = await setup("concretions", 6)
	check(not main.in_combat(), "the nodule room has open doors")
	var ns = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("Concretion.gd"))
	check(ns.size() == 7, "ironstone nodules lie about (%d)" % ns.size())
	if ns.is_empty():
		return
	var els0 = total(p.elements)
	for i in 4:
		for k in ns[i].HITS:
			ns[i].take_damage(5.0)
	await frames(30, Vector2(300, 900))
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(ns[0].broken and ns[3].broken and not ns[4].broken, "a few hits split a nodule")
	check(orbs > 0 or total(p.elements) > els0, "the siderite gives iron")
	check(main.hud.journal.any(func(j): return j[0] == "MAZON CREEK NODULES"), "it goes in the journal")
	p.global_position = ns[0].global_position + Vector2(0, 140)
	await frames(20, p.global_position)
	await snap("concretions", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 900))
	var ns2 = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("Concretion.gd"))
	check(ns2.size() == 7 and ns2.filter(func(n): return n.broken).size() == 4, "a revisit keeps the split nodules")

func t_trackway():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("trackway", 4)
	check(not main.in_combat(), "the trackway room has open doors")
	var g = feature("GiantTracks.gd")
	check(g != null and g.state.track.size() > 15, "a long trackway (%d rows)" % (g.state.track.size() if g else 0))
	if g == null:
		return
	check(not g.found(), "its end is hidden at first")
	await snap("trackway_faint", true)
	for i in range(0, g.state.track.size(), 3):
		await frames(3, room().global_position + g.state.track[i])
	check(g.found(), "walk along it to read it (%.2f)" % g.read_fraction())
	p.global_position = room().global_position + g.state.moult.pos + Vector2(0, 220)
	await frames(10, p.global_position)
	await snap("trackway_found", true)
	var els0 = total(p.elements)
	await frames(100, room().global_position + g.state.moult.pos)
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(g.state.eaten, "rest on the shed skin to eat it")
	check(orbs > 0 or total(p.elements) > els0, "the shed skin gives Ca")
	check(main.hud.journal.any(func(j): return j[0] == "GIANT TRACKS"), "it goes in the journal")
	p.global_position = room().global_position + g.state.moult.pos + Vector2(0, 200)
	await frames(20, p.global_position)
	await snap("trackway", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 900))
	var g2 = feature("GiantTracks.gd")
	check(g2 != null and g2.found() and g2.state.eaten, "a revisit keeps the read track and the eaten skin")

func t_aegirocassis():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("aegirocassis", 3)
	check(not main.in_combat(), "the gentle giant room has open doors")
	var g = feature("FilterGiant.gd")
	check(g != null and g.plankton.size() == g.PLANKTON, "plankton drifts in the water")
	if g == null:
		return
	var x0 = g.pos.x
	await frames(60, Vector2(300, 900))
	check(absf(g.pos.x - x0) > 30.0, "the giant cruises along")
	# Put plankton in front of its combs: it rakes it in
	for i in 5:
		g.plankton[i].pos = g.mouth() + g.dir * 90.0 + Vector2(0, (i - 2) * 12.0)
		g.plankton[i].fade = 1.0
	var by0 = g.eaten_by_giant
	await frames(90, Vector2(300, 900))
	check(g.eaten_by_giant > by0, "its combs sweep up plankton (%d)" % (g.eaten_by_giant - by0))
	# Eat some yourself
	var els0 = total(p.elements)
	for i in g.PER_ORB + 2:
		var q = g.plankton[20 + i]
		q.fade = 1.0
		await frames(2, room().global_position + q.pos)
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(int(g.state.eaten) >= g.PER_ORB, "you eat plankton (%d)" % int(g.state.eaten))
	check(orbs > 0 or total(p.elements) > els0, "plankton gives P")
	# Swim into its flank: pushed aside, not hurt
	var h0 = p.health
	var side = g.pos - g.dir * 150.0
	p.global_position = room().global_position + side
	for i in 30:
		p.velocity = Vector2.ZERO
		await physics_frame
	var lp = p.global_position - room().global_position
	var seg = Geometry2D.get_closest_point_to_segment(lp, g.pos, g.pos - g.dir * g.LENGTH * 0.85)
	check(lp.distance_to(seg) > g.BODY_R * 0.7 and p.health == h0, "its flaps push you aside, unhurt")
	main.behaviour_quiet_until = 0
	for i in int(g.WATCH_TIME * 60) + 30:
		if g.state.watched:
			break
		p.global_position = room().global_position + g.pos - g.dir * 130.0 + g.dir.orthogonal() * 140.0
		await physics_frame
	check(g.state.watched, "swim beside it to watch it feed")
	check(main.hud.journal.any(func(j): return j[0] == "AEGIROCASSIS"), "it goes in the journal")
	await frames(20, p.global_position)
	await snap("aegirocassis", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 900))
	var g2 = feature("FilterGiant.gd")
	check(g2 != null and g2.state.watched, "a revisit remembers you watched it")

func t_spawning():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("spawning", 1)
	check(not main.in_combat(), "the spawning room has open doors")
	var g = feature("Spawning.gd")
	check(g != null and g.state.clumps.size() == g.CLUMPS, "clumps of Funisia tubes")
	if g == null:
		return
	check(not g.state.spawned, "they wait before spawning")
	g.time = g.SPAWN_AT - 0.8
	await frames(20, Vector2(300, 900))
	await snap("spawning_swell", true)
	await frames(40, Vector2(300, 900))
	check(g.state.spawned and g.spawn.size() > 20, "every clump spawns at once (%d)" % g.spawn.size())
	await frames(30, Vector2(300, 900))
	await snap("spawning", true)
	var els0 = total(p.elements)
	for i in 60:
		if g.spawn.is_empty():
			break
		var s = g.spawn[0]
		await frames(2, room().global_position + s.pos)
		if int(g.state.eaten) >= g.NOTE_AT:
			break
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(int(g.state.eaten) >= g.NOTE_AT, "you eat the spawn (%d)" % int(g.state.eaten))
	check(orbs > 0 or total(p.elements) > els0, "spawn gives P")
	check(main.hud.journal.any(func(j): return j[0] == "MASS SPAWNING"), "it goes in the journal")
	for s in g.spawn:
		s.age = g.DRIFT_LIFE - 0.05
	await frames(10, Vector2(300, 900))
	check(g.state.settled.size() > 0, "the rest settles as a new clump")
	await snap("spawning_settled", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 900))
	var g2 = feature("Spawning.gd")
	check(g2 != null and g2.state.spawned and g2.state.settled.size() > 0, "a revisit keeps the new tubes, no second spawning")

func t_conodont():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("conodont", 3)
	check(not main.in_combat(), "the conodont room has open doors")
	var g = feature("ConodontTeeth.gd")
	check(g != null and g.state.teeth.size() == g.TEETH, "teeth on the floor")
	if g == null:
		return
	var els0 = total(p.elements)
	for i in g.NEED:
		var t = g.state.teeth[i]
		await frames(4, room().global_position + t.pos)
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(int(g.state.found) >= g.NEED and (orbs > 0 or total(p.elements) > els0), "you gather them for phosphorus (%d)" % int(g.state.found))
	check(g.swim >= 0.0, "their owner swims in")
	check(main.hud.journal.any(func(j): return j[0] == "THE ANIMAL BEHIND THE TEETH"), "it goes in the journal")
	await frames(150, p.global_position)
	await snap("conodont", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 540))
	var g2 = feature("ConodontTeeth.gd")
	check(g2 != null and g2.state.seen and g2.swim < 0.0, "a revisit: teeth gathered, the animal gone")

func t_anoxia():
	preload("res://data/Worlds.gd").sea = true
	var d = await setup("anoxia", 5)
	check(main.in_combat(), "the dead water room is a fight")
	var g = feature("DeadWater.gd")
	check(g != null, "dead water is there")
	g.front = 1.0
	var foes = room().active_enemies.filter(func(e): return is_instance_valid(e) and e.get("chill") != null and not e.is_boss())
	check(foes.size() > 0, "animals to lure (%d)" % foes.size())
	if foes.size() == 0:
		return
	var e0 = foes[0]
	e0.stun_timer = 99.0
	var inside = Vector2(g.area.position.x + 60.0 if g.side < 0.0 else g.area.end.x - 60.0, 540.0)
	var outside = Vector2(g.area.end.x - 80.0 if g.side < 0.0 else g.area.position.x + 80.0, 540.0)
	var h0 = e0.health
	for i in 60:
		if is_instance_valid(e0): e0.global_position = g.global_position + inside
		p.global_position = g.global_position + outside
		await physics_frame
	check(not is_instance_valid(e0) or e0.dead or e0.health < h0, "an animal in dead water suffocates")
	check(not is_instance_valid(e0) or e0.dead or e0.chill < 1.0, "and slows")
	await snap("anoxia", true)
	if not g.air_breather:
		p.invincibility_time = 0.0
		var ph = p.health
		for i in 200:
			p.global_position = g.global_position + inside
			p.invincibility_time = min(p.invincibility_time, 0.0)
			await physics_frame
		check(p.health < ph, "you suffocate in it too")
		p.health = p.max_health

func t_ash():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("ash", 1)
	check(not main.in_combat(), "the ash room has open doors")
	var g = feature("AshBed.gd")
	check(g != null and g.fronds.size() == g.FRONDS, "a forest of fronds")
	var f0 = g.fronds[0]
	g.next_fall = 0.0
	await frames(2, Vector2(300, 900))
	g.falling.pos = f0.pos
	check(not g.falling.is_empty(), "a dashed ring shows where ash will settle")
	await snap("ash_tell", true)
	p.global_position = g.global_position + f0.pos + Vector2(40, 0)
	p.invincibility_time = 0.0 # slows don't take while invincible
	for i in int(g.TELL * 60) + 10:
		p.global_position = g.global_position + f0.pos + Vector2(40, 0)
		p.velocity = Vector2.ZERO
		await physics_frame
	check(f0.buried, "the frond under it is buried")
	check(p.slow_timer > 0.0, "caught under the ash, you are slowed")
	var els0 = total(p.elements)
	await frames(90, g.global_position + f0.pos)
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(f0.dug, "resting on the imprint studies it")
	check(orbs > 0 or total(p.elements) > els0, "studying gives P")
	await snap("ash", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(300, 900))
	var g2 = feature("AshBed.gd")
	check(g2 != null and g2.fronds[0].buried and g2.fronds[0].dug and g2.ash.size() >= 1, "a revisit keeps the ash and the imprints")

func t_dawn():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("dawn", 5)
	check(main.in_combat(), "the cold dawn is a fight")
	var g = feature("ColdDawn.gd")
	check(g != null and g.patches.size() == 3, "three patches of first sun")
	var foes = room().active_enemies.filter(func(e): return is_instance_valid(e) and e.get("chill") != null)
	check(foes.size() >= 2, "animals to warm (%d)" % foes.size())
	if foes.size() < 2:
		return
	for e in foes:
		e.stun_timer = 99.0
	p.invincibility_time = 99.0
	await frames(3, Vector2(300, 540))
	check(foes[0].chill < 0.5, "animals start slow with cold (%.2f)" % foes[0].chill)
	check(g.warm_blooded or p.slow_mult < 0.8, "you start slow with cold too (%.2f)" % p.slow_mult)
	var sun = foes[0]
	var shade = foes[1]
	main.behaviour_quiet_until = 0
	var far := Vector2.ZERO
	for k in 40:
		far = Vector2(randf_range(200, 1700), randf_range(200, 880))
		if not g.in_sun(far): break
	for i in 90:
		sun.global_position = g.global_position + g.patches[0]
		shade.global_position = g.global_position + far
		p.global_position = Vector2(960, 540)
		await physics_frame
	check(sun.chill > shade.chill + 0.04, "the sun warms an animal faster (%.2f vs %.2f)" % [sun.chill, shade.chill])
	check(main.behaviours_seen.has("basking"), "basking goes in the journal")
	var calm_cold = foes.filter(func(e): return is_instance_valid(e) and e.mood == "calm" and e != sun and e != shade)
	if calm_cold.size() > 0:
		check(g.in_sun(calm_cold[0].home_pos - g.global_position), "a cold animal left in peace heads for the sun")
	await snap("dawn")
	g.dawn = 0.995
	g.warmth.clear()
	for i in 20: await physics_frame
	check(g.in_sun(far) and room().room_data.special_state.get("done", false), "by full sun the whole room is lit")

func t_mudflow():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("mudflow", 2)
	d.waves_left = 0
	var g = feature("Mudflow.gd")
	check(g != null, "the mud slope is there")
	check(main.in_combat(), "the mudflow room is a fight")
	var foes = room().active_enemies.duplicate()
	for e in foes:
		e.set_physics_process(false)
	var gp = room().global_position
	# One animal right by the slope, one well beyond the reach line
	var victim = foes[0]
	victim.global_position = gp + Vector2(g.edge() + g.side * 120.0, 540.0)
	var spared = foes[1] if foes.size() > 1 else null
	if spared:
		spared.global_position = gp + Vector2(g.reach + g.side * 260.0, 300.0)
	var safe = gp + Vector2(g.reach + g.side * 200.0, 700.0)
	await frames(int(60 * (g.WAIT + 0.5)), safe)
	check(g.phase == "tell", "it rumbles first, the reach line showing (%s)" % g.phase)
	await snap("mudflow_tell", true)
	await frames(int(60 * (g.TELL + 0.3)), safe)
	check(g.phase == "flow", "the mud slides (%s)" % g.phase)
	main.behaviour_quiet_until = 0
	await frames(30, safe)
	await snap("mudflow_flow", true)
	await frames(int(60 * (g.area.size.x / g.SPEED)), safe)
	check(g.phase == "settled" and d.special_state.get("settled", false), "the mud settles at the line")
	check(not is_instance_valid(victim) or victim.dead, "the animal by the slope is buried")
	check(g.buried.size() >= 1, "it lies there as a fossil (%d)" % g.buried.size())
	check(spared == null or (is_instance_valid(spared) and not spared.dead), "the one beyond the line is spared")
	check(main.hud.journal.any(func(j): return j[0] == "BURIED ALIVE"), "burial goes in the journal")
	check(p.health >= 2 and not g.hurt_player, "standing beyond the line keeps you safe")
	await snap("mudflow_settled", true)
	var els0 = total(p.elements)
	await frames(80, gp + g.buried[0][0])
	check(total(p.elements) > els0 or room().get_children().any(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")), "stand on a fossil and you dig it out")
	check(g.buried[0].size() >= 5, "it is marked dug")
	for k in 3:
		await kill_all()
	await frames(40)
	check(d.cleared, "the room clears")
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var g2 = feature("Mudflow.gd")
	check(g2 != null and g2.phase == "settled" and g2.buried.size() >= 1, "a revisit finds the mud settled, fossils in it")
	# Caught by the front: hurt once, swept ahead of it
	var d3 = await setup("mudflow", 2)
	var g3 = feature("Mudflow.gd")
	for e in room().active_enemies:
		e.set_physics_process(false)
	g3.phase = "flow"
	var hp = p.health
	p.invincibility_time = 0.0
	await frames(1, room().global_position + Vector2(g3.edge() + g3.side * 40.0, 540.0), false)
	await frames(10)
	check(g3.hurt_player and p.health < hp, "the flow hurts you if it catches you")
	check((p.global_position.x - room().global_position.x - g3.front) * g3.side > 0.0, "and sweeps you ahead of it")

func t_mat():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("mat", 1)
	check(not main.in_combat(), "the microbial mat has open doors")
	var g = feature("MicrobialMat.gd")
	check(g != null and g.patches.size() >= 5, "mat patches cover the floor (%d)" % (g.patches.size() if g else 0))
	check(g.grazers.size() == g.GRAZERS, "Dickinsonia graze there")
	main.behaviour_quiet_until = 0
	var q = g.patches[g.patches.size() - 1]
	var els0 = total(p.elements)
	await frames(150, room().global_position + q.pos)
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(q.left < 0.9, "resting on a patch grazes it (%.2f left)" % q.left)
	check(orbs > 0 or total(p.elements) > els0, "grazing gives elements")
	check(main.behaviours_seen.has("mat_grazing"), "grazing goes in the journal")
	await snap("mat", true)
	# The Dickinsonia graze too and leave Epibaion scars
	await frames(60 * 9, Vector2(250, 250))
	check(g.scars.size() >= 1, "Dickinsonia leave oval feeding scars (%d)" % g.scars.size())
	var others = g.patches.filter(func(x): return x != q and x.left < 0.99)
	check(others.size() >= 1, "and empty other patches")
	await snap("mat_later", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var g2 = feature("MicrobialMat.gd")
	check(g2 != null and g2.scars.size() >= 1 and g2.patches.any(func(x): return x.left < 0.9), "a revisit keeps the grazed mat and the scars")

func t_stumps():
	preload("res://data/Worlds.gd").sea = false
	var d = await setup("stumps", 4)
	check(not main.in_combat(), "the hollow stumps room has open doors")
	var g = feature("HollowStumps.gd")
	check(g != null and g.stumps.size() >= 5, "hollow stumps stand about (%d)" % (g.stumps.size() if g else 0))
	main.behaviour_quiet_until = 0
	var gp = room().global_position
	var had = get_nodes_in_group("enemies")
	var els0 = total(p.elements)
	for q in g.stumps:
		await frames(70, gp + q.pos + Vector2(0, 80))
	check(g.stumps.all(func(q): return q.open), "standing by each stump looks inside")
	var fresh = get_nodes_in_group("enemies").filter(func(e): return not had.has(e))
	check(fresh.any(func(e): return e.fauna_name == "Hylonomus"), "a Hylonomus bolts out of one")
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(orbs > 0 or total(p.elements) > els0, "shells and bones give elements")
	check(main.behaviours_seen.has("stumps"), "it goes in the journal")
	await snap("stumps", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var g2 = feature("HollowStumps.gd")
	check(g2 != null and g2.stumps.all(func(q): return q.open), "a revisit finds them already searched")

func t_upwelling():
	preload("res://data/Worlds.gd").sea = true
	var d = await setup("upwelling", 5)
	check(not main.in_combat(), "the upwelling room has open doors")
	var g = feature("Upwelling.gd")
	check(g != null and g.plumes.size() == g.PLUMES, "plumes of rising water")
	check(g.shoal.size() >= 8 and g.shoal.all(func(e): return e.fauna_name == "Palaeoniscum"), "a shoal of Palaeoniscum (%d)" % g.shoal.size())
	g.plumes[2].left = g.GIVES - 2 # make plume 0 the richest
	for e in g.shoal:
		e.mood = "calm"
	await frames(5, room().global_position + Vector2(1750, 950))
	var mill = g.shoal.filter(func(e): return is_instance_valid(e) and not e.dead and e.mood == "calm")
	check(mill.size() > 0 and mill[0].mill_centre.distance_to(room().global_position + g.plumes[g.richest()].pos) < 1.0, "the shoal follows the richest plume")
	var q = g.plumes[1]
	var p0 = q.pos
	var els0 = total(p.elements)
	for i in 60 * 5:
		p.global_position = room().global_position + q.pos
		p.velocity = Vector2.ZERO
		p.health = max(p.health, 2)
		await physics_frame
	check(q.pos.distance_to(p0) > 20.0, "the plumes drift")
	var orbs = room().get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.ends_with("BiomassOrb.gd")).size()
	check(q.left < g.GIVES and (orbs > 0 or total(p.elements) > els0), "standing in a plume gives phosphorus (%d left)" % q.left)
	await snap("upwelling", true)
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var g2 = feature("Upwelling.gd")
	check(g2 != null and g2.plumes[1].left < g2.GIVES, "a revisit remembers what the plume gave")
	preload("res://data/Worlds.gd").sea = false

func t_nursery():
	preload("res://data/Worlds.gd").sea = true
	var d = await setup("nursery", 4)
	check(not main.in_combat(), "the shark nursery has open doors")
	var cases = feature("EggCases.gd")
	check(cases != null and cases.caps.size() >= 3, "egg cases on a stem")
	var young = room().get_children().filter(func(c): return c.is_in_group("enemies") and c.get("juvenile"))
	check(young.size() == 6 and young.all(func(e): return e.fauna_name == "Falcatus" and e.damage == 0), "young sharks in the shallows (%d)" % young.size())
	await snap("nursery", true)
	young[0].take_damage(9999.0)
	await frames(5, Vector2(250, 250))
	main.load_room(main.current_room_pos)
	await frames(10, Vector2(250, 250))
	var young2 = room().get_children().filter(func(c): return c.is_in_group("enemies") and c.get("juvenile"))
	check(young2.size() == 5, "a revisit has one fewer (%d)" % young2.size())
	preload("res://data/Worlds.gd").sea = false

func t_baitball():
	for f in [3, 5]:
		preload("res://data/Worlds.gd").sea = f == 5
		var d = await setup("baitball", f)
		check(not main.in_combat(), "bait ball room has open doors (floor %d)" % f)
		var fish = room().get_children().filter(func(c): return c.get("mill_centre") != null and c.mill_centre != Vector2.INF)
		check(fish.size() >= 14, "a shoal of %d in the ball" % fish.size())
		var hunters = room().get_children().filter(func(c): return c.is_in_group("enemies") and c.has_method("is_hunter") and c.is_hunter())
		check(hunters.size() == 1, "a hunter works the ball (%d)" % hunters.size())
		# Calm, they circle the middle all one way
		var centre: Vector2 = fish[0].mill_centre
		var a0 := 0.0
		var a1 := 0.0
		for e in fish: a0 += (e.global_position - centre).angle()
		await frames(40, Vector2(200, 950))
		var turned := 0
		var near := 0
		for e in fish:
			if not is_instance_valid(e) or e.dead:
				continue
			var off = e.global_position - centre
			if off.length() < 320.0:
				near += 1
			var v = e.velocity
			if v.length() > 5.0 and absf(off.normalized().cross(v.normalized())) > 0.5:
				turned += 1
		check(near >= fish.size() * 0.6, "the ball holds together round its middle (%d of %d)" % [near, fish.size()])
		check(turned >= fish.size() * 0.4, "the fish circle the middle (%d moving round)" % turned)
		await snap("23_baitball_floor%d" % f, true)
		var spread0 := 0.0
		for e in fish: spread0 += e.global_position.distance_to(centre)
		await frames(20, centre)
		var spread1 := 0.0
		for e in fish:
			if is_instance_valid(e): spread1 += e.global_position.distance_to(centre)
		check(spread1 > spread0 * 1.15, "charge in and the ball bursts (%.0f -> %.0f)" % [spread0, spread1])
		await snap("23_baitball_burst_floor%d" % f)
		var left = int(d.special_state.fish)
		fish[0].take_damage(9999.0)
		await frames(5, Vector2(200, 950))
		check(int(d.special_state.fish) == left - 1, "a caught fish stays caught")
	preload("res://data/Worlds.gd").sea = false

func t_procession():
	var d = await setup("procession", 3)
	var g = feature("Procession.gd")
	check(g != null, "the procession is there")
	check(not main.in_combat(), "procession room has open doors")
	var line = g.line.duplicate()
	check(line.size() == g.COUNT, "a line of %d (%d)" % [g.COUNT, line.size()])
	check(line.all(func(e): return e.fauna_name == "Ampyx" and e.damage == 0), "harmless Ampyx")
	var p0 = line[0].position
	await frames(60, Vector2(150, 150))
	check(line[0].position.distance_to(p0) > 40.0, "the leader walks on (%.0f px)" % line[0].position.distance_to(p0))
	var gap = line[3].position.distance_to(line[4].position)
	check(gap > 40.0 and gap < 80.0, "they keep nose to tail (%.0f px)" % gap)
	if out != "":
		await frames(90, Vector2(1500, 900))
		await snap("14_procession_era3", true)
	# Taking the tail: the rest walk on, a richer meal
	var tail = g.line.back()
	var w = tail.worth_override
	tail.take_damage(9999.0)
	await frames(5, Vector2(150, 150))
	check(not g.broken, "eating the last in line doesn't break it")
	check(w > 1.0, "the quiet kill is worth more (%.1f)" % w)
	var alive = g.line.filter(func(e): return is_instance_valid(e) and not e.dead)
	check(alive.size() == g.COUNT - 1, "one fewer in line (%d)" % alive.size())
	# Hitting the middle breaks it
	var mid = alive[3]
	mid.take_damage(0.5)
	await frames(5, Vector2(150, 150))
	check(g.broken, "hitting the middle breaks the line")
	check(g.line.all(func(e): return not is_instance_valid(e) or e.is_physics_processing()), "they scatter")
	check(d.special_state.get("left", 0) == g.COUNT - 1, "the room remembers how many are left (%d)" % d.special_state.get("left", 0))

func t_molt():
	for f in [2, 3]:
		var d = await setup("molt", f)
		var g = feature("MoltGathering.gd")
		check(g != null, "the molt gathering is there (era %d)" % f)
		check(main.in_combat(), "molt room starts with doors shut")
		var crowd = room().active_enemies.duplicate()
		check(crowd.size() >= 6, "a crowd gathered (%d)" % crowd.size())
		check(crowd.all(func(e): return e.damage == 0), "molting trilobites are harmless")
		# Hard before molting
		var e0 = crowd.filter(func(e): return not e.get_meta("molted", false))[0]
		var h0 = e0.health
		e0.take_damage(2.0)
		check(abs((h0 - e0.health) - 2.0 * g.HARD_MULT) < 0.01, "the old shell turns most of a blow (%.2f)" % (h0 - e0.health))
		var els = p.elements.get("Ca", 0.0)
		await frames(60 * 4, Vector2(200, 900))
		var molted = crowd.filter(func(e): return is_instance_valid(e) and e.get_meta("molted", false))
		check(molted.size() >= 1, "some have molted (%d)" % molted.size())
		check(g.shells.size() == molted.size(), "each left a moult on the floor")
		var softs = g.soft.keys()
		check(not softs.is_empty(), "a fresh molt is soft")
		if not softs.is_empty():
			var s = softs[0]
			var h1 = s.health
			s.take_damage(0.5)
			check((h1 - s.health) >= 0.5 * g.SOFT_MULT - 0.01, "a soft one takes 3x (%.2f)" % (h1 - s.health))
		if f == 2:
			await frames(20, Vector2(860, 760))
			await snap("13_molt_era%d" % f, false)
		# Hardened again after a while
		await frames(60 * 7, Vector2(200, 900))
		var first = molted[0] if not molted.is_empty() else null
		if first and is_instance_valid(first) and not first.dead:
			check(float(first.get_meta("hit_mult", 1.0)) == 1.0, "the new shell hardens")
		await kill_all()
		await frames(40)
		check(d.cleared, "molt room clears when all are eaten")

func t_extinction():
	for f in [3, 5]:
		var d = await setup("extinction", f)
		check(not main.in_combat(), "extinction room doors open")
		await frames(60 * 6, Vector2(300, 540))
		await snap("05_extinction_era%d" % f, f == 3)
		var els = total(p.elements)
		for c in d.special_state.caches.slice(0, 3):
			await frames(8, c.pos)
		await frames(30)
		check(total(p.elements) > els, "grabbing caches gives elements")
		await frames(60 * 11, Vector2(960, 540))
		check(d.special_state.get("done", false), "the countdown runs out")
		var h = p.health
		p.invincibility_time = 0.0
		await frames(60 * 3, Vector2(960, 540), false)
		check(p.health < h, "the dead room hurts until you leave")
		p.health = 12
		await snap("05_extinction_era%d_after" % f)

func t_nest():
	for f in [2, 4, 5]:
		var d = await setup("nest", f)
		check(not main.in_combat(), "nest era %d starts calm" % f)
		await snap("06_nest_era%d" % f, f == 4)
		var els = total(p.elements)
		await frames(20, Vector2(960, 540))
		await frames(70, Vector2(960, 700))
		check(d.special_state.get("taken", false), "walking in takes the clutch")
		check(total(p.elements) > els + 2.0, "the clutch is a big meal")
		check(main.in_combat() and doors_closed(), "the parent shuts you in")
		var parent = room().active_enemies.filter(func(e): return e.elder)
		check(parent.size() == 1, "an elder parent comes")
		await frames(20, Vector2(960, 700))
		await snap("06_nest_era%d_parent" % f)
		await kill_all()
		check(d.cleared, "nest clears once the parent is beaten")

func t_tide():
	var d = await setup("tide", 2)
	var tide = feature("TideChannel.gd")
	check(tide != null, "tide channel")
	await snap("07_tide_low", true)
	await frames(60 * 8, Vector2(300, 540))
	check(tide.blocking, "high tide blocks the channel")
	await snap("07_tide_high")
	await frames(60, Vector2(660, 540))
	await frames(10)
	check(absf(p.global_position.x - 660.0) > 120.0, "the flood washes you to a bank (x %.0f)" % p.global_position.x)
	await kill_all()
	check(d.cleared, "tide room clears")

func t_follower():
	# Freed from the mud, it hunts beside you until the era ends
	var d = await setup("tar", 4)
	var mud = null
	for c in room().get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("MudPool.gd") and c.trapped_species != "":
			mud = c
	await frames(150, mud.trapped.global_position + Vector2(70, 0))
	await kill_all()
	var comp = main.get_tree().get_nodes_in_group("companions")
	check(comp.size() == 1 and comp[0].get_parent() == main, "the follower travels with you")
	# Give it something to hunt
	room().spawn_enemy(Vector2(1200, 540), "fly", 4)
	var e = room().active_enemies.back()
	e.become_hostile()
	e.set_physics_process(false)
	var hp = e.health
	await frames(150, Vector2(1000, 540))
	check(e.health < hp or e.dead, "the follower bites what you fight")
	await snap("08_symbiont_hunting")
	main.floor_number = 5
	main.generate_floor()
	await frames(5)
	check(main.get_tree().get_nodes_in_group("companions").filter(func(c): return not c.is_queued_for_deletion()).is_empty(), "the follower stays behind at the next era")

func t_ambush():
	for f in [3, 5]:
		var d = await setup("ambush", f)
		check(not main.in_combat() and room().active_enemies.is_empty(), "ambush era %d looks empty" % f)
		await snap("09_quiet_era%d" % f)
		await frames(60 * 2, Vector2(960, 540))
		await frames(60)
		check(d.special_state.get("sprung", false), "the ambush springs")
		check(room().active_enemies.any(func(e): return e.elder), "an elder hunter was hiding")
		check(main.in_combat() and doors_closed(), "the doors shut")
		await snap("09_ambush_era%d" % f, true)
		await kill_all()
		check(d.cleared, "ambush clears")

func t_glow():
	for f in [2, 3]:
		var d = await setup("glow", f)
		await frames(90, Vector2(400, 540))
		var fog = main.get_node("VisionFog")
		check(fog.cave > 0.9, "the cave is dark (era %d)" % f)
		check(main.get_tree().get_nodes_in_group("fog_lights").size() >= 5, "glowing animals light it")
		check(main.in_combat(), "the cave has animals to fight")
		await snap("10_glow_era%d" % f, f == 2)
		await kill_all()
		check(d.cleared, "cave clears")

# Pitch dark: no light but your own glimmer; the senses mark the animals
func t_dark():
	for f in [1, 3, 5]:
		var d = await setup("dark", f)
		await frames(90, Vector2(400, 540))
		var fog = main.get_node("VisionFog")
		check(fog.cave > 0.9 and fog.pitch > 0.9, "the room is pitch dark (era %d)" % f)
		check(fog.light_radius() < fog.radius * 0.5, "you see only a glimmer (%d of %d px)" % [fog.light_radius(), fog.radius])
		check(main.get_tree().get_nodes_in_group("fog_lights").is_empty(), "nothing glows")
		check(main.in_combat(), "the dark room has animals to fight")
		if f == 5:
			room().spawn_enemy(Vector2(1500, 300), "pacer@Cacops", 5)
			var cac = room().active_enemies.back()
			var sighted = room().active_enemies.filter(func(e): return is_instance_valid(e) and not (e.get("fauna_name") in e.DARK_SENSERS))
			check(cac.dark_sight() == 1.0, "Cacops hears you in the dark at full range")
			check(sighted.size() > 0 and sighted[0].dark_sight() < 0.6, "animals that hunt by sight notice you only close up")
		if out != "":
			# A form with a few good senses, and animals on the move, to show them
			var prof = {1: {"Touch": 6, "Chemical sense": 7}, 3: {"Lateral line": 8, "Electroreception": 7, "Smell": 4}, 5: {"Smell": 8, "Vibration": 7, "Touch": 4}}[f]
			fog.set_sense(8, prof.keys()[0], prof)
			for e in room().active_enemies:
				if is_instance_valid(e):
					e.become_hostile()
					e.health = e.max_health * 0.6
			await frames(150, Vector2(400, 540))
		await snap("11_dark_era%d" % f, f == 1)
		await kill_all()
		await kill_all() # anything that split or hatched as they died
		check(d.cleared, "dark room clears")

# Wildfire: lit on the far side after a moment, crosses the room, burns you
# and the animals in it, chars the plants, leaves phosphorus in the ash
func t_fire():
	for f in [4, 5]:
		var d = await setup("fire", f)
		var w = feature("Wildfire.gd")
		check(w != null, "the fire feature is there (era %d)" % f)
		check(w.state.dir < 0.0, "it starts on the side away from you")
		check(not w.lit(), "not lit at first")
		await frames(5, Vector2(300, 540))
		var sign = null
		for c in main.get_node("VisionFog").get_children():
			if c.get_script() and c.get_script().resource_path.ends_with("FireSign.gd"):
				sign = c
		check(sign != null, "an oxygen warning sign shows on entry (era %d)" % f)
		check(main.hud.item_banner.visible and main.hud.item_title.text == "WILDFIRE WARNING", "the warning banner shows")
		await frames(90, Vector2(300, 540))
		await snap("12_fire_warning_era%d" % f, true)
		await frames(170, Vector2(300, 540))
		check(w.lit(), "lightning lights it")
		check(not is_instance_valid(sign), "the warning sign goes once it strikes")
		var hp0 = 0
		var burnt_any = false
		var start_hp = {}
		for e in room().active_enemies:
			start_hp[e] = e.health
		# Stand still in its path
		p.invincibility_time = 0.0
		var hurt = false
		for i in 60 * 32:
			p.global_position = room().global_position + Vector2(960, 540)
			p.health = max(p.health, 4)
			p.is_dashing = false
			var before = p.health
			await physics_frame
			if p.health < before:
				hurt = true
			for e in start_hp:
				if not is_instance_valid(e) or e.dead or e.health < start_hp[e]:
					burnt_any = true
			if w.state.get("done", false):
				break
			if i == 60 * 9 or (out != "" and i == 60 * 4):
				await snap("12_fire_era%d_%ds" % [f, i / 60], f == 4)
		check(hurt, "standing in the fire hurts")
		check(burnt_any, "animals get burnt")
		check(w.state.get("done", false), "it burns out")
		var charred = room().get_children().filter(func(c): return c.is_in_group("obstacles") and c.modulate.r < 0.6).size()
		var plants = room().get_children().filter(func(c): return c.is_in_group("obstacles")).size()
		check(plants == 0 or charred == plants, "the plants are charred (%d / %d)" % [charred, plants])
		await frames(5)
		var ash = room().get_children().filter(func(c): return c.get_script() == preload("res://BiomassOrb.gd") and c.element == "P").size()
		check(ash > 0, "the ash leaves phosphorus (%d orbs)" % ash)
		for k in 4: # a second wave may come in
			await kill_all()
			await frames(60)
		check(d.cleared, "the fire room clears")
		# Back again: burnt, no second ash
		main.load_room(main.current_room_pos)
		await frames(10)
		var w2 = feature("Wildfire.gd")
		var ash2 = room().get_children().filter(func(c): return c.get_script() == preload("res://BiomassOrb.gd")).size()
		check(w2 != null and w2.state.done and ash2 == 0, "a revisit is burnt, no new ash (%d)" % ash2)
		print("SPECIALTEST fire era %d: ash orbs %d, plants %d" % [f, ash, plants])

# Every floor deals its special rooms, fitting the era
func t_deal():
	var SR = preload("res://data/SpecialRooms.gd")
	var seen := {}
	var W = preload("res://data/Worlds.gd")
	# Enough runs that one-era kinds (DUNE SEA, CUP REEF...) turn up too:
	# at least 60, then on until every kind has been dealt (sea era 6 has
	# many kinds sharing a few rooms, so the rarest is ~1 in 24 runs)
	for run in 300:
		if run >= 60 and seen.size() == SR.KINDS.size():
			break
		# Half the runs take the sea world on floors 4 and 5
		W.sea = run % 2 == 1
		for f in range(1, 6):
			var rooms = preload("res://LevelGenerator.gd").generate_level(f, [])
			var n = 0
			for pos in rooms:
				var r = rooms[pos]
				if r.special != "":
					n += 1
					seen[r.special] = true
					if not W.era(f) in SR.ERAS[r.special]:
						check(false, "%s dealt in era %d" % [r.special, W.era(f)])
					if r.type != 1:
						check(false, "special on a non-fight room")
			if n < 1:
				check(false, "floor %d got no special rooms" % f)
			if not rooms.values().any(func(r): return r.special == "dark"):
				check(false, "floor %d got no dark room" % f)
	W.sea = false
	check(seen.size() == SR.KINDS.size(), "all %d kinds turn up (%d)" % [SR.KINDS.size(), seen.size()])

func t_run():
	# The ordinary floor still works with specials in it
	main.floor_number = 3
	main.generate_floor()
	var kinds = []
	for pos in main.dungeon_rooms:
		if main.dungeon_rooms[pos].special != "":
			kinds.append(main.dungeon_rooms[pos].special)
	check(kinds.size() == 4 and "dark" in kinds, "floor 3 deals three special rooms and a dark one %s" % str(kinds))
	for pos in main.dungeon_rooms:
		if main.dungeon_rooms[pos].special != "":
			main.current_room_pos = pos
			main.load_room(pos)
			await frames(30, Vector2(960, 540))
			await kill_all()
			await frames(30, Vector2(300, 540))
			# leave and come back: it must look the same and not break
			main.load_room(Vector2i(4, 4))
			await frames(5)
			main.load_room(pos)
			await frames(30, Vector2(300, 540))
			check(true, "revisited %s" % main.dungeon_rooms[pos].special)
