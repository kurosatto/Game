# Behaviours.gd
# Real animal behaviours the prey and hunters show (Enemy.gd shoals, cover,
# scavenging; rooms/FeedingRush.gd). The first time you see one in a run,
# Main.note_behaviour shows its name and one short line as a small tag, and
# the whole fact goes into the field journal on the pause screen.
extends RefCounted

const ALL = {
	"many_eyes": {"title": "MANY EYES",
		"fact": "In a group someone is always looking up, so a shoal or herd spots a hunter from further off than one animal alone could. It is one of the oldest reasons animals live together.",
		"short": "Groups see you coming; a straggler doesn't"},
	"flash": {"title": "FLASH EXPANSION",
		"fact": "Attacked, a shoal bursts outward in a split second, every fish darting away from the middle at once, then closes up again behind the hunter. It leaves a lunging predator snapping at empty water.",
		"short": "Burst the shoal, then run down the strays"},
	"confusion": {"title": "CONFUSION EFFECT",
		"fact": "A hunter chasing one of a crowd keeps losing it among the others that look just the same. Predators catch far fewer prey from a big shoal, which is why they single out the odd one out.",
		"short": "Hunters lose track in a crowd and pick off stragglers"},
	"cover": {"title": "TAKING COVER",
		"fact": "Startled cockroaches run for cracks and cover, and small fish dart into weed. Hidden and still, they are very hard to find, and today's do just what their Palaeozoic relatives did.",
		"short": "Walk into the growth to flush it out"},
	"scavenge": {"title": "SCAVENGERS",
		"fact": "Few meals go to waste. Horseshoe crabs, cockroaches, crabs and little fish all pick at carrion, and in a sea without vultures the small animals clean up. Heads down at a meal, they hardly look up.",
		"short": "A kill is bait: wait by it"},
	"migration": {"title": "ON THE MOVE",
		"fact": "Many animals travel together, following food, water and the seasons. Shoals of shrimp, fish and squid still pass along coasts in their millions, and millipedes march in swarms big enough to stop trains in Japan. Beds packed with jawless Sacabambaspis or ammonoid shells, and bonebeds of Lystrosaurus, hint that they moved in crowds too.",
		"short": "A crowd passing through: catch what you can before it's gone"},
	"kin": {"title": "SAFETY IN NUMBERS",
		"fact": "Animals of a kind crowd together because a hunter can only take one, and the one in the middle is the least likely to be it: the selfish herd. To this shoal you look like one more of them, so they let you in, and hunters find you harder to single out.",
		"short": "Your own kind: they swim with you and hide you, till you bite one"},
	"carrion_feeder": {"title": "BUILT FOR CARRION",
		"fact": "Some lineages live on the dead. Hagfish bore into a carcass and feed from inside it, even soaking up food through their skin; horseshoe crabs, crabs and sea stars gather on carrion within hours. Your kind strips a carcass fast.",
		"short": "Your lineage eats carcasses far faster"},
	"silk": {"title": "TRIP LINES",
		"fact": "Long before orb webs, spiders laid silk lines across the ground and felt through them for anything that brushed past. Silk is older than spiders' webs: Carboniferous Arthrolycosa already had spinnerets.",
		"short": "Silk that misses lies as a trip line and snags runners"},
	"rush": {"title": "FEEDING RUSH",
		"fact": "A hunter that finds a crowd of prey eats as fast as it can while the chance lasts. Today a sardine bait ball can be finished in minutes by sharks, dolphins and birds together.",
		"short": "Quick catches spill extra elements"},
}
