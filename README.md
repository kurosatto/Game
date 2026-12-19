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
| Android | [EvoRoguelike.apk](https://github.com/kurosatto/Game/releases/latest/download/EvoRoguelike.apk) |
| Windows | [EvoRoguelike.exe](https://github.com/kurosatto/Game/releases/latest/download/EvoRoguelike.exe) |

The `android-latest` and `windows-latest` releases are rebuilt on every push to
`main`; numbered releases (`v1.0.0`, ...) are the stable versions.

## Controls

| | Keyboard and mouse | Gamepad | Touch |
|---|---|---|---|
| Move | WASD / arrows | left stick / d-pad | left stick |
| Attack | mouse, or I J K L | right stick | right stick |
| Dash or escape move | Shift / Space | RT / RB / A | DASH |
| Zap | E / Q / middle mouse | LT / LB / X | ZAP |
| Body screen | G | Y | BODY |
| Pause | Esc | Start / View | back button |

## Building

Open the project in Godot 4.7.1 and export with the presets in
`export_presets.cfg` (Android, Web, Windows Desktop). The GitHub workflows in
`.github/workflows/` do the same on every push to `main`. Headless tests live
in `tools/` and run with
`godot --headless --path . -s res://tools/<name>.gd`.

## Credits

See [CREDITS.md](CREDITS.md). Music from OpenGameArt.org (CC0 and CC-BY 4.0),
fonts under the SIL Open Font License, made with the Godot Engine (MIT).
