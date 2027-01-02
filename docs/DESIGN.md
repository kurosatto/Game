# Design rules and decisions

This is the owner's direction for the game, collected from two and a half
months of development (October 2026 to January 2027). Each entry says what was
decided and, where it matters, what was tried and rejected, so that nobody
brings it back by accident. If you want to undo one of these, ask the owner
first.

## The idea

- **Evolution through real lineages.** The run starts as an ancient single cell
  and branches through the real tree of life: arthropods, molluscs,
  echinoderms, chordates and more. It should be fun for people who love
  taxonomy, and biologically accurate.
- **Playable forms must have living members today.** Extinct animals appear
  only as enemies, bosses and scenery. The tree lives in `data/Lineages.gd`.
- **Each evolution choice stays on one path.** Every card offered must look
  like its parent, so a shrimp never turns into a beetle. When you add forms,
  make each node a group whose children all look alike. Tips below family
  level are subfamilies or genera, which is fine.
- **Eras in order:** Ediacaran, Cambrian, Ordovician, then the run splits by
  form into a **sea world** and a **land world** for the last floors
  (Carboniferous and Permian, `data/Worlds.gd`). Amphibious forms pick at two
  trapdoors. An endgame floor (the Great Dying) opens after a won run
  (`data/Endgame.gd`).
- **Lineages open through challenges.** A fresh save has only the arthropod
  branch open at the first split. The others open by meeting biology goals
  (`data/Progress.gd` CHALLENGES). Every split keeps one branch open.
- **Every animal behaves like the real one.** Hunters stalk and eat real prey
  (`data/FoodWeb.gd`), prey flees in shoals, trilobites molt, herbivores
  stampede, and so on (`data/Behaviours.gd`). Animals idle calmly until they
  notice you. Everything leaves its real trace fossil (ichnogenus) track
  (`data/Traces.gd`). Behaviours you see are logged in the field journal.
- **Special rooms are real fossil sites or events:** mass molts, microbial
  mats, wildfires in the high-oxygen Carboniferous, a drying pool, a falling
  tree, the Tully monster, Hallucigenia and dozens more (`data/SpecialRooms.gd`,
  `rooms/`). Rooms the player hasn't seen yet are dealt first.

## Progression

- **No random upgrade picks.** Random upgrade cards were tried and the owner
  found them too frequent and too random. Instead prey drops real elements
  (Ca, Si, Fe, Zn, Cu, P, S), which **bank across runs**. On the main menu,
  **GROW YOUR LINEAGE** spends them on permanent parts (spines, magnetite
  teeth, horns, eyespots...), up to 3 ranks each. Some parts are locked behind
  biology goals (`data/Unlocks.gd`). The owner likes this fixed menu.
- **In a run, the BODY screen** only offers membrane repair and laying a
  clutch (real reproduction for the lineage, which you hatch from after a
  death on that floor).
- Arthropods molt at each new era. Treasure rooms hold 14 real-trait items, no
  repeats per run (`data/Items.gd`).
- Your last run's creature is fossilised in the era it died, and you can dig
  it up.

## Controls

- **Twin stick only.** Move and attack. Two touch sticks on phones, no touch
  action buttons.
- **No dash and no zap.** Both were removed on every device in December 2026
  ("I don't see a value of them"), along with the slow forms' escape moves.
  Don't add them back. Lampreys latch by swimming into an animal instead.
- Each lineage attacks its own way: the cell throws lysosomes a short way,
  others bite, pinch, sting, grab with tentacles or hold a filter fan
  (`data/Lineages.gd` WEAPONS).
- Aim assist is on. The Android back button pauses. The game pauses itself when
  it loses focus.

## Look

- **Pen and sepia ink on paper, with a pale colour wash**, like a naturalist's
  sketchbook. This is the default art style. It is chosen from ten samples;
  the owner's second choice was chunky 32 px pixel art.
- The main menu's ART STYLE picker offers the sepia default plus the other
  sample styles as full-screen shaders (`data/ArtStyles.gd`). The owner chose
  to keep them (9 styles now, after two were removed).
- Creatures are **drawn and animated in code** (`PlayerBody.gd`, `bosses/`),
  not painted sprites. Improve motion and quality, not the style.
- **Not cute.** A cute restyle (big eyes, blush, pastels) was reverted.
- **No drop shadows, no ground shadows, no glowing lights on creatures, no
  bleached colours.** Nothing shiny, neon or 3D.
- The owner loves the sliding, skittering arthropod walk and wants more motion
  like it.
- **No walls.** Room edges fade softly into dark water, and obstacles are
  inked knolls drawn like a relief map (contour lines and hachures). Wide
  "open basins" with a following camera join some rooms with open passes.
  The owner likes Spore and Vampire Survivors and **does not want it to look
  or play like The Binding of Isaac**. Door sprites are hidden; the minimap is
  an inked survey chart.
- One calm scenery theme per floor. Scenery is indestructible and doesn't
  react to hits.
- The camera is close and follows you, zoomed to your sight range. Unseen
  areas are blurred and dimmed, not black (caves and dark rooms stay black).
- The health pickup is a simple anatomical heart (a round red one looked wrong).
- The app icon is an inked amoeba on a paper roundel (`generate_icon.py`).

## Senses

- Sight is short on purpose: the cell sees about 220 px, the best eyes about
  580 px. Eyeless forms (cell, crinoids, urchins and other echinoderms, some
  bivalves) see 110 px but get stronger touch, smell and vibration senses.
- Each non-visual sense has its own ink mark, label and soft cue.
- One pitch-dark room per floor tests the other senses.

## Text

- **Less text.** The era page shows only the controls, with an ERA INFO button
  for dates and facts. The pause screen is one page, pictures first. Fact
  banners are a small name tag; full facts are in the field journal. Field
  notes are quests with a tiny mark, no banners.
- Any tap, key or pad button skips the era page.

## Difficulty

- The owner found the game too easy twice; later eras are tougher, free hearts
  are rare and bosses rest less. The first world is slower-paced
  (`FIRST_WORLD_PACE`). All knobs live in `data/Difficulty.gd`. If it becomes
  too hard, soften heals or enemy health first.

## Sound

- Music: tracks from OpenGameArt (CC0 and CC-BY), listed with credits in
  `data/MusicCredits.gd` and `CREDITS.md`. CC-BY credits must stay. Keep music
  well under the sound effects and avoid harsh, bright or distorted tracks. The
  menu always plays "Snowfall". Tracks the owner disliked were removed; others
  play at random per floor. Debug builds show the track number so the owner
  can name favourites.
- Sound effects are synthesised (`generate_combat_sfx.py`, then
  `tools/build_combat_sfx.py C`, the softened set the owner picked). Every
  sound needs mid and high frequencies, or phone speakers can't play it.

## Things the owner doesn't want

- No shop and no coins. No weekly or daily routines.
- No copying a specific existing game's look.
- Don't bring back: dash, zap, random upgrade cards, walls around rooms, drop
  shadows, creature glow, cute faces, wildlife banners over play.
