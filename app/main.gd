## Engine adapter: keeps the clock, passes keys to the Session, and draws what it holds.
## It never decides rules: those live in core/session.gd.
extends Node3D

const GRID := Vector2i(48, 48)  # your call: bigger grids make the dragon feel finer
const TICK_SECONDS := 0.1
const CAMERA_OFFSET := Vector3(0, 11, 7.5)  # above and behind the head
const DIRECTIONS := {
	"ui_up": Vector2i.UP,
	"ui_down": Vector2i.DOWN,
	"ui_left": Vector2i.LEFT,
	"ui_right": Vector2i.RIGHT,
}

var session := Session.new(GRID)
var meshes := {}  # kit piece name -> Mesh, shared by everything that shows it (Flyweight)
var segments: Array[MeshInstance3D] = []
var camera := Camera3D.new()
var gem := MeshInstance3D.new()
var score_label := Label.new()
var _clock := 0.0


func _ready() -> void:
	meshes = Stage.load_kit()
	_build_stage()
	_build_hud()
	gem.mesh = meshes["gem"]
	add_child(gem)
	_draw_dragon()
	_draw_gem()


## Input arrives as events, so even a tap shorter than one frame is never missed.
func _unhandled_input(event: InputEvent) -> void:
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
	_follow(delta)


## Sky, light, and tiles live in app/stage.gd; the camera follows the head.
func _build_stage() -> void:
	add_child(Stage.new(session.board.tiles, meshes))
	add_child(camera)
	camera.position = _center(session.dragon.body[0]) + CAMERA_OFFSET


## The score sits on a CanvasLayer, so it stays fixed on screen while the camera moves.
func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	score_label.position = Vector2(16, 12)
	score_label.add_theme_font_size_override("font_size", 28)
	hud.add_child(score_label)


## Ease toward the head each frame, so the camera glides while the dragon steps.
func _follow(delta: float) -> void:
	var target := _center(session.dragon.body[0]) + CAMERA_OFFSET
	camera.position = camera.position.lerp(target, 1 - exp(-3 * delta))
	camera.look_at(camera.position - CAMERA_OFFSET)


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


## Shows the gem where the Session put it, and the score it keeps. Draws only; no rules.
func _draw_gem() -> void:
	gem.visible = session.gem != Session.NO_GEM
	gem.position = _center(session.gem) + Vector3(0, 0.15, 0)
	if session.game_over:
		score_label.text = "Game Over! Gems: %d\nPress Enter to restart" % session.score
	elif not session.started:
		score_label.text = "Press an arrow key to start"
	else:
		score_label.text = "Gems: %d" % session.score


func _center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0, cell.y + 0.5)


func _restart() -> void:
	session = Session.new(GRID)
	_clock = 0.0
	_draw_dragon()
	_draw_gem()
