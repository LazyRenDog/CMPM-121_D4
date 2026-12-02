# Design

Fill this in as you go. Your partner, future teammates, and the review bot read it
to learn where your project is headed. Replace each _italic prompt_.

## Target

A dragon that gems in its own lair, each gems it eats grows in size. Playing this should give off the feeling of cozyness and relaxation.

The code uses 48×48 in app/main.gd

## Menu choices

Two items from two different groups (see the D4 guide's "The menu" tab).

| Item | Group | Done when (in your words) |
| --- | --- | --- |
| _item_ | _group_ | _what you will be able to show_ |
| _item_ | _group_ | _what you will be able to show_ |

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

## Where things live

The rules live in `core/`: `Session` owns the `Board` and the `Dragon` and runs each
tick, so eating, growing, and scoring happen in `Session.tick()`. Drawing happens in
`app/main.gd`: it keeps the clock, sends arrow keys to `session.dragon.turn()`, calls
`session.tick()`, then reads the session's state (`dragon.body`, `gem`, `score`) and
redraws. Events reach the screen by polling: the app reads the Session after every
tick, and the Session never calls the app.

## Adding a tile kind

_The steps a teammate would follow, naming your actual files._

## Patterns, and what they bought us

_Each pattern you used on purpose, where it is, and what it made easier (or harder).
Where a SOLID principle explains why it helped (for example, open/closed: a new tile
kind or powerup is added, not edited in), say which one._

## One idea we carried over

_Pick one idea you used earlier this quarter in TypeScript (for example a Command queue,
a core kept apart from the framework, data-driven content, or a boundary gate) and
describe its transfer at three levels:_

- _**The problem:** what goes wrong without it, in any engine or language._
- _**The practice:** what we do about it, the same here as in our TypeScript Demos._
- _**The mechanism:** how Godot, GDScript, or Blender does it, and what changed from
  TypeScript (what got easier, what got harder, what we had to give up)._

## Sources we relied on

Claims about how Godot or Blender behaves, checked against the documentation for the
versions we run (Godot 4.7, Blender 5.2). Add a row when a decision depends on one.

| Claim | Source (link) | How we checked it |
| --- | --- | --- |
| _what the tool does_ | _manual page or source file_ | _what we ran or looked at_ |
