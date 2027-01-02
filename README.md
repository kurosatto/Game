# Evo Roguelike: Primordial Genesis

A twin-stick roguelike about evolution. Start as an ancient cell in the
Ediacaran sea, eat your way through the Cambrian and Ordovician, and evolve
along real, living lineages (arthropods, molluscs, echinoderms, fish and more)
into the forests and seas of the Carboniferous and Permian.

Every animal you meet is a real fossil species with its real behaviour:
trilobites molt, griffinflies hold territory, hunters stalk real prey, and
everything leaves its own trace fossil. The art is a naturalist's pen and
sepia ink sketchbook, with ten more styles to pick from.

**Version 1.0.0**

## Play

| Platform | Download |
|---|---|
| Browser (installable on phones via *Add to Home screen*) | https://kurosatto.github.io/Game/ |
| Android | [EvoRoguelike.apk](https://github.com/kurosatto/Game/releases/download/android-latest/EvoRoguelike.apk) |
| Windows | [EvoRoguelike.exe](https://github.com/kurosatto/Game/releases/download/windows-latest/EvoRoguelike.exe) |

Both downloads are rebuilt from `main` on every push.

## Controls

| | Keyboard and mouse | Gamepad | Touch |
|---|---|---|---|
| Move | WASD / arrows | left stick / d-pad | left stick |
| Attack | mouse, or I J K L | right stick | right stick |
| Body screen | G | Y | BODY |
| Pause | Esc | Start / View | back button |

## Building

Open the project in Godot 4.7.1 and export with the presets in
`export_presets.cfg` (Android, Web, Windows Desktop). The GitHub workflows in
`.github/workflows/` do the same on every push to `main`. Headless tests live
in `tools/` and run with
`godot --headless --path . -s res://tools/<name>.gd` (the quick set:
`tools/run_quick_tests.sh`).

Picking the project up? Start with [CLAUDE.md](CLAUDE.md), then
[docs/DESIGN.md](docs/DESIGN.md) (design rules and decisions) and
[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) (code map, gotchas, builds,
releases).

## Credits

See [CREDITS.md](CREDITS.md). Music from OpenGameArt.org (CC0 and CC-BY 4.0),
fonts under the SIL Open Font License, made with the Godot Engine (MIT).
