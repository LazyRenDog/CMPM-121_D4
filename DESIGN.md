# Design

Fill this in as you go. Your partner, future teammates, and the review bot read it
to learn where your project is headed. Replace each _italic prompt_.

## Target

Our game is about a purple dragon collecting magical gems inside its own lair. Every time the dragon collects a gem, it grows by one body segment and gains one point. We want the game to have a cozy and relaxing atmosphere while still challenging the player to avoid walls and their own body.

The code uses 48×48 in app/main.gd

## Menu choices

Two items from two different groups (see the D4 guide's "The menu" tab).

| Item | Group | Done when (in your words) |
| --- | --- | --- |
| Levels in text files | Language | We have three playable levels loaded from text files. Tests confirm that each level loads correctly and has a clear starting position. Adding another level does not require changing the code. |
| Sound as code | Content | We generate three sound effects using a script. Sounds play when the dragon starts, collects a gem, and crashes through signals from the core. |

## Words we use

| core | the rules and game state; plain GDScript, no nodes, input, or drawing | `core/` |
| app | draws the game and passes keys to the Session; never decides rules | `app/` |
| board | the grid of tile kinds; answers whether a cell is solid | `Board` in `core/board.gd` |
| dragon | the moving body; `body[0]` is the head | `Dragon` in `core/dragon.gd` |
| kit | the 3D pieces and how they join | `Kit` in `core/kit.gd` |
| gem | what the dragon eats (our word for "food"); each one grows the body by one cell and adds one to the score | `Session.gem`, `GROWTH_PER_GEM`; model `gem` in `ITEMS` in `tools/build_art.py` |
| score | gems eaten this run | `Session.score`, shown by `score_label` in `app/main.gd` |
| seeded RNG | a random generator started from a fixed number, so tests get the same gem spots every time | `Session.rng` |
| free cell | a cell that isn't solid and isn't part of the dragon; gems only spawn here | `Session.free_cells()` |
| HUD | on-screen text that doesn't move with the camera | `_build_hud()` in `app/main.gd` |
| game over | The state reached after a collision | Session.game_over |
| tick | One step of the game rules | Session.tick() |

## Where things live

The rules live in `core/`: `Session` owns the `Board` and the `Dragon` and runs each
tick, so eating, growing, and scoring happen in `Session.tick()`. Drawing happens in
`app/main.gd`: it keeps the clock, sends arrow keys to `session.dragon.turn()`, calls
`session.tick()`, then reads the session's state (`dragon.body`, `gem`, `score`) and
redraws. Events reach the screen by polling: the app reads the Session after every
tick, and the Session never calls the app.

## Adding a tile kind

1. Add the new tile name to TILES in core/board.gd.
2. Decide whether the tile is solid or not.
3. Create a builder function in tools/build_art.py.
4. Register the builder in the TILES dictionary.
5. Run deno task art to generate the updated models.
6. Run deno task kit to inspect the new model.
7. Run deno task ci to check for errors.

## Patterns, and what they bought us

- Command: The dragon stores turns in a queue and applies them
  one at a time. This prevents problems when players press
  multiple keys quickly.

- Flyweight: Dragon segments share the same meshes instead of
  creating separate models for every segment.

- Type Object: Tile properties are stored in a dictionary.
  This makes adding new tile types easier.

- Single Responsibility: We separated the game rules from the
  visuals so we can change the gameplay without changing how
  everything is displayed.

- Open/Closed Principle: New tile types can be added without
  rewriting the existing collision rules.

## One idea we carried over

_Pick one idea you used earlier this quarter in TypeScript (for example a Command queue,
a core kept apart from the framework, data-driven content, or a boundary gate) and
describe its transfer at three levels:_

- _**The problem:** When game rules and graphics are mixed together, testing and debugging become more difficult._
- _**The practice:** We keep the game rules separate from the code that displays the game, just like in our TypeScript projects._
- _**The mechanism:** In Godot, we use RefCounted classes for the core rules and Node3D for the visual side. This lets us test the rules without opening the game window_

## Sources we relied on

Claims about how Godot or Blender behaves, checked against the documentation for the
versions we run (Godot 4.7, Blender 5.2). Add a row when a decision depends on one.

| Claim | Source (link) | How we checked it |
| --- | --- | --- |
| glTF supports emissive materials, including emission strength through an extension. | [Blender 5.2 glTF Manual](https://docs.blender.org/manual/en/5.2 addons/scene_gltf2.html#emissive) | We ran deno task art and deno task kit and saw the dragon's glowing cyan eyes in Godot. |


## Levels in Text Files

Our game uses text files to create different levels.
Each level is a 48 x 48 grid.

- `.` represents a floor.
- `#` represents a wall.

The Level class in core/level.gd reads the text files
and converts them into a Board.

The Session uses the loaded board for the game rules,
while main.gd displays the board.

Players can press N to switch between levels and
Enter to restart the current level after a crash.

New levels can be added to the levels folder without
changing the game code.

The tests in tests/level_test.gd check that every
level loads and that the dragon starts on open floor.