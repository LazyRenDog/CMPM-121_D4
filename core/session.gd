## One run at the game: the board and the dragon on it, from the first tick until the
## run ends. Rules that involve more than the dragon (food, score, what the dragon can
## run into) belong here, so Dragon stays about movement and app/ only draws.
class_name Session
extends RefCounted

signal run_started
signal ate(cell: Vector2i)
signal crashed(final_score: int)
signal hazard_hit
signal level_changed(new_level: int)

## How many body cells the dragon gains per gem, unless a test asks for another amount.
const GROWTH_PER_GEM := 1
const GEM_COUNT := 2
## Means "no gem on the board" (only when there is no free cell left).
const NO_GEM := Vector2i(-1, -1)
## Gems to eat before moving to the next level.
const GEMS_PER_LEVEL := 10
## A spike orb appears each time this many gems have been eaten in a level.
const HAZARD_EVERY_GEMS := 1
## How many ticks a spike orb stays before it vanishes.
const HAZARD_TICKS := 300
## Orbs never appear closer than this to the head (counted in steps).
const HAZARD_SAFE_DISTANCE := 4
## Orbs prefer cells within this many steps of the head, so they matter.
const HAZARD_NEAR_DISTANCE := 12
## Head and tail: the smallest the dragon can be. A hit at this size ends the run.
const MIN_LENGTH := 2

var board: Board
var dragon: Dragon
## The cell the gem sits on.
var gem: Vector2i = NO_GEM
var extra_gems: Array[Vector2i] = []
## Spike orbs: cell -> ticks left before it vanishes.
var hazards: Dictionary[Vector2i, int] = {}
## Gems eaten this run.
var score: int = 0
var game_over: bool = false
var growth_per_gem: int
## False until the first arrow key; the dragon waits so nobody crashes while loading.
var started: bool = false
var level: int = 1
var gems_this_level: int = 0
## True only on the tick a level was finished; the app reads it to play the transition.
var leveled_up: bool = false
## True only on the tick the dragon hit a spike orb; the app reads it to play an effect.
var hurt: bool = false
## True only on the tick a gem was eaten; the app reads it to play a sound.
var ate_gem: bool = false

var _grid_size: Vector2i
## Level maps as text, one per level (see Board.from_text). Empty means a plain border.
var _maps: Array[String] = []
## Seeded so tests get the same "random" placement every time.
var _rng := RandomNumberGenerator.new()
## Cells still to grow; one per tick, by keeping the cell the tail just left.
var _pending_growth := 0


## maps: the text of each level, in order. Past the last map, the last one repeats.
## With no maps the board is a plain border of size grid_size.
func _init(
	grid_size: Vector2i,
	rng_seed: int = 0,
	growth_amount: int = GROWTH_PER_GEM,
	maps: Array[String] = []
) -> void:
	_grid_size = grid_size
	_maps = maps
	growth_per_gem = growth_amount
	_rng.seed = rng_seed
	_load_level()


## Any arrow key starts the run, even one in the direction the dragon already faces
## (Dragon.turn ignores that one, but it still counts as "the player is ready").
func turn(direction: Vector2i) -> void:
	if game_over:
		return
	var was_started := started
	started = true
	dragon.turn(direction)
	if not was_started:
		run_started.emit()


## One step of the rules. Collisions and eating need the dragon and something else,
## which is why they go here rather than in Dragon.tick.
func tick() -> void:
	if game_over or not started:
		return
	leveled_up = false
	hurt = false
	ate_gem = false
	var old_tail: Vector2i = dragon.body[-1]
	dragon.tick()
	var head: Vector2i = dragon.body[0]

	# Hitting a wall ends the run.
	if board.is_solid(head):
		game_over = true
		crashed.emit(score)
		return
	# Biting the body ends the run. The tail has already moved on, so chasing it is safe.
	if dragon.body.slice(1).has(head):
		game_over = true
		crashed.emit(score)
		return
	# A spike orb costs length; at the smallest size it ends the run.
	if hazards.has(head):
		hazards.erase(head)
		if dragon.body.size() <= MIN_LENGTH:
			game_over = true
			crashed.emit(score)
			return
		_shrink(hazard_damage())
		hurt = true
		hazard_hit.emit()

	var collected := head == gem or extra_gems.has(head)

	if collected:
		score += 1
		gems_this_level += 1
		ate_gem = true
		_pending_growth += growth_per_gem

	if _pending_growth > 0:
		dragon.body.append(old_tail)
		_pending_growth -= 1

	if collected:
		if head == gem:
			gem = NO_GEM
			_spawn_gem()
		else:
			extra_gems.erase(head)

		_spawn_extra_gems()

		if gems_this_level % HAZARD_EVERY_GEMS == 0:
			_spawn_hazard()

		ate.emit(head)

	_age_hazards()
	if gems_this_level >= GEMS_PER_LEVEL:
		_next_level()


## Seconds per tick: about 15% faster each level, never faster than 0.05.
func tick_seconds() -> float:
	return maxf(0.05, 0.1 * pow(0.85, level - 1))


## Length lost per spike orb: 1 early on, 2 from level 3.
func hazard_damage() -> int:
	return 1 if level < 3 else 2


## A longer dragon faces more orbs at once: 1, plus 1 per 6 cells of length, up to 5.
func max_hazards() -> int:
	return clampi(5 + int(dragon.body.size() / 6.0), 5, 12)


## Every cell that is not solid, not part of the dragon, and not a spike orb.
func free_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(_grid_size.y):
		for x in range(_grid_size.x):
			var cell := Vector2i(x, y)
			if board.is_solid(cell) or dragon.body.has(cell) or hazards.has(cell):
				continue
			if cell == gem or extra_gems.has(cell):
				continue
			cells.append(cell)
	return cells


## The board for the current level: its map if there is one, else a plain border.
func _board_for_level() -> Board:
	if _maps.is_empty():
		return Board.bordered(_grid_size)
	return Board.from_text(_maps[mini(level, _maps.size()) - 1])


## Set up the current level: its board, a short dragon at the start, no orbs, a gem.
func _load_level() -> void:
	board = _board_for_level()
	_grid_size = board.size
	dragon = Dragon.new(_grid_size)
	hazards.clear()
	extra_gems.clear()
	gem = NO_GEM
	_pending_growth = 0
	_spawn_gem()
	_spawn_extra_gems()

	for i in range(5):
		_spawn_hazard()


## Next level: the next map, back to a short dragon waiting for a key, a little faster.
func _next_level() -> void:
	level += 1
	gems_this_level = 0
	leveled_up = true
	started = false
	_load_level()
	level_changed.emit(level)


## Put the gem on a random free cell.
func _spawn_gem() -> void:
	var cells := free_cells()
	if cells.is_empty():
		gem = NO_GEM
		return
	gem = cells[_rng.randi_range(0, cells.size() - 1)]


func _spawn_extra_gems() -> void:
	while extra_gems.size() < GEM_COUNT - 1:
		var cells := free_cells()
		if cells.is_empty():
			return
		var cell := cells[_rng.randi_range(0, cells.size() - 1)]
		extra_gems.append(cell)


## Place a spike orb where it is fair but in the way: away from the head, off its
## straight path, not touching the gem, and near the head when there is room.
func _spawn_hazard() -> void:
	if hazards.size() >= max_hazards():
		return
	var head: Vector2i = dragon.body[0]
	var path := {}
	var ahead := head
	for i in 8:
		ahead += dragon.heading
		path[ahead] = true

	var near: Array[Vector2i] = []
	var far: Array[Vector2i] = []

	for cell in free_cells():
		var distance := absi(cell.x - head.x) + absi(cell.y - head.y)
		var by_gem := absi(cell.x - gem.x) + absi(cell.y - gem.y) <= 1

		for extra in extra_gems:
			if absi(cell.x - extra.x) + absi(cell.y - extra.y) <= 1:
				by_gem = true

		if distance < HAZARD_SAFE_DISTANCE or path.has(cell) or by_gem:
			continue
		if distance <= HAZARD_NEAR_DISTANCE:
			near.append(cell)
		else:
			far.append(cell)

	var pool := near if not near.is_empty() else far
	if pool.is_empty():
		return
	hazards[pool[_rng.randi_range(0, pool.size() - 1)]] = HAZARD_TICKS


## Each orb loses a tick; orbs that run out vanish.
func _age_hazards() -> void:
	for cell in hazards.keys():
		hazards[cell] -= 1
		if hazards[cell] <= 0:
			hazards.erase(cell)


## Lose up to `amount` cells from the tail, never below MIN_LENGTH.
func _shrink(amount: int) -> void:
	_pending_growth = 0
	for i in amount:
		if dragon.body.size() > MIN_LENGTH:
			dragon.body.pop_back()
