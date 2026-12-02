## Engine adapter: keeps the clock, passes keys to the Session, and draws what it holds.
## It never decides rules: those live in core/session.gd.
extends Node3D
const Level = preload("res://core/level.gd")

const GRID := Vector2i(48, 48)  # your call: bigger grids make the dragon feel finer
const TICK_SECONDS := 0.1
const CAMERA_OFFSET := Vector3(0, 11, 7.5)  # above and behind the head
const DIRECTIONS := {
	"ui_up": Vector2i.UP,
	"ui_down": Vector2i.DOWN,
	"ui_left": Vector2i.LEFT,
	"ui_right": Vector2i.RIGHT,
}

var session := Session.new(GRID, randi())
var levels: Array[String] = []
var current_level := 0
var stage: Stage
var meshes := {}  # kit piece name -> Mesh, shared by everything that shows it (Flyweight)
var segments: Array[MeshInstance3D] = []
var camera := Camera3D.new()
var gem := MeshInstance3D.new()
var score_label := Label.new()
var message_label := Label.new()
var flash := ColorRect.new()
var _clock := 0.0
var _shake := 0.0
var _shown_game_over := false


func _ready() -> void:
	for file in DirAccess.get_files_at("res://levels"):
		if file.ends_with(".txt"):
			levels.append("res://levels/" + file)

	levels.sort()
	_load_level()

	meshes = Stage.load_kit()
	_build_stage()
	_build_hud()
	gem.mesh = meshes["gem"]
	add_child(gem)
	_draw_dragon()
	_draw_gem()


## Input arrives as events, so even a tap shorter than one frame is never missed.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_N:
			_next_level()
			return

	if session.game_over:
		if event.is_action_pressed("ui_accept"):
			_restart()
		return

	for action in DIRECTIONS:
		if event.is_action_pressed(action):
			session.turn(DIRECTIONS[action])


func _process(delta: float) -> void:
	_clock += delta
	while _clock >= TICK_SECONDS:
		_clock -= TICK_SECONDS
		session.tick()
		_draw_dragon()
		_draw_gem()
	gem.rotation.y += 1.5 * delta  # a slow spin, just for looks
	flash.color.a = move_toward(flash.color.a, 0.0, delta)
	_shake = move_toward(_shake, 0.0, delta)
	_follow(delta)


## Sky, light, and tiles live in app/stage.gd; the camera follows the head.
func _build_stage() -> void:
	if stage != null:
		remove_child(stage)
		stage.queue_free()

	stage = Stage.new(session.board.tiles, meshes)
	add_child(stage)

	if camera.get_parent() == null:
		add_child(camera)

	camera.position = _center(session.dragon.body[0]) + CAMERA_OFFSET


## Score, messages, and the crash flash sit on a CanvasLayer, fixed on screen.
func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)

	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1.0, 0.6, 0.2, 0.0)  # warm amber, invisible until a crash
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(flash)

	score_label.position = Vector2(16, 12)
	score_label.add_theme_font_size_override("font_size", 28)
	hud.add_child(score_label)

	message_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 36)
	hud.add_child(message_label)


## Ease toward the head each frame, so the camera glides while the dragon steps.
func _follow(delta: float) -> void:
	var target := _center(session.dragon.body[0]) + CAMERA_OFFSET
	camera.position = camera.position.lerp(target, 1 - exp(-3 * delta))
	camera.look_at(camera.position - CAMERA_OFFSET)
	camera.h_offset = randf_range(-1, 1) * _shake  # crash shake
	camera.v_offset = randf_range(-1, 1) * _shake


func _draw_dragon() -> void:
	var body := session.dragon.body
	while segments.size() < body.size():
		var segment := MeshInstance3D.new()
		add_child(segment)
		segments.append(segment)
	var placed := Kit.layout(body)
	for i in segments.size():
		var segment := segments[i]
		segment.visible = i < body.size()
		if not segment.visible:
			continue
		var cell := body[i]
		segment.mesh = meshes[Kit.Piece.keys()[placed[i][0]].to_lower()]
		segment.position = _center(cell)
		segment.rotation.y = placed[i][1] * PI / 2


## Shows the gem, the score, and the start or end message. Reads game_over; no rules.
func _draw_gem() -> void:
	gem.visible = session.gem != Session.NO_GEM
	gem.position = _center(session.gem) + Vector3(0, 0.15, 0)
	score_label.text = "Level: %d | Gems: %d\nN: Next level" % [current_level + 1, session.score]
	if session.game_over:
		message_label.text = (
			"The dragon curls up for a nap.\nGems: %d\nPress Enter to play again" % session.score
		)
		if not _shown_game_over:  # the crash effect, once per run
			_shown_game_over = true
			flash.color.a = 0.5
			_shake = 0.4
	elif not session.started:
		message_label.text = "Press an arrow key to wake the dragon"
	else:
		message_label.text = ""


func _center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0, cell.y + 0.5)


## A fresh run; a new seed so the first gem is not always in the same spot.
func _restart() -> void:
	_load_level()
	_shown_game_over = false
	_clock = 0.0
	_shake = 0.0
	flash.color.a = 0.0
	_draw_dragon()
	_draw_gem()


func _load_level() -> void:
	if levels.is_empty():
		session = Session.new(GRID, randi())
		return

	var board := Level.load_level(levels[current_level])

	if board != null:
		session = Session.new(board.size, randi(), 1, board)


func _next_level() -> void:
	if levels.is_empty():
		return

	current_level = (current_level + 1) % levels.size()
	_restart()
	_build_stage()
