extends "res://tests/test_case.gd"

const Level = preload("res://core/level.gd")


func test_levels_load() -> void:
	var count := 0
	for file in DirAccess.get_files_at("res://levels"):
		if file.ends_with(".txt"):
			var board := Level.load_level("res://levels/" + file)
			assert_true(board != null)
			if board != null:
				assert_eq(board.size, Vector2i(48, 48))
			count += 1

	assert_true(count >= 3)


func test_starting_area_clear() -> void:
	for file in DirAccess.get_files_at("res://levels"):
		if file.ends_with(".txt"):
			var board := Level.load_level("res://levels/" + file)
			assert_true(board != null)
			if board != null:
				var dragon := Dragon.new(board.size)
				for cell in dragon.body:
					assert_true(not board.is_solid(cell))
