# SpecialRooms.gd
# Ten kinds of side room, beside the fights, the treasure room and the
# mineral seep. LevelGenerator.gd deals a few per floor from the kinds that
# fit the era (a room keeps RoomType.NORMAL and gets room_data.special), and
# rooms/SpecialRoom.gd runs them. Everything here is plausible for its era:
# the animals are the era's own (data/Fauna.gd), the events are real ones.
# Only the GROW screen gives upgrades: these rooms pay out in elements,
# hearts and help, never in random traits.
extends RefCounted

const FAUNA = preload("res://data/Fauna.gd")
const BIOMINERALS = preload("res://data/Biominerals.gd")
const INK = Color(0.24, 0.15, 0.08)
const PAPER = Color(0.95, 0.9, 0.78)

# "extinction" (OXYGEN CRASH and the other countdown rooms, rooms/Extinction.gd)
# is out of the pool: kuro didn't like it (2026-11-26)
const KINDS = ["vent", "tar", "dig", "frenzy", "nest", "tide", "ambush", "glow", "dark", "fire", "molt", "procession", "meadow", "drought", "treefall", "brachiopods", "current", "cupreef", "baitball", "dunes", "mudflow", "mat", "stumps", "upwelling", "nursery", "dawn", "ash", "anoxia", "trapdoors", "fall", "range", "hyoliths", "tully", "hallucigenia", "conodont", "spawning", "aegirocassis", "trackway", "concretions"]

# Which eras each kind can turn up in. No brood care, hunters lying in wait
# or animal sidekicks before the Cambrian; no glowing animals known on land
# before the Mesozoic, so the glow cave is a sea cave.
# Eras 6 and 7 are the sea worlds of floors 4 and 5 (data/Worlds.gd).
const ERAS = {
	"vent": [1, 2, 3, 4, 5, 6, 7], "tar": [1, 2, 3, 4, 5, 6, 7], "dig": [1, 2, 3, 4, 5, 6, 7],
	"frenzy": [1, 2, 3, 4, 5, 6, 7], "extinction": [1, 2, 3, 4, 5, 6, 7], "tide": [1, 2, 3, 4, 5, 6, 7],
	"nest": [2, 3, 4, 5, 6], "ambush": [2, 3, 4, 5, 6, 7], "glow": [2, 3],
	"dark": [1, 2, 3, 4, 5, 6, 7],
	# Land plants to burn, and air rich enough in oxygen to burn them often
	"fire": [4, 5],
	# Trilobites gathering to shed their shells together; the last of them
	# lived on in the Carboniferous and Permian seas
	"molt": [2, 3, 6, 7],
	# Blind Ampyx trilobites walking nose to tail, from Fezouata in Morocco
	"procession": [3],
	# Sea-lily meadows: the Ordovician and the Mississippian "Age of Crinoids"
	"meadow": [3, 6],
	# Monsoon dry seasons on the Permian lowlands: ponds shrank to puddles
	"drought": [5],
	# Scale trees of the coal swamps, 30 m tall on shallow roots
	"treefall": [4],
	# Lamp-shell beds of the late Palaeozoic seas, Richthofenia among them
	"brachiopods": [6, 7],
	# Graptolites drifting in the plankton: the Ordovician was their heyday
	"current": [3],
	# Archaeocyaths built the first animal reefs, in the early Cambrian
	"cupreef": [2],
	# Shoals milling in a ball while a hunter cuts through them: early
	# jawless fish, the cephalopod shoals of Bear Gulch, Kupferschiefer fish
	"baitball": [3, 6, 7],
	# Early Permian sand seas: the Coconino and Cornberg sandstones
	"dunes": [5],
	# Mud sliding off the Cathedral Escarpment buried the Burgess Shale animals
	"mudflow": [2],
	# Ediacaran sea floors were carpeted with bacterial mats, grazed by Dickinsonia
	"mat": [1],
	# Joggins, Nova Scotia: hollow scale-tree stumps holding the first reptiles
	"stumps": [4],
	# The Phosphoria Sea: Permian upwelling that laid down a phosphate giant
	"upwelling": [7],
	# Shallow shark nurseries: Bandringa at Mazon Creek, Palaeoxyris egg cases
	"nursery": [6],
	# Cold-blooded animals of the Permian lowlands basking in the first sun
	"dawn": [5],
	# Mistaken Point: frond forests smothered by volcanic ash settling through the sea
	"ash": [1],
	# The Zechstein Sea: oxygen-starved bottom water, whole fish in the Kupferschiefer
	"anoxia": [7],
	# Segmented trapdoor spiders like Arthrolycosa on the coal-swamp floor
	"trapdoors": [4],
	# A dead giant on the sea floor: Edestus, Helicoprion; hagfish already scavenged
	"fall": [6, 7],
	# A big hunter walking its home range: sea scorpion, gorgonopsid, river shark
	"range": [3, 5, 6],
	# Burgess Shale mud: Haplophrentis hyoliths and the Ottoia worms that ate them
	"hyoliths": [2],
	# Mazon Creek, Illinois: the Tully monster, a puzzle since 1958
	"tully": [6],
	# Burgess Shale: Hallucigenia, first drawn upside down and back to front
	"hallucigenia": [2],
	# Conodonts: known only from their teeth until 1983 (Promissum, Soom Shale)
	"conodont": [3],
	# Funisia at Ediacara: clumps of tubes all one size, settled from one spawning
	"spawning": [1],
	# Fezouata, Morocco: Aegirocassis, a 2 m radiodont that filtered plankton
	"aegirocassis": [3],
	# Diplichnites cuithensis: Arthropleura trackways in Scotland and Nova Scotia
	"trackway": [4],
	# Mazon Creek, Illinois: fossils sealed inside siderite nodules
	"concretions": [6],
}

# The picture each place has on the PLACES page of the fossil record
# (MainMenu.show_places): an animal you meet there
const PICS = {
	"vent": "lineages/ancestral_collar_cell", "tar": "lineages/beetle", "dig": "lineages/early_mollusc",
	"frenzy": "fauna/marrella", "nest": "fauna/diictodon", "tide": "lineages/horseshoe_crab",
	"ambush": "fauna/megalograptus", "glow": "lineages/squid_line", "dark": "lineages/hagfish",
	"fire": "fauna/meganeura", "molt": "fauna/olenoides", "procession": "fauna/isotelus",
	"meadow": "lineages/sea_lily", "drought": "lineages/lobe_finned_shorewalker", "treefall": "lineages/sauropsid",
	"brachiopods": "lineages/sea_star", "current": "fauna/orthoceras", "cupreef": "fauna/marrella",
	"baitball": "fauna/sacabambaspis", "dunes": "lineages/scorpion", "mudflow": "fauna/opabinia",
	"mat": "fauna/dickinsonia", "stumps": "lineages/sauropsid", "upwelling": "lineages/ray_finned_fish",
	"nursery": "lineages/early_shark", "dawn": "lineages/synapsid", "ash": "fauna/charnia",
	"anoxia": "lineages/ray_finned_fish", "trapdoors": "lineages/spider", "fall": "lineages/atlantic_hagfish",
	"range": "fauna/inostrancevia", "hyoliths": "fauna/olenoides", "tully": "lineages/lamprey",
	"hallucigenia": "fauna/helenodora", "conodont": "lineages/jawless_fish", "spawning": "fauna/fractofusus",
	"aegirocassis": "lineages/early_arthropod", "trackway": "lineages/millipede",
	"concretions": "lineages/horseshoe_crab",
}

static func pic(kind: String) -> String:
	return "res://assets/%s_sheet.png" % PICS.get(kind, "lineages/ancestral_collar_cell")

# Rooms with nothing to fight when you walk in: open doors, open ground
const PEACEFUL = ["vent", "dig", "extinction", "nest", "ambush", "procession", "drought", "brachiopods", "cupreef", "baitball", "mat", "stumps", "upwelling", "nursery", "ash", "fall", "range", "hyoliths", "tully", "hallucigenia", "conodont", "spawning", "aegirocassis", "trackway", "concretions"]

const Worlds = preload("res://data/Worlds.gd")

# f is a floor in the world being played (or an era, see Worlds.era)
static func kinds_for(f: int) -> Array:
	var e = Worlds.era(f)
	return KINDS.filter(func(k): return e in ERAS[k])

# One pitch-dark room on every floor, on top of these (LevelGenerator.gd),
# so the senses always get a room where they are the only way to hunt
static func count_for(f: int) -> int:
	return 2 if f <= 2 else 3

# Rooms with no light at all: the senses (SenseHints.gd) find the animals
static func is_dark(kind: String) -> bool:
	return kind == "dark"

static func is_land(f: int) -> bool:
	return Worlds.is_land(f)

# ---- Names and facts, per era where it matters ----
static func title(kind: String, f: int) -> String:
	match kind:
		"vent": return "HOT SPRING" if is_land(f) else "HYDROTHERMAL VENT"
		"tar": return ["SOFT SILT", "MUD FLOW", "SOFT MUD", "SWAMP MUD", "TAR SEEP", "LIME MUD", "SOFT MUD"][Worlds.era(f) - 1]
		"dig": return "FOSSIL BED"
		"frenzy": return "FEEDING FRENZY"
		"extinction": return EXTINCTIONS[Worlds.era(f)].title
		"nest": return NESTS[Worlds.era(f)].title
		"tide": return "TIDAL CHANNEL"
		"ambush": return "QUIET ROOM"
		"glow": return "GLOWING CAVE"
		"dark": return "NIGHT" if is_land(f) else "THE DEEP"
		"fire": return "WILDFIRE"
		"molt": return "MASS MOLT"
		"procession": return "TRILOBITE PROCESSION"
		"meadow": return "CRINOID MEADOW"
		"drought": return "DRYING POOL"
		"treefall": return "FALLING TREE"
		"brachiopods": return "LAMP-SHELL BED"
		"current": return "STRONG CURRENT"
		"cupreef": return "CUP REEF"
		"baitball": return "BAIT BALL"
		"dunes": return "DUNE SEA"
		"mudflow": return "MUDFLOW"
		"mat": return "MICROBIAL MAT"
		"stumps": return "HOLLOW STUMPS"
		"upwelling": return "UPWELLING"
		"nursery": return "SHARK NURSERY"
		"dawn": return "COLD DAWN"
		"ash": return "VOLCANIC ASH"
		"anoxia": return "DEAD WATER"
		"trapdoors": return "TRAPDOOR SPIDERS"
		"fall": return "FALLEN GIANT"
		"range": return "HUNTER'S RANGE"
		"hyoliths": return "HYOLITH FIELD"
		"tully": return "TULLY MONSTER"
		"hallucigenia": return "HALLUCIGENIA"
		"conodont": return "CONODONT TEETH"
		"spawning": return "MASS SPAWNING"
		"aegirocassis": return "GENTLE GIANT"
		"trackway": return "GIANT TRACKS"
		"concretions": return "IRONSTONE NODULES"
	return kind.to_upper()

static func fact(kind: String, f: int) -> String:
	match kind:
		"vent":
			if is_land(f):
				return "Hot springs bubble up where groundwater meets hot rock; their warm, mineral water is full of life."
			return "Black smokers pour out hot water full of iron and sulfur. Whole communities live on the chemicals, with no sunlight at all."
		"tar":
			return [
				"Ediacaran animals were smothered by sudden falls of silt; that is how their soft bodies were preserved.",
				"The Burgess Shale animals were buried alive by underwater mudflows, which kept even their guts and legs.",
				"Soft seafloor mud could trap a slow animal; trilobites are often found where they sank.",
				"Coal-swamp mud was so airless that whole animals sank in and fossilised, as at Mazon Creek.",
				"Sticky tar seeps, where oil reaches the surface, have trapped animals for millions of years.",
				"The Bear Gulch bay had a still, airless bottom of lime mud. Animals that sank into it kept even their colours and gut contents.",
				"Late Permian seas lost their oxygen near the bottom; the Kupferschiefer is black mud where fish lie whole."][Worlds.era(f) - 1]
		"dig":
			return "Rock here is older than the animals around you. Break it open to see what lived before them."
		"frenzy":
			return FRENZY[Worlds.era(f)].fact
		"extinction":
			return EXTINCTIONS[Worlds.era(f)].fact
		"nest":
			return NESTS[Worlds.era(f)].fact
		"tide":
			return "Half a billion years ago the Moon was closer and a day lasted about 21 hours, so the tides ran higher than they do today."
		"ambush":
			return "Ambush hunters lie still and wait. A quiet room is not always an empty one."
		"glow":
			if f <= 2:
				return "Sea pens and other soft corals have glowed for at least 540 million years. They flash when something brushes past."
			return "Comb jellies and sea pens light up the dark when they are disturbed. Use their glow to see."
		"dark":
			return [
				"The oldest Ediacaran animals, at Mistaken Point, lived on the deep seafloor where no sunlight reached.",
				"Cambrian arthropods already had antennae and sensory hairs to feel their way through dark, muddy water.",
				"Below about 200 m the sea is black. Fish feel moving water with their lateral line and find prey unseen.",
				"Spiders and scorpions hunt at night by feeling footsteps through the ground, as they did in the coal swamps.",
				"Many animals hunt at night by smell, touch and sound, when the day's hunters can't see them.",
				"Sharks find prey in the dark with their ampullae of Lorenzini, pores that feel the faint electricity of a beating heart.",
				"In the deep, dark water off the Permian reefs, fish and sharks hunted by their lateral lines and electric sense."][Worlds.era(f) - 1]
		"meadow":
			if Worlds.era(f) == 6:
				return "The early Carboniferous is called the Age of Crinoids: sea lilies grew in meadows so thick that whole limestones, like the Burlington Limestone of Iowa, are made almost entirely of their broken stems. Small animals hid among the stalks, and hunters stalked them there."
			return "Ordovician sea floors grew the first great meadows of sea lilies, crinoids standing on long stalks and combing the current for food with feathery arms. Small animals sheltered among them."
		"dunes":
			return "Early Permian deserts held sand seas as big as the Sahara, and their dunes are now the Coconino and Cornberg sandstones. The steep slip faces are covered in trackways: Chelichnus, left by synapsids plodding up and down the sand, and the tiny tracks of spiders and scorpions, Octopodichnus and Paleohelcura."
		"baitball":
			return BAITBALL[Worlds.era(f) if Worlds.era(f) in BAITBALL else 3].fact
		"trapdoors":
			return "Arthrolycosa belonged to the Mesothelae, spiders with a segmented belly, and one family of them still lives in Southeast Asia: Liphistius. It waits in a burrow under a hinged silk lid, with lines of silk fanned out over the ground around it. A footfall on a line, and it rushes out and drags the prey under. Spiders hunted this way long before any spun a web to catch flying insects."
		"concretions":
			return "Lumps of ironstone lie in the estuary mud. Each one grew round something buried here: split it to see what."
		"trackway":
			return "Something with dozens of legs, half a metre wide, walked across this swamp floor. Its trackway is still here."
		"aegirocassis":
			return "A cousin of Anomalocaris over 2 m long cruises through the Ordovician sea, combing plankton out of the water with fine bristles."
		"spawning":
			return "Funisia grew in clumps of soft tubes on the Ediacaran sea floor, and every tube in a clump is the same age. They spawned all at once."
		"conodont":
			return "Tiny teeth of calcium phosphate lie all over the sea floor. For 130 years they were all anyone knew of the animal that grew them."
		"hallucigenia":
			return "A little Burgess Shale animal so strange it was named for a dream. Its first describers got it upside down and back to front. Watch it closely, and see it the right way up."
		"tully":
			return "Mazon Creek in Illinois was a muddy estuary, and thousands of Tully monsters are fossilised there: soft swimmers with eyes on a stiff bar and a long proboscis ending in a toothed claw. Nobody agrees what kind of animal it was."
		"hyoliths":
			return "Hyoliths like Haplophrentis lay on the Cambrian mud, little cone-shaped shells with a lid, propped up on two curved struts. Priapulid worms like Ottoia lay in burrows among them and shot out a hooked proboscis to seize them: Ottoia fossils have hyoliths in their guts, swallowed whole."
		"range":
			var hunter = {3: "Megalograptus, a sea scorpion", 5: "Inostrancevia, a sabre-toothed gorgonopsian", 6: "Orthacanthus, a river shark"}.get(Worlds.era(f), "a big hunter")
			return "This is the home range of an old %s. Big hunters walk their range over and over, and the animals living there keep still and keep to cover as it passes." % hunter
		"fall":
			var who = "Helicoprion, with its spiral whorl of teeth" if Worlds.era(f) == 7 else "Edestus, with its shear-like rows of teeth"
			return "A dead %s has sunk to the sea floor. A big body feeds a crowd for weeks: small fish and crustaceans first, then sharks drawn by the smell. Hagfish were already scavenging 300 million years ago." % who
		"anoxia":
			return "In the Permian Zechstein Sea, bottom water now and then lost its oxygen and filled with hydrogen sulphide. Fish that swam into it died where they were, and with no scavengers to touch them they lie whole in the Kupferschiefer shale of Germany, whole shoals of Palaeoniscum together, every scale in place."
		"ash":
			return "At Mistaken Point in Newfoundland, falls of volcanic ash settling through the sea smothered whole forests of Ediacaran fronds where they stood, and kept their outlines as imprints, thousands to a bedding plane. Because they were buried alive and in place, these beds show how the first large animals lived side by side."
		"dawn":
			return "Reptiles, amphibians and the early synapsids made little heat of their own. After a cold night they were sluggish until the sun warmed them, so, like lizards and crocodiles today, they basked in the first light. The tall sails of Dimetrodon and Edaphosaurus may have helped them warm up faster, though that is still argued over: some think the sails were for show. The synapsid line went on to make its own heat, as mammals do."
		"nursery":
			return "Carboniferous sharks laid their eggs in shallow, sheltered water, away from the big hunters offshore. At Mazon Creek in Illinois, the young of Bandringa, a long-snouted shark, are found with spiral Palaeoxyris egg cases in what was a coastal nursery, while the adults lived out at sea. Sharks still use nurseries like this today."
		"upwelling":
			return "Along the Permian Phosphoria Sea, cold deep water rich in phosphate welled up to the surface. The plankton bloomed and shoals of fish crowded in to feed, and the phosphate settled on the sea floor as the biggest phosphorite deposit in the United States, still mined for fertiliser."
		"stumps":
			return "At Joggins in Nova Scotia, floods buried scale-tree stumps upright; they rotted hollow and filled with mud. Inside them are the bones of Hylonomus, the oldest known reptile, and the amphibian Dendrerpeton, the shells of Dendropupa, one of the first land snails, and millipedes. Small animals sheltered in the stumps, or fell in and were trapped."
		"mat":
			return "Before animals burrowed, Ediacaran sea floors were carpeted with bacterial mats, wrinkled like elephant skin. Dickinsonia lay on the mat and digested it through its underside, then glided on: chains of its faint oval feeding scars, called Epibaion, end at a Dickinsonia fossil. Kimberella scraped the mat with a proboscis, leaving fans of paired scratches. Collar cells like you live on bacteria too."
		"mudflow":
			return "The Burgess Shale animals lived at the foot of the Cathedral Escarpment, a reef cliff hundreds of metres high. Now and then its muddy slope gave way and a cloud of mud slid down over the sea floor, burying everything alive. Sealed off from scavengers and oxygen, their soft bodies, guts and gills were kept as the finest fossils of the Cambrian."
		"cupreef":
			return "The first reefs built by animals grew in the early Cambrian, from archaeocyaths: vase-shaped sponges with two porous walls, one inside the other. They thrived for barely 15 million years and then vanished, but in their day small animals sheltered among the cups."
		"current":
			return "Ordovician seas teemed with graptolites: colonies of tiny filter feeders strung along saw-toothed branches, drifting in the plankton wherever the currents took them. They spread round the world so fast, and changed so quickly, that geologists date Ordovician rocks by which graptolites they hold."
		"brachiopods":
			if Worlds.era(f) == 7:
				return "Brachiopods, or lamp shells, were the commonest shellfish of the Palaeozoic seas. In the Permian reefs lived the strangest of all: Richthofenia, a horn-shaped shell with a lid, cemented to the reef like a coral. A brachiopod feeds with a coiled lophophore inside its gaping shell, and snaps shut when it feels the water move. The Great Dying wiped most of them out, and clams took their place."
			return "Brachiopods, or lamp shells, were the commonest shellfish of the Palaeozoic seas, packed in beds on the sea floor. A brachiopod feeds with a coiled lophophore inside its gaping shell, and snaps shut when it feels the water move. A few kinds, like Lingula, still live today."
		"treefall":
			return "The coal swamps were forests of giant club mosses like Lepidodendron, 30 m tall on shallow roots called Stigmaria spread through wet peat. They toppled easily, and fossil forests are strewn with their fallen trunks, patterned all over with diamond-shaped leaf scars. Cockroaches swarmed in the rotting wood and leaf litter."
		"drought":
			return "Permian lowlands had monsoon seasons, and in the dry months ponds shrank to puddles. Fish crowded into the last of the water, and those left on the mud died there. Lungfish dug into the mud, sealed themselves in and slept until the rains came back; their burrows, some with the fish still inside, are found by the hundred in Permian red beds."
		"procession":
			return "About 480 million years ago in what is now Morocco, lines of the little trilobite Ampyx were buried as they walked, up to 22 in single file, each touching the one in front with its long spines. Ampyx was blind: the line kept together by touch, perhaps moving off to escape a storm or to spawn. It is one of the oldest signs of animals moving together."
		"molt":
			return MOLTERS[Worlds.era(f) if Worlds.era(f) in MOLTERS else 3].fact
		"fire":
			if f <= 4:
				return "Late Carboniferous air was about 35% oxygen, against 21% today, so lightning set the forests burning again and again. Coal from this time is full of fossil charcoal, called fusain. Ash puts back the phosphorus the plants had locked up."
			return "Early Permian air still held more oxygen than today's, and wildfires swept the dry uplands. Their charcoal lies in the rocks beside the bones. Ash puts back the phosphorus the plants had locked up."
	return ""

# What to do, in one short line
static func how(kind: String, f: int) -> String:
	match kind:
		"vent": return "Rest in the warm ring to heal. Too close and it scalds."
		"tar": return "The mud slows everything. Stand by the trapped animal to pull it free, and it will follow you and hunt beside you for the rest of this era."
		"dig": return "Attack the rock to break it open."
		"frenzy": return "A swarm of small prey. Eat them before they scatter!"
		"extinction": return "Grab the elements and get out before the room turns deadly."
		"nest": return "Take the %s for a big meal, then deal with the parent." % NESTS[Worlds.era(f)].label.to_lower()
		"tide": return "The tide comes in and splits the room. Cross at low tide."
		"ambush": return ""
		"glow": return "It's dark. Glowing animals light the way."
		"dark": return "Pitch dark. Hunt with your senses. Sight hunters see you only up close."
		"fire": return "A fire front sweeps the room. Stay ahead of it or dash through."
		"meadow": return "Thick sea lilies everywhere: slip between them to hide, or to stalk."
		"procession": return "They're blind and walk by touch. Take them from the back and the line walks on; hit the middle and it breaks."
		"trapdoors": return "Tread softly near silk lines: creep up or shoot a lid to flush its spider out dazed."
		"concretions": return "Break the nodules open for iron, and see what each one holds."
		"trackway": return "Walk along the faint trackway to read it, and find what made it."
		"aegirocassis": return "Eat the drifting plankton before its combs sweep it up. Swim beside it to watch."
		"spawning": return "Wait for the spawn, then swim through the cloud to eat it."
		"conodont": return "Gather the glinting teeth for phosphorus. Gather enough, and meet their owner."
		"hallucigenia": return "It is shy: rush near it and it scurries off. Hold still close by to sketch it."
		"tully": return "It is shy: rush near it and it darts off. Hold still close by to sketch it."
		"hyoliths": return "Rest by a hyolith to eat it. Where the mud stirs, a worm is about to strike: keep out of its reach."
		"range": return "Keep out of its sight, or hide in the growth, and pick over the remains of its kills. If it sees you, it attacks."
		"fall": return "Rest on the carcass to feed. But the scent carries, and every few bites a big shark follows it in."
		"anoxia": return "Dead water creeps in. Lure animals into it to suffocate, and stay out unless you breathe air."
		"ash": return "Ash settles inside the dashed rings: step out or be slowed. Rest on a buried frond to study its imprint."
		"dawn": return "Everything is slow with cold until the sun warms it, and warms far faster in the sunlit patches. Strike while they are cold."
		"nursery": return "Young sharks dart about the shallows: quick, but weak. Rest by the egg cases to open them."
		"upwelling": return "Stand in a plume of rising water to gather phosphorus. The shoal follows the richest one."
		"stumps": return "Stand by a stump to look inside. Catch whatever bolts out, and dig out shells and bones for elements."
		"mat": return "Rest on a mat patch to graze it. The Dickinsonia are grazing the same patches: get to the good ones first."
		"mudflow": return "The slope is about to give way. Get beyond the dashed line, and leave the animals behind it to be buried. Stand on a fossil to dig it out."
		"dunes": return "Loose sand on the steep side of each dune slides you downwind. When the sand blows, animals lose sight of you."
		"baitball": return "A shoal circles in a tight ball while a hunter picks at it. Charge in to burst it, then chase the strays."
		"cupreef": return "Little Marrella hide in the cups. Come close and they dart out to another cup: catch them in the open."
		"current": return "A current sweeps the room and keeps changing direction. Ride it, and catch the drifting graptolites."
		"brachiopods": return "They feel the water move and snap shut. Creep up, wait for them to open, then lunge."
		"treefall": return "A scale tree is about to fall. Get out from under its shadow and lure the animals beneath it."
		"drought": return "The pool is drying up. Stranded fish are easy prey; stand on a lungfish burrow in the dry mud to dig it out."
		"molt": return "Their shells are hard. Wait for one to molt, then strike while it's soft."
	return ""

# ---- Per-kind details ----
# The animal trapped in the mud is the era's follower (SYMBIONTS): free it
# and it joins you (kuro, 2026-11-25: the rescue and follower rooms are one)
static func trapped_for(f: int) -> String:
	return SYMBIONTS[Worlds.era(f)].species

# Trilobites gathered to molt (rooms/MoltGathering.gd)
const MOLTERS = {
	2: {"species": "Olenoides", "count": 7, "fact": "An arthropod can only grow by shedding its shell, and for a day or two after, until the new one hardens, it is soft and helpless. Beds of trilobite moults lie heaped together, as if they gathered to molt in numbers, the way horseshoe crabs and spiny lobsters still do."},
	6: {"species": "Phillipsia", "count": 7, "fact": "Trilobites were nearly gone by the Carboniferous, but the last ones still gathered to molt, and their shed shells lie heaped in the limestone. A freshly molted arthropod is soft for days."},
	7: {"species": "Ditomopyge", "count": 7, "fact": "Some of the very last trilobites, gathered to molt in the Permian reefs. They had molted this way for 270 million years, and soon there would be none."},
	3: {"species": "Isotelus", "count": 6, "fact": "Giant Ordovician trilobites are found packed together in their hundreds, many of them empty moults: they seem to have gathered to molt and mate. A freshly molted arthropod is soft for days, and the shed shell is often eaten for its calcium."},
}

# A milling shoal and the hunter working it (rooms/SpecialRoom.gd _baitball)
const BAITBALL = {
	3: {"species": "Arandaspis", "hunter": "charger@Orthoceras", "count": 16, "fact": "Small fish under attack bunch together and circle as one, so tightly that a hunter can't pick out a single fish to chase. Jawless Arandaspis may have shoaled like this, with the straight-shelled nautiloid Orthoceras among their hunters."},
	6: {"species": "Syllipsimopodi", "hunter": "fly@Falcatus", "count": 16, "fact": "Squid and their kin circle in tight shoals when hunters come, so that no single one can be singled out. Bear Gulch held both: little Syllipsimopodi and the small shark Falcatus that hunted them."},
	7: {"species": "Palaeoniscum", "hunter": "fly@Coelacanthus", "count": 18, "fact": "Kupferschiefer slabs hold whole shoals of Palaeoniscum. Small fish under attack circle in a tight ball so no single one can be singled out; hunters like Coelacanthus had to break the ball up first."},
}

# Small prey that comes in a crowd
const FRENZY = {
	1: {"species": "Spriggina", "count": 12, "fact": "Ediacaran seafloors could be crowded with small animals grazing the microbial mat."},
	2: {"species": "Marrella", "count": 14, "fact": "Marrella is the commonest Burgess Shale animal; thousands have been found on single beds."},
	3: {"species": "Arandaspis", "count": 12, "fact": "Early jawless fish swam in schools, like many small fish today, for safety in numbers."},
	4: {"species": "Archimylacris", "count": 14, "fact": "Roachoids swarmed over the coal-swamp floor, eating rotting plants."},
	5: {"species": "Permocupes", "count": 16, "fact": "Beetles were already boring into Permian wood in their hundreds."},
	6: {"species": "Syllipsimopodi", "count": 12, "fact": "Many small cephalopods swim in great shoals, as squid do today, and the Bear Gulch bay held plenty of them."},
	7: {"species": "Palaeoniscum", "count": 14, "fact": "Kupferschiefer slabs hold whole shoals of Palaeoniscum that died together when the bottom water lost its oxygen."},
}

const EXTINCTIONS = {
	1: {"title": "OXYGEN CRASH", "tint": Color(0.18, 0.14, 0.12), "fact": "At the end of the Ediacaran much of the seafloor lost its oxygen, and most Ediacaran animals vanished."},
	2: {"title": "DEAD WATER", "tint": Color(0.2, 0.17, 0.12), "fact": "Late in the Cambrian, waves of oxygen-starved water spread over the shelves and wiped out most trilobite families, again and again."},
	3: {"title": "ICE AGE", "tint": Color(0.82, 0.9, 0.97), "fact": "The end-Ordovician ice age chilled and drained the shallow seas and killed about 85% of species, the second worst extinction ever."},
	4: {"title": "FOREST COLLAPSE", "tint": Color(0.62, 0.48, 0.3), "fact": "About 305 million years ago the climate dried and the coal-swamp rainforests broke up into patches, and much of their wildlife died out."},
	6: {"title": "FALLING SEAS", "tint": Color(0.75, 0.85, 0.9), "fact": "As ice sheets grew over the south pole in the middle Carboniferous, the seas drained off the shelves and many crinoids, corals and sharks died out."},
	7: {"title": "THE GREAT DYING", "tint": Color(0.45, 0.42, 0.25), "fact": "The Siberian Traps eruptions warmed the oceans, stripped them of oxygen and turned them acid. About 96% of sea species died; trilobites and sea scorpions were gone for ever."},
	5: {"title": "THE GREAT DYING", "tint": Color(0.5, 0.42, 0.18), "fact": "The Siberian Traps eruptions heated, poisoned and acidified the world. About 90% of species died, the worst extinction in Earth's history."},
}
const EXTINCTION_TIME := 16.0

const NESTS = {
	2: {"title": "BROOD", "label": "EGGS", "parent": "Waptia", "type": "fly",
		"fact": "Some Waptia fossils carry a clutch of eggs under the shell: the oldest known parental care."},
	3: {"title": "SPAWNING GROUND", "label": "EGGS", "parent": "Megalograptus", "type": "pacer",
		"fact": "Sea scorpions gathered in shallow water to moult and mate, like their horseshoe crab relatives, which still spawn on beaches."},
	4: {"title": "SCORPION BROOD", "label": "BROOD", "parent": "Pulmonoscorpius", "type": "pacer",
		"fact": "Every scorpion mother carries her newborn brood on her back until their first moult, and defends them fiercely."},
	6: {"title": "SHARK NURSERY", "label": "EGG CASES", "parent": "Orthacanthus", "type": "charger",
		"fact": "Carboniferous shark egg cases are common fossils, and the baby sharks of Mazon Creek show that coastal shallows were shark nurseries, as they are today."},
	5: {"title": "BURROW", "label": "YOUNG", "parent": "Diictodon", "type": "burrower",
		"fact": "Diictodon dug corkscrew burrows; some fossil burrows hold adults, and some a huddle of young."},
}

# Followers (rooms/Companion.gd). Animals often trail a hunter to snatch the
# prey it flushes out, the way cattle egrets follow grazing cows.
const SYMBIONTS = {
	1: {"species": "Spriggina", "type": "fly"},
	2: {"species": "Waptia", "type": "fly"},
	3: {"species": "Arandaspis", "type": "fly"},
	4: {"species": "Meganeura", "type": "fly"},
	5: {"species": "Captorhinus", "type": "fly"},
	6: {"species": "Falcatus", "type": "fly"},
	7: {"species": "Palaeoniscum", "type": "fly"},
}

const AMBUSHERS = {
	2: {"species": "Sanctacaris", "type": "pacer"},
	3: {"species": "Megalograptus", "type": "pacer"},
	4: {"species": "Pulmonoscorpius", "type": "pacer"},
	5: {"species": "Inostrancevia", "type": "pacer"},
	6: {"species": "Tyrannophontes", "type": "pacer"},
	7: {"species": "Campylocephalus", "type": "pacer"},
}

# What the fossil bed holds: always something older than the era you're in
const FOSSILS = {
	1: {"name": "Grypania", "shape": "coil", "fact": "Grypania, a coiled ribbon about 1.9 billion years old, may be the oldest fossil big enough to see: probably a giant alga."},
	2: {"name": "Dickinsonia", "shape": "quilt", "fact": "Dickinsonia, an Ediacaran animal that lived before you. Fat molecules kept in its fossils show it was an animal."},
	3: {"name": "Olenoides", "shape": "trilobite", "fact": "A Cambrian trilobite. Trilobites were already around 100 million years by now and lasted another 200 million."},
	4: {"name": "Graptolite", "shape": "graptolite", "fact": "Graptolites were colonies of tiny animals in a saw-toothed tube. They change so fast through time that geologists use them to date rocks."},
	6: {"name": "Dunkleosteus", "shape": "skull", "fact": "The armoured head of Dunkleosteus, a Devonian placoderm up to about 4 m long. Instead of teeth it had self-sharpening blades of bone, and it was gone by the Carboniferous."},
	7: {"name": "Goniatites", "shape": "coil", "fact": "A Carboniferous ammonoid. Ammonoids lived through ice ages and extinctions, and would even outlast the Great Dying, to die out with the dinosaurs."},
	5: {"name": "Lepidodendron", "shape": "bark", "fact": "Bark of Lepidodendron, a 30 m club-moss tree of the coal swamps. Its diamond leaf scars are among the commonest Carboniferous fossils."},
}

# ---- Helpers ----
static func era_elements(f: int) -> Array:
	return preload("res://MineralSeep.gd").era_elements(f)

# Something the era's animals can't give you
static func rare_element(f: int) -> String:
	var have = era_elements(f)
	for el in ["Zn", "Cu", "Fe", "S", "Ca"]:
		if not el in have:
			return el
	return "Zn"

# A burst of element orbs that fly to the player (BiomassOrb.gd)
static func spill(parent: Node, pos: Vector2, els: Array, units: float, orbs: int = 6):
	if els.is_empty():
		els = ["Ca"]
	for i in orbs:
		var orb = preload("res://BiomassOrb.gd").new()
		orb.value = units / orbs
		orb.element = els[i % els.size()]
		orb.position = pos + Vector2(randf_range(-24, 24), randf_range(-18, 18))
		parent.add_child(orb)

# A field-notebook label: ink capitals on a pale slip, big enough for a phone
static func draw_label(ci: CanvasItem, pos: Vector2, text: String, size: int = 26, alpha: float = 1.0):
	var font: Font = ThemeDB.fallback_font
	var w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var r = Rect2(pos - Vector2(w / 2.0 + 10.0, size * 0.85), Vector2(w + 20.0, size * 1.2))
	ci.draw_rect(r, Color(PAPER, 0.82 * alpha))
	ci.draw_rect(r, Color(INK, 0.7 * alpha), false, 2.0)
	ci.draw_string(font, Vector2(pos.x - w / 2.0, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK, alpha))

static func species(f: int, name: String) -> Dictionary:
	return FAUNA.get_species(f, name)
