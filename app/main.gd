## Engine adapter: keeps the clock, passes keys to the Session, and draws what it holds.
## It never decides rules: those live in core/session.gd.
extends Node3D

const GRID := Vector2i(48, 48)  # used only if no level files are found
const LEVEL_PATH := "res://levels/level%d.txt"  # level1.txt, level2.txt, ...
const SOUND_PATH := "res://sounds/%s.wav"  # made by tools/build_sound.py
const CAMERA_OFFSET := Vector3(0, 11, 7.5)  # above and behind the head
const DIRECTIONS := {
	"ui_up": Vector2i.UP,
	"ui_down": Vector2i.DOWN,
	"ui_left": Vector2i.LEFT,
	"ui_right": Vector2i.RIGHT,
}
const WASD_DIRECTIONS := {
	KEY_W: Vector2i.UP,
	KEY_S: Vector2i.DOWN,
	KEY_A: Vector2i.LEFT,
	KEY_D: Vector2i.RIGHT,
}
const GEM_GLOW := Color(0.1, 1.0, 0.3)  # saturated green: aura, light, and sparkles
const GEM_CENTER_Y := 0.375  # the gem model is 3 voxels tall; this is its middle
const TRANSITION_SECONDS := 1.5  # fade-in from black between levels
const CRASH_COLOR := Color(1.0, 0.6, 0.2, 0.5)  # warm amber
const HURT_COLOR := Color(1.0, 0.15, 0.2, 0.35)  # red, for a spike orb hit

var session: Session
var maps: Array[String] = []  # the text of each level file, read once at startup
var meshes := {}  # kit piece name -> Mesh, shared by everything that shows it (Flyweight)
var stage: Stage
var segments: Array[MeshInstance3D] = []
var hazard_nodes: Array[MeshInstance3D] = []
var camera := Camera3D.new()
var score_label := Label.new()
var compass_label := Label.new()
var gem_pointer := Node3D.new()
var message_label := Label.new()
var flash := ColorRect.new()
var fade := ColorRect.new()

var gem_root := Node3D.new()  # sits on the gem's cell; everything below moves with it
var extra_gem_nodes: Array[Node3D] = []
var gem := MeshInstance3D.new()
var aura := MeshInstance3D.new()
var gem_light := OmniLight3D.new()
var sparkle := CPUParticles3D.new()
var sounds := {}  # sound name -> AudioStreamPlayer

var _clock := 0.0
var _was_started := false  # so the start sound plays once each time the dragon wakes
var _time := 0.0
var _shake := 0.0
var _transition := 0.0  # counts down while a new level fades in
var _shown_game_over := false
var _appear := 1.0  # 0 -> 1 as a new gem pops in
var _last_score := 0
var _last_gem := Session.NO_GEM


func _ready() -> void:
	maps = _load_maps()
	session = _new_session()
	_connect_session()
	meshes = Stage.load_kit()
	_build_stage()
	add_child(camera)
	camera.position = _center(session.dragon.body[0]) + CAMERA_OFFSET
	_build_hud()
	_build_gem()
	_build_gem_pointer()
	_build_sparkle()
	_build_sounds()
	_redraw()


func _connect_session() -> void:
	session.run_started.connect(_on_run_started)
	session.ate.connect(_on_ate)
	session.crashed.connect(_on_crashed)
	session.hazard_hit.connect(_on_hazard_hit)
	session.level_changed.connect(_on_level_changed)


func _on_run_started() -> void:
	_play("start")
	_draw_messages()


func _on_ate(cell: Vector2i) -> void:
	_play("gem")
	_play_collect(cell)


func _on_crashed(_final_score: int) -> void:
	flash.color = CRASH_COLOR
	_shake = 0.4
	_play("crash")


func _on_hazard_hit() -> void:
	flash.color = HURT_COLOR
	_shake = 0.25
	_play("crash", 1.8)  # a smaller, higher bonk than a real crash


func _on_level_changed(_new_level: int) -> void:
	_transition = TRANSITION_SECONDS
	_build_stage()  # the new level has a new map


## Input arrives as events, so even a tap shorter than one frame is never missed.
func _unhandled_input(event: InputEvent) -> void:
	if _transition > 0.0:  # no input while a new level fades in
		return
	if session.game_over:
		if event.is_action_pressed("ui_accept"):  # Enter or Space
			_restart()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if WASD_DIRECTIONS.has(event.keycode):
			session.turn(WASD_DIRECTIONS[event.keycode])
			return

	for action in DIRECTIONS:
		if event.is_action_pressed(action):
			session.turn(DIRECTIONS[action])


func _process(delta: float) -> void:
	_clock += delta
	while _clock >= session.tick_seconds():
		_clock -= session.tick_seconds()
		session.tick()
		_redraw()
	_animate(delta)
	_transition = move_toward(_transition, 0.0, delta)
	fade.color.a = _transition / TRANSITION_SECONDS
	flash.color.a = move_toward(flash.color.a, 0.0, delta)
	_shake = move_toward(_shake, 0.0, delta)
	_follow(delta)


## Reads levels/level1.txt, level2.txt, ... until one is missing. Reading files is the
## app's job; the Session only ever sees the text, so tests can pass maps in directly.
func _load_maps() -> Array[String]:
	var found: Array[String] = []
	var index := 1
	while FileAccess.file_exists(LEVEL_PATH % index):
		found.append(FileAccess.get_file_as_string(LEVEL_PATH % index))
		index += 1
	if found.is_empty():
		push_warning("No level files in res://levels/; using a plain bordered board")
	return found


func _new_session() -> Session:
	return Session.new(GRID, randi(), Session.GROWTH_PER_GEM, maps)


## Sky, light, and tiles live in app/stage.gd. Built again whenever the map changes.
func _build_stage() -> void:
	if stage:
		stage.queue_free()
	stage = Stage.new(session.board.tiles, meshes)
	add_child(stage)


## One player per generated sound. A missing file only warns, so the game still runs.
func _build_sounds() -> void:
	for sound_name in ["start", "gem", "crash"]:
		var player := AudioStreamPlayer.new()
		player.stream = load(SOUND_PATH % sound_name)
		if player.stream == null:
			push_warning("No sound %s; run deno task sound" % sound_name)
		add_child(player)
		sounds[sound_name] = player


## Plays a sound; pitch above 1 makes it higher and shorter.
func _play(sound_name: String, pitch := 1.0) -> void:
	var player: AudioStreamPlayer = sounds[sound_name]
	player.pitch_scale = pitch
	player.play()


## Score, messages, the level fade, and the flash sit on a CanvasLayer, fixed on screen.
func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)

	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.02, 0.01, 0.03, 0.0)  # near-black, invisible until a level ends
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(fade)

	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(CRASH_COLOR, 0.0)  # invisible until a crash or a hit
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(flash)

	score_label.position = Vector2(16, 12)
	score_label.add_theme_font_size_override("font_size", 28)
	hud.add_child(score_label)

	compass_label.position = Vector2(16, 48)
	compass_label.add_theme_font_size_override("font_size", 20)
	hud.add_child(compass_label)

	message_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 36)
	hud.add_child(message_label)


## The gem model, a faint glowing halo around it, and a small light on the floor.
func _build_gem() -> void:
	gem.mesh = meshes["gem"]
	gem_root.add_child(gem)

	var halo := SphereMesh.new()
	halo.radius = 0.4
	halo.height = 0.8
	var halo_material := StandardMaterial3D.new()
	halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_material.albedo_color = Color(GEM_GLOW, 0.08)
	halo.material = halo_material
	aura.mesh = halo
	gem_root.add_child(aura)

	gem_light.light_color = GEM_GLOW
	gem_light.omni_range = 2.5
	gem_light.position.y = GEM_CENTER_Y
	gem_root.add_child(gem_light)

	add_child(gem_root)

	for i in range(Session.GEM_COUNT - 1):
		var extra := gem_root.duplicate() as Node3D
		add_child(extra)
		extra_gem_nodes.append(extra)


## A one-shot burst of glowing dots, played where a gem is eaten.
func _build_sparkle() -> void:
	sparkle.emitting = false
	sparkle.one_shot = true
	sparkle.amount = 32
	sparkle.lifetime = 0.7
	sparkle.explosiveness = 1.0
	sparkle.direction = Vector3.UP
	sparkle.spread = 180.0
	sparkle.initial_velocity_min = 1.5
	sparkle.initial_velocity_max = 3.5
	sparkle.gravity = Vector3(0, -4, 0)
	sparkle.scale_amount_min = 0.5
	sparkle.scale_amount_max = 1.2

	var dot := SphereMesh.new()
	dot.radius = 0.05
	dot.height = 0.1
	var dot_material := StandardMaterial3D.new()
	dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_material.vertex_color_use_as_albedo = true  # so the color ramp below shows
	dot.material = dot_material
	sparkle.mesh = dot

	var ramp := Gradient.new()  # pale green, then gem green, then gone
	ramp.set_color(0, Color(0.6, 1.0, 0.7))
	ramp.set_color(1, Color(GEM_GLOW, 0.0))
	sparkle.color_ramp = ramp
	add_child(sparkle)


## Every frame: the gem bobs, spins, and pulses; spike orbs spin; a new gem pops in.
func _animate(delta: float) -> void:
	_time += delta
	var bob := sin(_time * 2.0) * 0.08
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	gem.position.y = 0.15 + bob
	gem.rotation.y += 1.5 * delta
	aura.position.y = 0.15 + bob + GEM_CENTER_Y
	aura.scale = Vector3.ONE * (0.9 + 0.15 * pulse)
	gem_light.light_energy = 0.4 + 0.6 * pulse
	_appear = move_toward(_appear, 1.0, delta * 4.0)
	gem_root.scale = Vector3.ONE * _appear
	for node in extra_gem_nodes:
		node.rotation.y += 1.5 * delta
		node.position.y = bob
	for node in hazard_nodes:
		node.rotation.y -= 2.0 * delta


## Ease toward the head each frame, so the camera glides while the dragon steps.
func _follow(delta: float) -> void:
	var target := _center(session.dragon.body[0]) + CAMERA_OFFSET
	camera.position = camera.position.lerp(target, 1 - exp(-3 * delta))
	camera.look_at(camera.position - CAMERA_OFFSET)
	camera.h_offset = randf_range(-1, 1) * _shake  # crash shake
	camera.v_offset = randf_range(-1, 1) * _shake


func _redraw() -> void:
	_draw_dragon()
	_draw_gem()
	_draw_hazards()
	_draw_messages()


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


## Shows the gem and the score. A higher score than last time means a gem was eaten,
## so the sparkle plays where it was. Reads the Session; no rules.
func _draw_gem() -> void:
	gem_root.visible = session.gem != Session.NO_GEM
	gem_root.position = _center(session.gem)

	for i in range(extra_gem_nodes.size()):
		var node := extra_gem_nodes[i]
		node.visible = i < session.extra_gems.size()
		if node.visible:
			node.position = _center(session.extra_gems[i])

	score_label.text = (
		"Gems: %d    Level %d (%d/%d)"
		% [session.score, session.level, session.gems_this_level, Session.GEMS_PER_LEVEL]
	)
	compass_label.text = _nearest_gem_hint()


## Aims the 3D pointer at the closest gem and returns a screen-relative HUD hint.
func _nearest_gem_hint() -> String:
	var targets: Array[Vector2i] = []
	if session.gem != Session.NO_GEM:
		targets.append(session.gem)
	for extra in session.extra_gems:
		targets.append(extra)
	if targets.is_empty():
		gem_pointer.visible = false
		return ""

	var head := session.dragon.body[0]
	var closest := targets[0]
	var best_dist := absi(closest.x - head.x) + absi(closest.y - head.y)
	for target in targets:
		var dist := absi(target.x - head.x) + absi(target.y - head.y)
		if dist < best_dist:
			best_dist = dist
			closest = target

	var delta := closest - head
	var dir := Vector3(delta.x, 0.0, delta.y)
	if dir.length_squared() < 0.01:
		gem_pointer.visible = false
		return "Nearest gem: here"

	dir = dir.normalized()
	gem_pointer.visible = true
	gem_pointer.position = _center(head) + dir * 1.4 + Vector3(0.0, 0.55, 0.0)
	gem_pointer.rotation.y = atan2(-dir.x, -dir.z)

	var parts: Array[String] = []
	if delta.y < 0:
		parts.append("Up")
	elif delta.y > 0:
		parts.append("Down")
	if delta.x < 0:
		parts.append("Left")
	elif delta.x > 0:
		parts.append("Right")
	return "Nearest gem: %s (%d)" % ["-".join(parts), best_dist]


## A small glowing green cone that orbits the dragon's head and points to the nearest gem.
func _build_gem_pointer() -> void:
	var cone := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.16
	mesh.height = 0.42
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = GEM_GLOW
	mesh.material = mat
	cone.mesh = mesh
	cone.rotation.x = -PI / 2.0  # align the cone tip with -Z
	gem_pointer.add_child(cone)
	add_child(gem_pointer)


## Spike orbs where the Session keeps them; they blink in their last 2 seconds.
## A hit flashes the screen red and shakes the camera. Reads the Session; no rules.
func _draw_hazards() -> void:
	var cells := session.hazards.keys()
	while hazard_nodes.size() < cells.size():
		var node := MeshInstance3D.new()
		node.mesh = meshes["spikes"]
		add_child(node)
		hazard_nodes.append(node)
	for i in hazard_nodes.size():
		var node := hazard_nodes[i]
		node.visible = i < cells.size()
		if not node.visible:
			continue
		var cell: Vector2i = cells[i]
		var ticks_left: int = session.hazards[cell]
		node.position = _center(cell)
		node.visible = ticks_left > 20 or int(ticks_left / 2.0) % 2 == 0


## The start hint, the level card, and the end screen with a one-time crash effect.
func _draw_messages() -> void:
	if session.game_over:
		message_label.text = (
			"The dragon curls up for a nap.\nGems: %d\nPress Enter to play again" % session.score
		)
	elif _transition > 0.0:
		message_label.text = "Level %d\nThe lair grows deeper" % session.level
	elif not session.started:
		message_label.text = "Level %d\nPress WASD or arrow keys to wake the dragon" % session.level
	else:
		message_label.text = ""


## Sparkles where the gem was, and the next gem grows in from nothing.
func _play_collect(cell: Vector2i) -> void:
	sparkle.position = _center(cell) + Vector3(0, GEM_CENTER_Y, 0)
	sparkle.restart()
	_appear = 0.0


func _center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0, cell.y + 0.5)


## A fresh run from level 1 (and its map); a new seed so the first gem moves around.
func _restart() -> void:
	session = _new_session()
	_connect_session()
	_build_stage()
	_transition = 0.0
	_clock = 0.0
	_redraw()
