## One run at the game: the board and the dragon on it, from the first tick until the
## run ends. Rules that involve more than the dragon (food, score, what the dragon can
## run into) belong here, so Dragon stays about movement and app/ only draws.
class_name Session
extends RefCounted

## How many body cells the dragon gains per gem, unless a test asks for another amount.
const GROWTH_PER_GEM := 1
## Means "no gem on the board" (only when there is no free cell left).
const NO_GEM := Vector2i(-1, -1)

var board: Board
var dragon: Dragon
## The cell the gem sits on.
var gem: Vector2i
## Gems eaten this run.
var score: int = 0
var game_over: bool = false
var growth_per_gem: int

var _grid_size: Vector2i
## Seeded so tests get the same "random" gem placement every time.
var _rng := RandomNumberGenerator.new()
## Cells still to grow; one per tick, by keeping the cell the tail just left.
var _pending_growth := 0


func _init(grid_size: Vector2i, rng_seed: int = 0, growth_amount: int = GROWTH_PER_GEM) -> void:
	_grid_size = grid_size
	growth_per_gem = growth_amount
	_rng.seed = rng_seed
	board = Board.bordered(grid_size)
	dragon = Dragon.new(grid_size)
	_spawn_gem()


## One step of the rules. Collisions and eating need the dragon and something else,
## which is why they go here rather than in Dragon.tick.
func tick() -> void:
	if game_over:
		return
	var old_tail: Vector2i = dragon.body[-1]
	dragon.tick()
	var head: Vector2i = dragon.body[0]

	# Hitting a wall ends the run.
	if board.is_solid(head):
		game_over = true
		return
	# Biting the body ends the run. The tail has already moved on, so chasing it is safe.
	if dragon.body.slice(1).has(head):
		game_over = true
		return

	if head == gem:
		score += 1
		_pending_growth += growth_per_gem
	if _pending_growth > 0:
		dragon.body.append(old_tail)  # keep the old tail: the body is one cell longer
		_pending_growth -= 1
	if head == gem:
		_spawn_gem()  # after growing, so the new gem avoids the new tail too


## Every cell that is not solid and not part of the dragon.
func free_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(_grid_size.y):
		for x in range(_grid_size.x):
			var cell := Vector2i(x, y)
			if not board.is_solid(cell) and not dragon.body.has(cell):
				cells.append(cell)
	return cells


## Put the gem on a random free cell.
func _spawn_gem() -> void:
	var cells := free_cells()
	if cells.is_empty():
		gem = NO_GEM
		return
	gem = cells[_rng.randi_range(0, cells.size() - 1)]
