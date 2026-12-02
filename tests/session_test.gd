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
	session.gem = Vector2i(6, 5)
	session.turn(Vector2i.RIGHT)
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


func test_wall_collision() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.gem = Vector2i(1, 1)
	session.turn(Vector2i.RIGHT)

	for i in 4:
		session.tick()

	assert_true(session.game_over)


func test_self_collision() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.dragon.body = [
		Vector2i(5, 5), Vector2i(4, 5), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6)
	]
	session.gem = Vector2i(1, 1)
	session.turn(Vector2i.DOWN)
	session.tick()
	assert_true(session.game_over)


func test_moving_into_leaving_tail_is_safe() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.dragon.body = [Vector2i(5, 5), Vector2i(4, 5), Vector2i(4, 6), Vector2i(5, 6)]
	session.gem = Vector2i(1, 1)
	session.turn(Vector2i.DOWN)
	session.tick()
	assert_true(not session.game_over)
	assert_eq(session.dragon.body[0], Vector2i(5, 6))
