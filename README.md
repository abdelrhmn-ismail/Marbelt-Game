<p align="center"><img src="assets/icon/icon_192.png" width="120" alt="Marbelt logo"></p>

<h1 align="center">Marbelt</h1>

<p align="center">A relaxing conveyor color-sorting puzzle for Android, made with Godot.<br>
Open the crates, send the marbles around the belt, and fill every tray with its color.</p>

<p align="center">
  <img src="docs/screenshots/menu.png" width="200" alt="Main menu">
  <img src="docs/screenshots/level_14.png" width="200" alt="Level 14">
  <img src="docs/screenshots/level_90.png" width="200" alt="Level 90 with mystery crates">
  <img src="docs/screenshots/level_complete.png" width="200" alt="Level complete">
</p>

Built with **Godot 4** (GDScript, mobile renderer).

All art, the logo and all sounds are original and made in this project: pieces are drawn in code (`_draw()`),
the logo is a hand-written SVG, and sound effects are synthesized at startup (`scripts/sfx.gd`).
There are no third-party images, fonts or audio files, so there's nothing with someone else's copyright.

## How to play
- Crates of mixed marbles sit in columns at the top. Only the **front** crate of each column can be tapped.
- Tapping a crate drops its marbles onto the **conveyor**, a loop with a limited number of slots (shown as `used / total`).
- Up to 3 **trays** at the bottom each ask for 3 marbles of one color. When a marble passes a tray's pickup marker
  and the color matches, it drops in (into the fullest open tray of that color). A full tray clears and the next
  tray from the queue takes its place.
- You can't open a crate if its marbles don't fit on the conveyor. The level is **lost** when nothing on the conveyor
  fits any tray and no crate can be opened (conveyor jammed).
- Obstacles: **locked crates** (open after N crates have been opened) and **mystery crates** (colors hidden until front).
- Booster: **+5 Slots** (1 per level, also offered as "Continue" when jammed).

## Levels
The game ships **500 pre-built levels** in `data/levels.json`. Past level 500, levels are generated on the fly
with the same difficulty curve.

How the pack is built (`scripts/level_generator.gd`):
- **Difficulty curve.** `CURVE` maps a level number to colors, trays, crate size, columns, locked/mystery chance and a
  **target difficulty**. Levels 1–12 are a tutorial (target 0); targets rise smoothly to about 0.77 at level 500.
- **Difficulty measure.** The fail rate of simulated players: a random player and a careless one (best move 70% of
  the time), averaged.
- **Solver.** An exact search over the abstract game (the belt is a multiset, since every marble passes every tray)
  proves each level solvable and finds the smallest conveyor that works. The real conveyor gets a little slack on top.
- **Building.** Each level is generated many times. Candidates closest to the target are re-measured with 1000
  simulated games, and the closest one is kept. Then the whole pack is sorted by measured difficulty and
  renumbered, so **no level is ever easier than the one before it**.

Rebuild the pack (about 50 minutes on 8 cores; runs 8 ranges in parallel, then merges):
```bash
GODOT=/path/to/godot tools/build_all.sh
```
Bump `PACK_VERSION` in `level_generator.gd` when the format or rules change.

## Tests
```bash
# Pack checks: solvable, minimal conveyor, difficulty re-measured with new seeds,
# never easier than the previous level, small steps, and 25-level block averages that keep rising.
godot --headless --path . -s tests/test_levels.gd

# Plays levels in the real game scene at 60 fps: a solver-guided player must win every level,
# and a random player must end in a clean win or a real jam (never stuck).
godot --headless --fixed-fps 60 --path . -s tests/test_realtime.gd -- 1 500

# Auto-plays one level with a window and saves screenshots (to $SHOT_DIR or user://)
godot --path . -s tests/screenshots.gd -- 12
```
Last full run: 500/500 levels passed both tests. The largest difficulty step between neighbouring levels was 0.059.

## Project layout
| Path | Purpose |
|---|---|
| `scenes/menu.tscn`, `scripts/menu.gd` | Title screen and settings (sound, vibration) |
| `scenes/game.tscn`, `scripts/game.gd` | Gameplay screen: top bar, booster, win/fail popups |
| `scripts/board.gd` | Level controller: crates, conveyor simulation, trays, win/jam detection |
| `scripts/belt.gd` | Conveyor path math (stadium loop) and drawing |
| `scripts/crate.gd`, `scripts/tray.gd`, `scripts/marble.gd` | Procedurally drawn pieces |
| `scripts/level_generator.gd` | Difficulty curve, level generator, solver, difficulty measure, pack loader |
| `scripts/game_data.gd` | Autoload: save data (`user://save.cfg`), settings, game title |
| `scripts/sfx.gd` | Autoload: synthesized sound effects (click, crate, marble drop, tray chime, win, jam) |
| `data/levels.json` | The 500-level pack |
| `icon.svg`, `assets/icon/` | Logo (SVG sources and the PNGs used for the Android launcher icon) |
| `tools/build_all.sh`, `tools/build_levels.gd` | Level pack builder |
| `tools/make_icons.gd` | Renders the logo SVGs to PNG: `godot --headless --path . -s tools/make_icons.gd` |
| `tools/build_apk.sh` | Debug APK into `build/` |
| `tools/export_release.sh` | Signed release AAB (Google Play) and APK into `build/` |
| `tests/` | Pack test, real-time play test, screenshot script |
| `docs/screenshots/` | Screenshots for this README |

## Run on desktop
```bash
godot --path .        # mouse = touch
```

## Android build
Uses **Godot 4.7** with its Android export templates, the Android SDK and JDK 17
(paths set once in **Editor Settings → Export → Android**). All output goes to `build/` (git-ignored).

| Command | Output | Use |
|---|---|---|
| `GODOT=/path/to/godot tools/build_apk.sh` | `build/marbelt.apk` | Quick test build (debug key) |
| `GODOT=/path/to/godot tools/export_release.sh` | `build/marbelt-release.aab` | **Upload to Google Play** |
| | `build/marbelt-release.apk` | Install on your phone (release key) |

Install on a phone: `adb install -r build/marbelt-release.apk`, or copy the file to the phone and open it.

**Release key.** `keys/marbelt-release.keystore` (alias `marbelt`) and its password `keys/marbelt-release.pass`
are git-ignored and excluded from the game. Back them up: without them the game can't be updated on Google Play.
Before every new Play upload, raise `version/code` (and `version/name`) in both presets in `export_presets.cfg`.

## Renaming the game
Change `GAME_TITLE` in `scripts/game_data.gd`, `config/name` in `project.godot`,
and `package/name` / `package/unique_name` in `export_presets.cfg`.
