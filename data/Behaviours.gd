# Behaviours.gd
# Real animal behaviours the prey and hunters show (Enemy.gd shoals, cover,
# scavenging; rooms/FeedingRush.gd). The first time you see one in a run,
# Main.note_behaviour shows its name and one short line as a small tag, and
# the whole fact goes into the field journal on the pause screen.
extends RefCounted

# Each one's "pic" is a sheet under assets/ ("fauna/x" or "lineages/x")
# shown beside it on the BEHAVIOURS page of the fossil record
const ORDER = ["many_eyes", "flash", "confusion", "cover", "scavenge", "migration", "kin", "carrion_feeder", "silk", "electro", "pry", "hawking", "ambush", "lurk", "rush", "egg_case", "sandstorm", "aposematism", "platyceras", "boss_feeds", "klepto", "enrol", "juvenile", "parent_care", "obrution", "autotomy", "coprolite", "mat_grazing", "slime", "courtship", "stumps", "worm_hunt", "play_dead", "venom"]

# The behaviours a playable form brings with it (each is checked the same
# way in play: by the form's ancestry), named on its evolution card
const FORM_PERKS = {
	"ambush": ["octopus_line", "scorpion", "mantis_shrimp_line"],
	"aposematism": ["millipede", "nudibranch", "sea_slug_line"],
	"platyceras": ["sea_snail"],
	"carrion_feeder": ["hagfish", "horseshoe_crab", "malacostracan", "sea_star"],
	"pry": ["sea_star_line", "sea_star", "predatory_sea_snail", "moon_snail"],
	"hawking": ["dragonfly_line"],
	"slime": ["hagfish"],
}

static func perks_for(form_id: String) -> Array:
	var line: Array = preload("res://data/Reproduction.gd").ancestry(form_id)
	var out: Array = []
	for id in FORM_PERKS:
		if FORM_PERKS[id].any(func(c): return line.has(c)):
			out.append(id)
	return out

static func sheet(id: String) -> String:
	return "res://assets/%s_sheet.png" % ALL[id].pic

const ALL = {
	"many_eyes": {"pic": "fauna/sacabambaspis", "title": "MANY EYES",
		"fact": "In a group someone is always looking up, so a shoal or herd spots a hunter from further off than one animal alone could. It is one of the oldest reasons animals live together.",
		"short": "Groups see you coming; a straggler doesn't"},
	"flash": {"pic": "lineages/ray_finned_fish", "title": "FLASH EXPANSION",
		"fact": "Attacked, a shoal bursts outward in a split second, every fish darting away from the middle at once, then closes up again behind the hunter. It leaves a lunging predator snapping at empty water.",
		"short": "Burst the shoal, then run down the strays"},
	"confusion": {"pic": "fauna/orthoceras", "title": "CONFUSION EFFECT",
		"fact": "A hunter chasing one of a crowd keeps losing it among the others that look just the same. Predators catch far fewer prey from a big shoal, which is why they single out the odd one out.",
		"short": "Hunters lose track in a crowd and pick off stragglers"},
	"cover": {"pic": "fauna/archimylacris", "title": "TAKING COVER",
		"fact": "Startled cockroaches run for cracks and cover, and small fish dart into weed. Hidden and still, they are very hard to find, and today's do just what their Palaeozoic relatives did.",
		"short": "Walk into the growth to flush it out"},
	"scavenge": {"pic": "fauna/marrella", "title": "SCAVENGERS",
		"fact": "Few meals go to waste. Horseshoe crabs, cockroaches, crabs and little fish all pick at carrion, and in a sea without vultures the small animals clean up. Heads down at a meal, they hardly look up.",
		"short": "A kill is bait: wait by it"},
	"migration": {"pic": "fauna/lystrosaurus", "title": "ON THE MOVE",
		"fact": "Many animals travel together, following food, water and the seasons. Shoals of shrimp, fish and squid still pass along coasts in their millions, and millipedes march in swarms big enough to stop trains in Japan. Beds packed with jawless Sacabambaspis or ammonoid shells, and bonebeds of Lystrosaurus, hint that they moved in crowds too.",
		"short": "A crowd passing through: catch what you can before it's gone"},
	"kin": {"pic": "lineages/jawless_fish", "title": "SAFETY IN NUMBERS",
		"fact": "Animals of a kind crowd together because a hunter can only take one, and the one in the middle is the least likely to be it: the selfish herd. To this shoal you look like one more of them, so they let you in, and hunters find you harder to single out.",
		"short": "Your own kind: they swim with you and hide you, till you bite one"},
	"carrion_feeder": {"pic": "lineages/atlantic_hagfish", "title": "BUILT FOR CARRION",
		"fact": "Some lineages live on the dead. Hagfish bore into a carcass and feed from inside it, even soaking up food through their skin; horseshoe crabs, crabs and sea stars gather on carrion within hours. Your kind strips a carcass fast.",
		"short": "Your lineage eats carcasses far faster"},
	"silk": {"pic": "lineages/spider", "title": "TRIP LINES",
		"fact": "Long before orb webs, spiders laid silk lines across the ground and felt through them for anything that brushed past. Silk is older than spiders' webs: Carboniferous Arthrolycosa already had spinnerets.",
		"short": "Silk that misses lies as a trip line and snags runners"},
	"electro": {"pic": "lineages/early_shark", "title": "ELECTRORECEPTION",
		"fact": "Every living animal leaks a tiny electric field from its beating heart and working muscles. Sharks, chimaeras and sturgeons feel it through jelly-filled pores in the snout, the ampullae of Lorenzini, and find prey hidden in sand or weed that no eye could see.",
		"short": "You feel hidden prey's heartbeat, and can aim at it"},
	"pry": {"pic": "lineages/sea_star_line", "title": "PRYING IT OPEN",
		"fact": "A sea star wraps its arms round a closed shell and pulls with hundreds of tube feet, for hours if it must, until the shell's muscle tires and it gapes by a fraction of a millimetre. That is enough: the sea star slips its own stomach in through the crack and digests the animal inside its shell.",
		"short": "Hold on to a shut shell and you'll pry it open"},
	"hawking": {"pic": "fauna/meganeura", "title": "HAWKING",
		"fact": "Dragonflies hunt on the wing: they fold their spiny legs into a basket and scoop prey out of the air without slowing down. Their giant Carboniferous relatives, the griffinflies, hunted the same way.",
		"short": "Catch prey at full speed for extra"},
	"ambush": {"pic": "lineages/octopus_line", "title": "AMBUSH",
		"fact": "Octopuses wait in dens, scorpions in burrows and mantis shrimps in holes, perfectly still until prey comes close, then strike faster than it can react. A hunter that can't be seen gets the first blow for free.",
		"short": "Wait hidden in growth, then strike for double"},
	"lurk": {"pic": "fauna/pulmonoscorpius", "title": "SIT AND WAIT",
		"fact": "Many hunters don't chase at all. Scorpions and wolf spiders wait at a burrow mouth or in cover, sometimes for hours, and strike only when prey walks within reach. Spending almost no energy, a scorpion can live a year on a few meals.",
		"short": "Growth may hide a hunter, not just prey"},
	"egg_case": {"pic": "lineages/shark_line", "title": "SPIRAL EGG CASE",
		"fact": "Palaeoxyris is a fossil shark egg capsule, a spindle with spiral ridges and a long stalk once wound round water plants. Horn sharks and Port Jackson sharks still lay spiral egg cases and wedge them into rocks; a fat yolk feeds the pup for months, which makes an unguarded case a meal.",
		"short": "Rest against an egg case to tear it open"},
	"sandstorm": {"pic": "fauna/diictodon", "title": "BLOWING SAND",
		"fact": "In a sandstorm animals stop, shut their eyes and nostrils, or burrow. A hunter can't see prey a few metres off, and nothing can follow a track: the wind fills every footprint. Only tracks made on damp sand, then quickly buried by dry, survive as fossils.",
		"short": "In a gust of sand, animals lose sight of you"},
	"aposematism": {"pic": "lineages/millipede", "title": "WARNING TASTE",
		"fact": "Millipedes ooze cyanide and quinones, sea hares and nudibranchs are laced with toxins. A predator that bites one spits it out and remembers: young birds that try a foul-tasting caterpillar once leave its kind alone for good. Many such animals wear bold colours so they are remembered quickly.",
		"short": "Bitten once, its kind leaves you alone"},
	"platyceras": {"pic": "lineages/sea_snail", "title": "LODGER ON A SEA LILY",
		"fact": "Platyceras snails clung to the cups of sea lilies, right over the anus, and lived on their waste for years. Fossil crinoids are found with the snail still in place, from the Ordovician to the Permian: one of the longest-lasting partnerships in the fossil record.",
		"short": "A sea snail resting among sea lilies gets fed"},
	"boss_feeds": {"pic": "fauna/opabinia", "title": "TOP PREDATOR",
		"fact": "The biggest hunter in a place eats whatever it can catch, and every meal keeps it going. Fossil Anomalocaris-like predators, eurypterids and big sharks are often found with the remains of small animals in their guts or droppings.",
		"short": "Small prey that stray into the giant heal it"},
	"klepto": {"pic": "fauna/inostrancevia", "title": "STOLEN KILL",
		"fact": "A kill is a prize anyone bigger can take. Hyenas and lions rob each other, big sharks drive small ones off a carcass, and gorgonopsians like Inostrancevia, the top predators of their day, could have bullied any smaller hunter off its meal.",
		"short": "A bigger hunter drives a smaller one off its kill"},
	"enrol": {"pic": "fauna/isotelus", "title": "ROLLING UP",
		"fact": "Trilobites could roll up like woodlice, tucking their soft legs under the armoured back. Whole beds of them are found enrolled together, as if a whole group felt the same danger at once and curled up where they lay.",
		"short": "Hit one and its neighbours roll up too"},
	"juvenile": {"pic": "fauna/olenoides", "title": "GROWING UP",
		"fact": "Animals grow, and the young often look quite different from their parents. Trilobites are known from every stage of growth, from tiny larvae a millimetre across to adults, because each moult left a shell behind. Young ones are smaller, weaker and easier prey.",
		"short": "Young ones are smaller and weaker"},
	"parent_care": {"pic": "lineages/synapsid", "title": "GUARDING THE YOUNG",
		"fact": "Parents that look after their young are older than dinosaurs. Heleosaurus, a Middle Permian synapsid from South Africa, was found buried with four young huddled beside it, and Cambrian Waptia carried clutches of eggs under its shell. Hurt a young one and its parent comes for you.",
		"short": "Hurt a young one and its parent charges"},
	"obrution": {"pic": "fauna/marrella", "title": "BURIED ALIVE",
		"fact": "Most animals rot or are eaten when they die. The Burgess Shale animals were buried alive by mudflows sliding off a reef cliff, sealed away from scavengers and oxygen, so even their guts, gills and legs were kept as dark films on the rock. Geologists call sudden burial like this obrution.",
		"short": "Mud buries them where they stand"},
	"autotomy": {"pic": "lineages/sauropsid", "title": "DROPPING THE TAIL",
		"fact": "Many lizards can shed their tail when caught: it snaps off along weak planes in the bones and keeps thrashing while its owner runs. The oldest animal known to do it is Captorhinus, a small Early Permian reptile with the same fracture planes in its tail bones, 289 million years ago.",
		"short": "It leaves its tail wriggling and runs"},
	"coprolite": {"pic": "lineages/early_shark", "title": "FOSSIL DUNG",
		"fact": "Coprolites, fossil droppings, show who ate whom: Permian ones from Texas are packed with fish scales and amphibian bones, and shark droppings come out twisted like a screw from the spiral valve in their gut. They are rich in phosphate; in the 1800s English farmers dug them up by the ton as fertiliser.",
		"short": "Hunters leave droppings: see what they ate"},
	"mat_grazing": {"pic": "fauna/dickinsonia", "title": "GRAZING THE MAT",
		"fact": "The first animals fed on the bacterial mats that covered the Ediacaran sea floor. Dickinsonia had no mouth: it lay on the mat and digested it through its underside, leaving an oval scar each time it moved on.",
		"short": "Rest on the mat to graze it"},
	"slime": {"pic": "lineages/atlantic_hagfish", "title": "SLIME",
		"fact": "Grabbed, a hagfish floods the water with slime: a teaspoon of mucus and threads swells into a litre in a fraction of a second and clogs the attacker's gills, so even sharks spit it out. Tethymyxine, a fossil hagfish 100 million years old, already had the row of slime glands.",
		"short": "Bite a hagfish and choke on slime"},
	"courtship": {"pic": "lineages/early_shark", "title": "COURTSHIP",
		"fact": "One slab from Bear Gulch, Montana, holds two little Falcatus sharks together: the male gripping the female's fin with the hooked spine over his head, perhaps the oldest fossil courtship. The brush-topped fin spine of Stethacanthus males and the spiny heads of male Echinochimaera were most likely for display too. A courting pair has eyes only for each other.",
		"short": "Courting pairs barely notice you"},
	"stumps": {"pic": "lineages/sauropsid", "title": "SHELTER IN A STUMP",
		"fact": "Hollow tree stumps were shelters, and traps. At Joggins in Nova Scotia, the stumps of scale trees buried 310 million years ago hold the bones of the oldest known reptile, Hylonomus, alongside amphibians, land snails and millipedes that crept or fell inside.",
		"short": "Small animals shelter in hollow stumps"},
	"worm_hunt": {"pic": "fauna/olenoides", "title": "DIGGING FOR WORMS",
		"fact": "Cambrian rocks in Sweden and elsewhere hold trilobite resting marks, Rusophycus, dug right on top of worm burrows: the trilobite felt a worm moving in the mud and dug it out. It is the oldest record of a hunter digging up its prey. Priapulid worms like Ottoia were common in the Burgess Shale mud.",
		"short": "Stand on a moving burrow to dig the worm out"},
	"play_dead": {"pic": "lineages/beetle", "title": "PLAYING DEAD",
		"fact": "Disturbed, many beetles drop, pull in their legs and lie still, sometimes for minutes. Lots of hunters only strike at prey that moves, so a beetle that freezes is often left alone. Beetles first appear in the Permian, and Permocupes is one of the oldest.",
		"short": "Corner a beetle and it lies still"},
	"venom": {"pic": "lineages/centipede", "title": "VENOM",
		"fact": "Centipedes have carried venom for over 300 million years: their first pair of legs is a pair of fangs, and Carboniferous Latzelia already had them. Scorpions have stung since they lived in the sea. Venom works fast, so a hunter can let go and wait.",
		"short": "Centipede and scorpion bites slow you"},
	"rush": {"pic": "lineages/shark_line", "title": "FEEDING RUSH",
		"fact": "A hunter that finds a crowd of prey eats as fast as it can while the chance lasts. Today a sardine bait ball can be finished in minutes by sharks, dolphins and birds together.",
		"short": "Quick catches spill extra elements"},
}
