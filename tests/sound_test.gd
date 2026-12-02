extends "res://tests/test_case.gd"

# The core reports each event a sound plays for, and the generated sounds exist.

const SOUND_NAMES := ["start", "gem", "crash"]


func test_every_generated_sound_loads() -> void:
	for sound_name in SOUND_NAMES:
		var stream := load("res://sounds/%s.wav" % sound_name) as AudioStreamWAV
		assert_true(stream != null)
		if stream:
			assert_true(stream.get_length() > 0.0)


func test_the_core_reports_the_start() -> void:
	var session := Session.new(Vector2i(10, 10))
	assert_true(not session.started)
	session.turn(Vector2i.RIGHT)
	assert_true(session.started)


func test_the_core_reports_a_gem_for_one_tick_only() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.turn(Vector2i.RIGHT)
	session.gem = session.dragon.body[0] + session.dragon.heading
	session.tick()
	assert_true(session.ate_gem)
	session.tick()
	assert_true(not session.ate_gem)


func test_the_core_reports_a_crash() -> void:
	var session := Session.new(Vector2i(10, 10))
	session.turn(Vector2i.RIGHT)
	for i in 4:  # (6,5) (7,5) (8,5) are floor; (9,5) is the border wall
		session.tick()
	assert_true(session.game_over)
