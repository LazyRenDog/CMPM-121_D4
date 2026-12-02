class_name Level
extends RefCounted

const LEGEND := {
	".": "floor",
	"#": "wall",
}


static func load_level(path: String) -> Board:
	var content := FileAccess.get_file_as_string(path).strip_edges()

	if content.is_empty():
		push_error("Level file is empty: " + path)
		return null

	var rows := content.split("\n")
	var board := Board.new()
	board.size = Vector2i(rows[0].strip_edges().length(), rows.size())

	for y in range(board.size.y):
		var row := rows[y].strip_edges()

		if row.length() != board.size.x:
			push_error("Invalid level row length")
			return null

		for x in range(board.size.x):
			var character := row[x]

			if not LEGEND.has(character):
				push_error("Invalid level character: " + character)
				return null

			board.tiles[Vector2i(x, y)] = LEGEND[character]

	return board
