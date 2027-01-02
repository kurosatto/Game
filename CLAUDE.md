# Guide for coding agents

Read this first. It is written so that someone (or an agent) picking the
project up cold, without any earlier chat history, can keep it going the way
its owner wants.

**Evo Roguelike: Primordial Genesis** is a twin-stick roguelike made in
**Godot 4.7.1** (GDScript). You start as an ancient cell in the Ediacaran sea
and evolve through real, living lineages, floor by floor, up to the
Carboniferous and Permian. It ships to the web (GitHub Pages), Android (APK,
soon Google Play) and Windows.

## Read next

- [docs/DESIGN.md](docs/DESIGN.md): the design rules and the owner's decisions,
  including what was tried and rejected. **Check it before adding or changing a
  feature.** Most "obvious" ideas (dash, random upgrades, walls, cute art, glow
  effects) were already tried and removed.
- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md): where the code lives, engine
  gotchas, how to run the tests, how builds and releases work, and what lives
  outside the repo (signing keys, secrets).
- [README.md](README.md): players' view, downloads, controls.
- [docs/ANDROID_SETUP.md](docs/ANDROID_SETUP.md): setting up a Windows PC to
  deploy to an Android phone.

## Working rules

- Keep **Godot 4.7.1**. The CI workflows and export templates are pinned to it.
  Don't upgrade the engine without being asked.
- Play on a phone first. The game must work with two touch sticks, on a phone
  screen, on the **Compatibility renderer** (mobile and web), and at 60 fps.
  It must also work with an Xbox-style pad and with keyboard and mouse.
- Biology must be right. Every animal is a real species or genus, with its real
  era, behaviour and trace fossil. Playable forms must belong to lineages that
  are still alive today. Look facts up rather than guessing.
- Show, don't tell. Prefer pictures, icons and motion over text. Long facts go
  in the pause screen's field journal or the codex, not in banners over play.
- New code-drawn art draws through an `InkBatch` pen (see DEVELOPMENT.md), has
  no drop shadow and no glow, and must read well through the sepia ink filter.
- Tune difficulty only in `data/Difficulty.gd`.
- Add a headless test in `tools/` for new behaviour (`tools/<thing>test.gd`,
  exit code 1 on failure) and run the ones near your change. CI runs the quick
  set (`tools/run_quick_tests.sh`).
- Every `.gd` file has a `.gd.uid` file beside it. Commit both.
- Builds and releases run from `main` (see DEVELOPMENT.md). A push to `main`
  rebuilds the web version, the APK and the Windows exe that players download.
- Never commit signing keys, keystores or passwords. They live in GitHub
  secrets and in the owner's private backup (see DEVELOPMENT.md).
- Don't put personal details (names, emails, local paths, device details) in
  the repo. It is public.
