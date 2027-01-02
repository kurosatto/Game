# Developer notes

How the project is put together, the traps that already cost time, and how to
build, test and release. Design rules are in [DESIGN.md](DESIGN.md).

## Where things live

| Path | What |
|---|---|
| `Main.gd` / `Main.tscn` | The run: floors, room transitions, camera, banking elements, saving progress |
| `LevelGenerator.gd`, `RoomLayouts.gd` | Floor maps and the designed room layouts |
| `Room.gd` | One room: spawning, basins, doors, covers, special-room features |
| `Player.gd` | Player movement, attacks, health, senses, grown parts |
| `PlayerBody.gd` | Draws and animates every playable form in code |
| `Enemy.gd` | Every era animal: moods, behaviours, food web, attacks |
| `bosses/` | Code-drawn bosses (`BossBase.gd` is the shared base) |
| `rooms/` | Special-room features and room layers (molts, fires, tracks...) |
| `HUD.gd` | HUD, evolution cards, pause screen, journal, era page, BODY screen |
| `MainMenu.gd`, `LineageGrow.gd`, `CodexTree.gd` | Main menu, GROW page, codex tree |
| `data/` | All tables: `Lineages` (playable tree, weapons), `Fauna` (era animals), `FoodWeb`, `Behaviours`, `SpecialRooms`, `Worlds`, `Difficulty`, `Progress` (save, challenges), `Unlocks`, `Items`, `Biominerals`, `ArtStyles`, `UIStyle`, `MusicCredits`, `Endgame` |
| `InkFilter.gd`, `VisionFog.gd` | Full-screen art-style shader and the sight fog |
| `InkBatch.gd`, `HitPen.gd`, `ArtShape.gd`, `Shading.gd` | Drawing helpers, see below |
| `SoundManager.gd`, `SettingsManager.gd`, `PadInput.gd` | Autoloads |
| `generate_*.py`, `tools/*.py` | Scripts that made the art, sounds, icons and music loops |
| `tools/*.gd` | Headless tests and screenshot tools |
| `docs/` | Docs, privacy page, release notes (`docs/.gdignore` keeps it out of builds) |

Saves go to `user://` (`settings.cfg`, the codex and progress files).

## Drawing

- Creatures, bosses and many room features are drawn in code every frame.
  Draw calls were the main cause of lag, so **draw new art through an
  `InkBatch` pen**: `pen.begin(self)`, then `pen.draw_circle(...)` and the
  other `draw_*` calls, then `pen.flush()`. Flush before native text or
  texture draws to keep the order.
- Hits match the drawings. `HitPen` records what a boss draws and uses it as
  the hitbox; `ArtShape.gd` does the same for hits on the player. Hairline
  feelers and flagella don't count. If you add a fast path to `InkBatch`,
  override it in `HitPen` too, or hits go missing.
- In `PlayerBody.gd`, outlined parts drawn by a new helper must be recorded in
  `_sil_ops`, or they lose their paper rim. Bodies redraw at most about 60
  times a second.
- Everything is seen through `InkFilter.gd`. Bold value contrast and clear
  silhouettes matter more than colour. New UI code should use the `UI.*`
  palette from `data/UIStyle.gd`, never hard-coded colours, because each art
  style has its own palette.

## Engine gotchas

- **Prefer `preload("res://X.gd")` over relying on `class_name`** in shared
  helpers. A stale global class cache once stopped every boss from spawning
  after a pull, so the doors never opened.
- **Never use `FileAccess.file_exists()` on imported assets** (sounds,
  textures). Exported builds contain only the imported copies, so every sound
  was silent in all exported builds while the editor was fine. Use
  `ResourceLoader.exists()`. Test audio against an export
  (`tools/export_sound_check.gd`).
- **Never add audio buses at runtime.** It breaks Godot's web audio. Buses live
  in `default_bus_layout.tres`.
- The web build has no system fonts. Symbols and emoji come from the subsets in
  `assets/ui/SymbolsFallback.ttf` and `EmojiFallback.ttf`; a new symbol in UI
  text must be added to them.
- On the web, `OS.has_feature("mobile")` is false even on phones. Touch UI keys
  off `DisplayServer.is_touchscreen_available()`.
- Physics interpolation is on. Move things in `_physics_process`; after
  teleporting a node call `reset_physics_interpolation()`; use
  `player.drawn_position()` for anything drawn at the player.
- `Player.is_dashing` is always false now, but `PlayerBody` still reads it.

## Running Godot headless

```sh
curl -sSL -o g.zip https://github.com/godotengine/godot/releases/download/4.7.1-stable/Godot_v4.7.1-stable_linux.x86_64.zip
unzip g.zip && mv Godot_v4.7.1-stable_linux.x86_64 godot
./godot --headless --path . --import     # once per fresh clone (~1-2 min)
git checkout -- .                        # drop reimport noise in .import files
./godot --headless --path . -s res://tools/<name>.gd
```

Without the import step, tests fail on fonts or hang.

For screenshots and anything that needs a real renderer:

```sh
SHOT_DIR=shots xvfb-run -a -s "-screen 0 1920x1080x24" \
  ./godot --path . --rendering-driver opengl3 -s res://tools/screenshots.gd
```

## Tests

- `tools/run_quick_tests.sh` runs the quick tests (each under a few minutes)
  and is what CI runs on every push and pull request (`.github/workflows/tests.yml`).
  Set `GODOT=/path/to/godot`.
- A test prints `FAIL` lines and exits with code 1 on failure.
- Slow or special tests, run by hand when you touch their area:
  - `playtest` plays whole runs (6-10 min). It prints room details if it gets stuck.
  - `cleartest`, `gaptest` (over 3 min), `fairhits`, `hitboxcover`,
    `specialtest` (20+ min).
  - 1-4 min each: `enemytest`, `extrastest`, `bosspartstest`, `bosstest`,
    `moodtest`, `doortest`; `foodwebtest` takes over 4 min.
  - `finaletest`, `lairtest` need `ENDGAME=1`.
  - `codextest`, `padtest` need xvfb (not `--headless`).
  - `perftest`, `drawcount`, `drawhogs` measure frame time and draw calls
    (run under xvfb with `opengl3`).
- Known flaky ones: `migrationtest`, `eggcasetest`, `shoaltest`, and the
  Charnia check in `fairhits`. Re-run alone before chasing a failure; running
  several Godot tests in parallel makes timing tests flaky.
- Test scripts can't `preload` scripts that use the `SoundManager` autoload.
  Use `load()`.
- Tests that empty a fight room must set `room.room_data.waves_left = 0`
  first, or a second wave arrives.
- Tool runs open every lineage unless `Progress.test_locks = true`.
  `lineagetest` backs up the real save.

## Builds and releases

All builds run in GitHub Actions on every push to `main`:

| Workflow | Output |
|---|---|
| `web.yml` | GitHub Pages: https://kurosatto.github.io/Game/ (installable web app) |
| `android.yml` | `EvoRoguelike.apk` on the `android-latest` release; with the signing secrets set, also `EvoRoguelike.aab` for Google Play as the run artifact `EvoRoguelike-google-play-aab` (Gradle build, 90 days) |
| `windows.yml` | `EvoRoguelike.exe` on the `windows-latest` release |
| `release.yml` | Copies those onto the versioned release `v<config/version>` |
| `tests.yml` | Quick tests |

**To ship a new version:** raise `config/version` in `project.godot` and the
version in `export_presets.cfg`, add `docs/release-notes/v<version>.md`, and
push to `main`.

Android package name: `com.mesta.evoroguelike`. The version code is the
workflow run number, so each build installs as an update.

**Google Play:** store texts, form answers, pictures and launch steps are in
`docs/google-play/` (start with `LAUNCH_STEPS.md`). The upload key is made by
`tools/android/make_upload_key.bat`; the AAB is only built when its secrets
are set, so the cached fallback key never becomes the Play key. Privacy
policy: `docs/privacy.html`, served at
https://kurosatto.github.io/Game/privacy.html by `web.yml`. Store pictures:
`tools/storeshots.gd`, `tools/_clean_*shots.gd`, `tools/make_play_graphics.py`.

## What lives outside the repo

These can't be recovered from GitHub, so keep them backed up privately:

- **Android signing keys.** `android.yml` signs with the keystore in the repo
  secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_ALIAS` and
  `ANDROID_KEYSTORE_PASSWORD`. If those aren't set, it falls back to a key kept
  in the Actions cache, which expires after 7 days without a build (players
  then have to reinstall once). GitHub secrets can't be read back, so the
  owner's private copy of the keystore and its password is the only one. For
  Google Play, losing the upload key means asking Google support to reset it.
- **Accounts:** the GitHub repo settings (Pages source = GitHub Actions),
  the Google Play Console account.
- **Local work:** anything not pushed from the owner's own checkout. The
  branch `backup/local-2026-11-26` keeps one unmerged local edit (a redrawn
  `assets/enemy_gusha.png`).
- Design mock-ups, screenshots and music previews made during development are
  not in the repo. The decisions made from them are in DESIGN.md.
