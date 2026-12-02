extends "res://tests/test_case.gd"


func test_a_tick_moves_the_dragon_head() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.tick()
	assert_eq(session.dragon.body[0], Vector2i(6, 5))


func test_the_dragon_starts_on_open_floor_inside_a_wall() -> void:
	var session := Session.new(Vector2i(10, 10))
	assert_true(session.board.is_solid(Vector2i(0, 0)))
	assert_true(not session.board.is_solid(session.dragon.body[0]))


## A session on a 10x10 board whose gem sits right where the head goes next.
func _session_with_gem_ahead() -> Session:
	var size := Vector2i(10, 10)
	var preview := Session.new(size)  # same seed, so it moves exactly like the real one
	preview.tick()
	var session := Session.new(size)
	session.gem = preview.dragon.body[0]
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
