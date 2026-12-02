# Design

Fill this in as you go. Your partner, future teammates, and the review bot read it
to learn where your project is headed.

## Target

Our game is about a purple dragon collecting magical gems inside its own lair. Every
time the dragon collects a gem, it grows by one body segment and gains one point. We
want the game to have a cozy and relaxing atmosphere while still challenging the
player to avoid walls, spike orbs, and their own body.

Grid size: 48×48 (set by the level files in `levels/`).

## Menu choices

Two items from two different groups (see the D4 guide's "The menu" tab).

| Item | Group | Done when (in your words) |
| --- | --- | --- |
| Levels in text files | Language | We have three playable levels loaded from text files, and each level-up loads the next map. Tests confirm that text becomes the right board, that a session uses the loaded board, and that every level file has a clear starting position. Adding another level does not require changing the code. |
| Sound as code | Content | A script generates three sound effects (start, gem, crash) from code, with no recorded audio. They play when the core reports the dragon starting, collecting a gem, and crashing. |

## Words we use

Each word the project uses, what it means, and where it lives in code.

| Word | Meaning | In code |
| --- | --- | --- |
| cell | one square of the grid | `Vector2i` |
| session | one run at the game, from the first tick until it ends; owns the board and the dragon | `Session` in `core/session.gd` |
| tick | one step of the rules; the dragon moves one cell | `Session.tick()`, `Dragon.tick()` |
| tile kind | what a cell is made of, such as `floor` or `wall` | `Board.TILES`, `TILES` in `tools/build_art.py` |
| piece | one model in the kit: head, straight, turn, tail | `Kit.Piece`, `PIECES` in `tools/build_art.py` |
| core | the rules and game state; plain GDScript, no nodes, input, or drawing | `core/` |
| app | draws the game, reads files, and passes keys to the Session; never decides rules | `app/` |
| board | the grid of tile kinds; answers whether a cell is solid | `Board` in `core/board.gd` |
| dragon | the moving body; `body[0]` is the head | `Dragon` in `core/dragon.gd` |
| kit | the 3D pieces and how they join | `Kit` in `core/kit.gd` |
| gem | what the dragon eats (our word for "food"); each one grows the body by one cell and adds one to the score | `Session.gem`, `GROWTH_PER_GEM`; model `gem` in `ITEMS` in `tools/build_art.py` |
| score | gems eaten this run | `Session.score`, shown by `score_label` in `app/main.gd` |
| seeded RNG | a random generator started from a fixed number, so tests get the same placements every time | `Session._rng` |
| free cell | a cell that isn't solid, isn't part of the dragon, and has no spike orb; gems and orbs only spawn here | `Session.free_cells()` |
| HUD | on-screen text that doesn't move with the camera | `_build_hud()` in `app/main.gd` |
| game over | the state reached after a crash into a wall or the body, or a spike orb hit at the smallest size | `Session.game_over` |
| started | false until the first arrow key; the dragon waits so nobody crashes while the game loads | `Session.started`, `Session.turn()` |
| level | which stage of the run you are on; every 10 gems moves to the next one | `Session.level`, `GEMS_PER_LEVEL` |
| map | a level's layout as text: `#` wall, `.` floor | `levels/levelN.txt`, `Board.from_text()` |
| spike orb | a hazard that appears every 3 gems; a hit costs length, and at the smallest size it ends the run | `Session.hazards`, model `spikes` in `ITEMS` |
| event flag | a value true for only the tick something happened, so the app can play an effect or sound | `Session.ate_gem`, `hurt`, `leveled_up` |
| recipe | a function that builds one sound from math | `build_start()`, `build_gem()`, `build_crash()` in `tools/build_sound.py` |
| envelope | how a sound fades in and out over time | `attack` and `decay` in `tone()` |

## Where things live

The rules live in `core/`: `Session` owns the `Board` and the `Dragon` and runs each
tick, so eating, growing, scoring, crashing, spike orbs, and levels all happen in
`Session.tick()`. Drawing happens in `app/main.gd`: it reads the level files, keeps
the clock, sends arrow keys to `session.turn()`, calls `session.tick()`, then reads
the session's state (`dragon.body`, `gem`, `hazards`, `score`, `level`) and redraws.
Events reach the screen by polling: one-tick flags such as `ate_gem`, `hurt`, and
`leveled_up` tell the app when to play an effect, and the Session never calls the app.

## Adding a tile kind

1. Add the new tile name to `TILES` in `core/board.gd`, and decide whether it is solid.
2. Give it a character in `Board.SYMBOLS` so level files can use it.
3. Create a builder function in `tools/build_art.py` and register it in its `TILES`.
4. Run `deno task art` to generate the updated models.
5. Run `deno task kit` to inspect the new model.
6. Run `deno task ci` to check for errors.

## Patterns, and what they bought us

- **Command:** the dragon stores turns in a queue (`Dragon._turns`) and applies one
  per tick. This prevents problems when players press two keys quickly.
- **Observer:** `Session` emits custom signals (`run_started`, `ate`, `crashed`,
  `hazard_hit`, `level_changed`) without knowing who listens, letting `app/main.gd`
  trigger sounds, sparkles, screen flashes, camera shake, and stage rebuilds cleanly.
- **Flyweight:** dragon segments and tiles share the same meshes (`meshes` in
  `app/main.gd`, one MultiMesh per tile kind in `app/stage.gd`) instead of a separate
  model for every copy.
- **Type Object:** tile properties are data in `Board.TILES`, so adding a tile type
  is a new row, not new code.
- **Data-driven content:** levels are text files in `levels/`. Adding a level is
  adding a file, and `tests/level_test.gd` checks every file for a fair start.
- **Single Responsibility:** game rules are separate from the visuals and from file
  reading, so we can change the gameplay without changing how anything is displayed.
- **Open/Closed Principle:** new tile types and new levels are added without rewriting
  the collision rules.

## One idea we carried over

**A core kept apart from the framework.**

- **The problem:** when game rules and graphics are mixed together, testing and
  debugging become more difficult.
- **The practice:** we keep the game rules separate from the code that displays the
  game, just like in our TypeScript projects, and a boundary check in CI guards it.
- **The mechanism:** in Godot, the core rules are `RefCounted` classes and the visual
  side is a `Node3D`. This lets us test the rules without opening the game window.
  Even file reading stays in `app/`: the Session receives level text, so tests can
  hand it small maps directly. The cost is that we build scenes in code instead of
  using the editor's drag-and-drop.

## Levels in text files

Each level is a text file in `levels/` (`level1.txt`, `level2.txt`, `level3.txt`):
one line per row of a 48×48 grid, `#` for wall and `.` for floor.

- `app/main.gd` reads the files at startup and passes their text to `Session`.
- `Board.from_text()` in `core/board.gd` turns the text into tiles.
- Every 10 gems, the session moves to the next level and builds that level's board.
  After the last file, the last map repeats.
- The app sees `leveled_up`, rebuilds the stage, and fades in the new map.
- Enter restarts from level 1 after a crash.

New levels can be added to the `levels/` folder without changing the game code. The
tests in `tests/level_test.gd` check that text becomes the right board, that a
session uses the loaded board, that a level-up loads the next map, and that every
level file is 48×48 with the dragon's start and first steps open.

## Sound as code

All three sound effects are generated by `tools/build_sound.py`, the same way
`tools/build_art.py` generates the models: no recordings, only math. `deno task sound`
writes `sounds/start.wav`, `sounds/gem.wav`, and `sounds/crash.wav`.

- **How they are made:** each sound is a recipe built from small pieces: `tone()` (sine
  waves with a fade-in and fade-out), `sweep()` (a sliding pitch), and `noise()`
  (seeded, softened noise), combined with `mix()` and `delay()`. Python's built-in
  `wave` module saves them as 16-bit mono WAV, which Godot imports as `AudioStreamWAV`.
  The noise is seeded, so the same code always makes the same files.
- **The sounds:** `start` is a soft rising arpeggio (C, E, G, C) as the dragon wakes;
  `gem` is a two-note chime; `crash` is a falling thump with a short rumble. They are
  gentle on purpose, to keep the lair cozy.
- **When they play:** the core reports events and the app plays sounds. `Session.started`
  turning true plays `start`, the one-tick flag `Session.ate_gem` plays `gem`, and
  `Session.game_over` plays `crash` once. A spike orb hit (`Session.hurt`) reuses
  `crash` at a higher pitch. The core never touches audio, so the boundary check holds.
- **Adding a sound:** write a `build_<name>()` recipe, add it to `SOUNDS_TO_BUILD`, run
  `deno task sound`, and play it from `app/main.gd` with `_play("<name>")`.

The tests in `tests/sound_test.gd` check that each generated sound loads and that the
core reports the start, a gem (for one tick only), and a crash.

## Sources we relied on

Claims about how Godot or Blender behaves, checked against the documentation for the
versions we run (Godot 4.7, Blender 5.2). Add a row when a decision depends on one.

| Claim | Source (link) | How we checked it |
| --- | --- | --- |
| glTF supports emissive materials, including emission strength through an extension. | [Blender 5.2 glTF manual](https://docs.blender.org/manual/en/5.2/addons/import_export/scene_gltf2.html) | We ran `deno task art` and `deno task kit` and saw the dragon's glowing eyes and the green gem in Godot. |
| An export only includes files that are not Godot resources (like our `.txt` levels) if the export preset's include filter lists them. | [Godot: Exporting projects, Resource options](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html#resource-options) | Our export preset has `include_filter="levels/*"` in `export_presets.cfg`; we ran `deno task build` and `deno task preview` and played all three maps in the browser. |
