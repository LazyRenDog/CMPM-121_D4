extends "res://tests/test_case.gd"

## A tiny 7x5 map: a border, plus one wall in the middle at (3, 2).
const SMALL_MAP := """
#######
#.....#
#..#..#
#.....#
#######
"""
## Same size, no middle wall.
const OPEN_MAP := """
#######
#.....#
#.....#
#.....#
#######
"""


func test_text_becomes_walls_and_floor() -> void:
	var board := Board.from_text(SMALL_MAP)
	assert_eq(board.size, Vector2i(7, 5))
	assert_true(board.is_solid(Vector2i(0, 0)))
	assert_true(board.is_solid(Vector2i(3, 2)))
	assert_true(not board.is_solid(Vector2i(1, 1)))


func test_a_session_uses_the_loaded_board() -> void:
	var maps: Array[String] = [SMALL_MAP]
	var session := Session.new(Vector2i(48, 48), 0, Session.GROWTH_PER_GEM, maps)
	assert_eq(session.board.size, Vector2i(7, 5))
	assert_true(session.board.is_solid(Vector2i(3, 2)))  # a plain border would be floor here


func test_the_next_level_loads_the_next_map() -> void:
	var maps: Array[String] = [OPEN_MAP, _long_corridor()]
	var session := Session.new(Vector2i(48, 48), 0, Session.GROWTH_PER_GEM, maps)
	session._next_level()
	assert_eq(session.level, 2)
	assert_eq(session.board.size, Vector2i(40, 5))


func test_past_the_last_map_the_last_one_repeats() -> void:
	var maps: Array[String] = [OPEN_MAP, SMALL_MAP]
	var session := Session.new(Vector2i(48, 48), 0, Session.GROWTH_PER_GEM, maps)
	session._next_level()
	session._next_level()
	assert_eq(session.level, 3)
	assert_true(session.board.is_solid(Vector2i(3, 2)))


## Every real level file is 48x48 and leaves the dragon's start and first steps open.
func test_every_level_file_is_fair_at_the_start() -> void:
	var index := 1
	while FileAccess.file_exists("res://levels/level%d.txt" % index):
		var text := FileAccess.get_file_as_string("res://levels/level%d.txt" % index)
		var board := Board.from_text(text)
		assert_eq(board.size, Vector2i(48, 48))
		var dragon := Dragon.new(board.size)
		for cell in dragon.body:
			assert_true(not board.is_solid(cell))
		for step in range(1, 6):
			assert_true(not board.is_solid(dragon.body[0] + dragon.heading * step))
		index += 1
	assert_true(index > 1)  # at least one level file was found


## A 40-wide open strip, so a level change is easy to tell apart from OPEN_MAP.
func _long_corridor() -> String:
	var wall := "#".repeat(40)
	var middle := "#" + ".".repeat(38) + "#"
	return "\n".join([wall, middle, middle, middle, wall])
