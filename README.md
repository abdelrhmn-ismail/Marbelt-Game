<p align="center"><img src="assets/icon/icon_192.png" width="120" alt="Marbelt logo"></p>

<h1 align="center">Marbelt</h1>

<p align="center">A relaxing conveyor color-sorting puzzle for Android, made with Godot.<br>
Open the crates, send the marbles around the belt, and fill every tray with its color.</p>

<p align="center">
  <img src="docs/store/screenshots/1_tutorial.png" width="200" alt="Level 1 with the tutorial hand">
  <img src="docs/store/screenshots/2_level_40.png" width="200" alt="Level 40">
  <img src="docs/store/screenshots/3_level_150.png" width="200" alt="Level 150 with a mystery crate">
  <img src="docs/store/screenshots/4_three_stars.png" width="200" alt="Level complete with 3 stars">
</p>

Built with **Godot 4** (GDScript, mobile renderer).

All art, the logo, the music and all sounds are original and made in this project: pieces are drawn in code
(`_draw()`), the logo is a hand-written SVG, sound effects are synthesized at startup (`scripts/sfx.gd`) and the
music is composed and synthesized by `tools/make_music.gd`.
There are no third-party images, fonts or audio files, so there's nothing with someone else's copyright.

## How to play
- Crates of mixed marbles sit in columns at the top. Only the **front** crate of each column can be tapped.
- Tapping a crate drops its marbles onto the **conveyor**, a loop with a limited number of slots (shown as `used / total`).
- Up to 3 **trays** at the bottom each ask for 3 marbles of one color. When a marble passes a tray's pickup marker
  and the color matches, it drops in (into the fullest open tray of that color). A full tray clears and the next
  tray from the queue takes its place.
- You can't open a crate if its marbles don't fit on the conveyor. The level is **lost** when nothing on the conveyor
  fits any tray and no crate can be opened (conveyor jammed).
- Obstacles (each one is explained with a short popup the first time it appears):
  - **Locked crates** open after N crates have been opened.
  - **Mystery crates** hide their colors until they reach the front.
  - **Frozen crates** (from level 92) thaw after N trays are completed (the number on the ice).
  - **Linked crates** (from level 131) are chained to the crate beside them: both must be at the front,
    they open together, and the conveyor needs room for both.
- **Daily challenge:** one extra level per day from the menu, a bit harder than your current level. It is the
  same all day (fixed by the date and your level at the first open). The first win of the day pays
  40 + 10 per streak day (up to 7); playing on consecutive days builds a **streak**.
- **Coins and boosters:** a win pays 10 + 5 per star coins. Boosters can be owned or bought with coins:
  **+5 Slots** (60, plus 1 free per level; also offered as "Continue" when jammed), **Magnet** (90: picks the
  color with the most marbles on the conveyor and completes one tray of it, from the conveyor first, then
  from the crates) and **Reveal** (40: shows every mystery crate). New players start with 50 coins,
  1 Magnet and 1 Reveal. Any booster limits the level to 1 star.
- **Areas:** every 25 levels the background changes (Ocean, Forest, Sunset, Night Sky, Candy, Desert,
  Glacier, Volcano, then it repeats), with a "New area" banner.
- **Music:** a calm original loop (`assets/audio/music.wav`, made by `tools/make_music.gd`), on/off in the menu.
- **Stars:** 3 stars if the conveyor never held more than its limit (shown as "★ max N" in the middle of the
  conveyor), 2 stars for a win without boosters, 1 star after using +5 Slots or Continue. The limit is the
  solver's minimum conveyor plus half of the spare slots, so 3 stars are always reachable (the real-time test
  proves it for every level). Best stars per level are saved; the menu shows the total.
- **Color symbols:** every color has its own symbol (heart, triangle, star, square, ring, diamond, plus, dot,
  cross, hexagon, down triangle, bars) on marbles and trays, so similar colors are easy to tell apart and the
  game is playable with color blindness. Can be turned off in the menu.
- **Tutorial:** on levels 1–3 a hand shows which crate to tap next, with a tip for each level.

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
  simulated games, and the closest one is kept. Because "closest to the target" favours lucky measurements,
  the kept level is then measured again with 2000 fresh games, and that unbiased value is stored. Then the
  whole pack is sorted by measured difficulty and renumbered, so **no level is ever easier than the one
  before it**. `build_levels.gd -- resort` re-measures and re-sorts an existing pack without rebuilding it.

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

# Plays levels in the real game scene at 60 fps: a patient solver-guided player must win every
# level with 3 stars (conveyor peak within min_slots), and a random player must end in a clean
# win or a real jam (never stuck), with the right stars (1 after Continue, else 2 or 3).
godot --headless --fixed-fps 60 --path . -s tests/test_realtime.gd -- 1 500

# Boosters in the real game: random play firing Magnet / Reveal / Continue; colors must stay
# balanced, every level must end cleanly, buying without coins must change nothing.
godot --headless --fixed-fps 60 --path . -s tests/test_boosters.gd -- 1 500 5

# Daily challenge: streak and reward rules, 300 generated dailies (valid, solvable, deterministic),
# and real play in daily mode (first win pays, a second win the same day pays nothing).
godot --headless --fixed-fps 60 --path . -s tests/test_daily.gd

# Auto-plays one level with a window and saves screenshots (to $SHOT_DIR or user://)
godot --path . -s tests/screenshots.gd -- 12
```
Tests and tools use their own save file (`user://test_save.cfg`), never the player's.
Last full run: 500/500 levels passed the pack and real-time tests (3 stars reached on every level), 100/100 levels the booster test, and 300/300 generated dailies the daily test. The largest difficulty step between neighbouring levels (after the tutorial) was 0.024. The pack has 498 frozen crates (first at level 92) and 378 linked crates (first at level 131).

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
| `scripts/sfx.gd` | Autoload: synthesized sound effects (click, crate, marble drop, tray chime, win, jam) and the music player |
| `scripts/star_row.gd`, `scripts/tutorial_hand.gd` | Star rating row and the tutorial pointing hand |
| `data/levels.json` | The 500-level pack |
| `icon.svg`, `assets/icon/` | Logo (SVG sources and the PNGs used for the Android launcher icon) |
| `tools/build_all.sh`, `tools/build_levels.gd` | Level pack builder |
| `tools/make_icons.gd` | Renders the logo SVGs to PNG: `godot --headless --path . -s tools/make_icons.gd` |
| `tools/make_store_art.gd`, `tools/store_art.gd` | Google Play feature graphic (1024×500) |
| `tools/make_music.gd` | Composes the background music loop: `godot --headless --path . -s tools/make_music.gd` |
| `tools/make_store_shots.gd` | Google Play phone screenshots (1080×1920), played in an off-screen viewport |
| `tools/build_apk.sh` | Debug APK into `build/` |
| `tools/export_release.sh` | Signed release AAB (Google Play) and APK into `build/` |
| `tests/` | Pack test, real-time play test, booster test, daily challenge test, screenshot script |
| `docs/store/` | Google Play listing: texts (EN/AR), feature graphic, screenshots, content answers |
| `PRIVACY.md` | Privacy policy (the URL for Google Play) |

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
