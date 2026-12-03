extends "res://tests/test_case.gd"

# On a 10x10 board the dragon starts at (5, 5) heading right, body (5,5) (4,5) (3,5) (2,5).


func test_a_tick_moves_the_dragon_head() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.turn(Vector2i.RIGHT)
	session.tick()
	assert_eq(session.dragon.body[0], Vector2i(6, 5))


func test_the_dragon_starts_on_open_floor_inside_a_wall() -> void:
	var session := Session.new(Vector2i(10, 10))
	assert_true(session.board.is_solid(Vector2i(0, 0)))
	assert_true(not session.board.is_solid(session.dragon.body[0]))


# --- Step 1: gems, growth, score ---


## A started session on a 10x10 board whose gem sits right where the head goes next.
func _session_with_gem_ahead() -> Session:
	var session := Session.new(Vector2i(10, 10))
	session.turn(Vector2i.RIGHT)
	session.gem = session.dragon.body[0] + session.dragon.heading
	return session


func test_eating_grows_the_body() -> void:
	var session := _session_with_gem_ahead()
	var start_length := session.dragon.body.size()
	for i in Session.GROWTH_PER_GEM:
		session.tick()
	assert_eq(session.dragon.body.size(), start_length + Session.GROWTH_PER_GEM)


func test_score_counts_gems_eaten() -> void:
	var session := _session_with_gem_ahead()
	assert_eq(session.score, 0)
	session.tick()
	assert_eq(session.score, 1)


func test_gem_never_starts_on_the_body() -> void:
	for rng_seed in 100:
		var session := Session.new(Vector2i(10, 10), rng_seed)
		assert_true(not session.dragon.body.has(session.gem))
		assert_true(not session.board.is_solid(session.gem))


func test_new_gem_never_appears_on_the_body() -> void:
	var session := _session_with_gem_ahead()
	session.tick()  # eats, grows, places a new gem
	assert_true(not session.dragon.body.has(session.gem))


func test_same_seed_places_the_same_gem() -> void:
	var a := Session.new(Vector2i(10, 10), 7)
	var b := Session.new(Vector2i(10, 10), 7)
	assert_eq(a.gem, b.gem)


# --- Step 2: a game that starts and ends ---


func test_nothing_moves_until_first_input() -> void:
	var session := Session.new(Vector2i(10, 10), 1)
	var start_head := session.dragon.body[0]
	for i in 3:
		session.tick()
	assert_eq(session.dragon.body[0], start_head)
	assert_true(not session.started)
	session.turn(Vector2i.RIGHT)  # same direction it faces: still starts the run
	session.tick()
	assert_eq(session.dragon.body[0], start_head + Vector2i.RIGHT)


func test_hitting_a_wall_ends_the_run() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.turn(Vector2i.RIGHT)
	for i in 3:  # x = 6, 7, 8 are open floor
		session.tick()
	assert_true(not session.game_over)
	session.tick()  # x = 9 is the border wall
	assert_true(session.game_over)


func test_biting_the_body_ends_the_run() -> void:
	var session := Session.new(Vector2i(10, 10))
	# A hook shape: heading down, and turning left runs into the body.
	session.dragon.body.assign(
		[Vector2i(5, 5), Vector2i(5, 4), Vector2i(4, 4), Vector2i(4, 5), Vector2i(4, 6)]
	)
	session.dragon.heading = Vector2i.DOWN
	session.turn(Vector2i.LEFT)
	session.tick()
	assert_true(session.game_over)


func test_chasing_the_tail_into_the_cell_it_leaves_is_safe() -> void:
	var session := Session.new(Vector2i(10, 10))
	# A 2x2 loop: the head turns into the tail's cell just as the tail moves on.
	session.dragon.body.assign([Vector2i(5, 5), Vector2i(5, 4), Vector2i(4, 4), Vector2i(4, 5)])
	session.dragon.heading = Vector2i.DOWN
	session.turn(Vector2i.LEFT)
	session.tick()
	assert_true(not session.game_over)
	assert_eq(session.dragon.body[0], Vector2i(4, 5))


# --- Levels ---


## Feeds the dragon `count` gems in a row, each placed right in front of its head.
func _eat_gems(session: Session, count: int) -> void:
	for i in count:
		session.gem = session.dragon.body[0] + session.dragon.heading
		session.tick()


func test_enough_gems_moves_to_the_next_level() -> void:
	var session := Session.new(Vector2i(40, 40))  # big enough to go straight for 10 cells
	session.turn(Vector2i.RIGHT)
	_eat_gems(session, Session.GEMS_PER_LEVEL)
	assert_eq(session.level, 2)
	assert_eq(session.score, Session.GEMS_PER_LEVEL)
	assert_eq(session.gems_this_level, 0)


func test_a_new_level_resets_the_dragon_and_waits() -> void:
	var session := Session.new(Vector2i(40, 40))
	var start := session.dragon.body[0]
	session.turn(Vector2i.RIGHT)
	_eat_gems(session, Session.GEMS_PER_LEVEL)
	assert_eq(session.dragon.body[0], start)
	assert_true(not session.started)


func test_each_level_ticks_faster() -> void:
	var session := Session.new(Vector2i(40, 40))
	var first := session.tick_seconds()
	session.turn(Vector2i.RIGHT)
	_eat_gems(session, Session.GEMS_PER_LEVEL)
	assert_true(session.tick_seconds() < first)


# --- Spike orbs ---


func test_a_spike_orb_appears_after_enough_gems() -> void:
	var session := Session.new(Vector2i(40, 40))
	session.hazards.clear()
	session.turn(Vector2i.RIGHT)
	_eat_gems(session, Session.HAZARD_EVERY_GEMS)
	assert_eq(session.hazards.size(), 1)


func test_spike_orbs_spawn_away_from_the_head_and_off_the_body() -> void:
	for rng_seed in 20:
		var session := Session.new(Vector2i(40, 40), rng_seed)
		var head := session.dragon.body[0]
		assert_eq(session.hazards.size(), 5)

		for cell in session.hazards:
			var distance := absi(cell.x - head.x) + absi(cell.y - head.y)
			assert_true(distance >= Session.HAZARD_SAFE_DISTANCE)
			assert_true(not session.dragon.body.has(cell))
			assert_true(not session.board.is_solid(cell))
			assert_true(cell != session.gem)


func test_a_spike_orb_costs_one_length_early_on() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.gem = Vector2i(8, 8)  # out of the way
	session.turn(Vector2i.RIGHT)
	var start_length := session.dragon.body.size()
	session.hazards[Vector2i(6, 5)] = 50
	session.tick()
	assert_eq(session.dragon.body.size(), start_length - 1)
	assert_true(session.hurt)
	assert_true(not session.game_over)


func test_a_spike_orb_costs_two_lengths_later() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.level = 3
	session.gem = Vector2i(8, 8)
	session.turn(Vector2i.RIGHT)
	var start_length := session.dragon.body.size()
	session.hazards[Vector2i(6, 5)] = 50
	session.tick()
	assert_eq(session.dragon.body.size(), start_length - 2)


func test_a_spike_orb_at_the_smallest_size_ends_the_run() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.gem = Vector2i(8, 8)
	session.dragon.body.assign([Vector2i(5, 5), Vector2i(4, 5)])
	session.turn(Vector2i.RIGHT)
	session.hazards[Vector2i(6, 5)] = 50
	session.tick()
	assert_true(session.game_over)


func test_spike_orbs_vanish_after_a_while() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.hazards.clear()
	session.gem = Vector2i(8, 8)
	session.turn(Vector2i.RIGHT)
	session.hazards[Vector2i(2, 8)] = 2
	session.tick()
	session.tick()
	assert_true(session.hazards.is_empty())
