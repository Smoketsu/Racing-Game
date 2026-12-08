extends Node3D
## The game: loads a track, puts the player's kart on it, and runs driving, camera, controls and HUD.
##
## Command-line extras, after "--" (for testing):
##   --track=<id>   start on this track (a file name in res://tracks without .tscn)
##   --at=<0-1>     start this far round the lap
##   --shot=<path>  save a screenshot to this file after a moment, then quit

const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")

var track  ## the track being driven (a track.gd node)
var kart  ## the player's kart (a kart.gd node)
var time := 0.0  ## seconds since the track was loaded
var _cam: Camera3D
var _env: Environment
var _hud: Label
var _steer_touch := -1  ## index of the finger that is steering, or -1
var _steer_anchor := 0.0  ## screen x where that finger went down (px)
var _touch_steer := 0.0  ## steering from that finger, -1 to 1
var _drift_touch := -1  ## index of the finger holding the right half of the screen (drift), or -1
var _shot := ""  ## where to save a screenshot, if asked on the command line
var _frames := 0  ## frames drawn so far
var _start_at := 0.0  ## lap fraction to start at, from the command line


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.far = 3000.0
	add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	add_child(sun)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color.WHITE
	_env.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)

	# HUD: lap and time, and a list to pick the track from.
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(16, 10)
	_hud.add_theme_font_size_override("font_size", 26)
	_hud.add_theme_color_override("font_outline_color", Color("3a2a1a"))
	_hud.add_theme_constant_override("outline_size", 8)
	layer.add_child(_hud)
	var picker := OptionButton.new()
	picker.position = Vector2(16, 52)
	picker.focus_mode = Control.FOCUS_NONE  # so the arrow keys keep steering
	layer.add_child(picker)
	var ids := track_ids()
	for id in ids:
		picker.add_item(id.capitalize())
	picker.item_selected.connect(func(i: int) -> void: load_track(ids[i]))

	var first: String = ids[0]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--track="):
			first = arg.trim_prefix("--track=")
		if arg.begins_with("--at="):
			_start_at = float(arg.trim_prefix("--at="))
		if arg.begins_with("--shot="):
			_shot = arg.trim_prefix("--shot=")
	picker.select(ids.find(first))
	load_track(first)


## The ids of every track scene in res://tracks, in name order.
static func track_ids() -> Array[String]:
	var ids: Array[String] = []
	for file in DirAccess.get_files_at("res://tracks"):
		var name := file.trim_suffix(".remap")  # exported games list scenes as <name>.tscn.remap
		if name.ends_with(".tscn") and not ids.has(name.trim_suffix(".tscn")):
			ids.append(name.trim_suffix(".tscn"))
	ids.sort()
	return ids


## Replaces the current track and kart with a fresh race on the named track.
func load_track(id: String) -> void:
	if track:
		track.queue_free()
		kart.queue_free()
	track = load("res://tracks/%s.tscn" % id).instantiate()
	add_child(track)  # its _ready builds the road
	_env.background_color = track.sky_color
	var n: int = track.samples.size()
	var start := posmod(int(_start_at * n) - 4, n)  # four samples behind the line
	kart = Node3D.new()
	kart.set_script(Kart)
	add_child(kart)
	kart.setup(track, "nardy", "box", start)
	kart.progress = -4.0
	time = 0.0
	_cam.position = Vector3(kart.x, 30.0, kart.z)


func _process(delta: float) -> void:
	var dt := minf(delta, C.MAX_FRAME_TIME)
	time += dt
	var keys := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	kart.step({
		"steer": keys if keys != 0.0 else _touch_steer,
		"brake": Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN),
		"drift": Input.is_physical_key_pressed(KEY_SPACE) or _drift_touch >= 0,
	}, dt)
	kart.draw(dt)

	# Chase camera: behind the direction of travel, so slides show the kart's side; wider view at speed.
	var forward := Vector3(sin(kart.travel), 0.0, cos(kart.travel))
	var floor_y: float = kart.position.y
	var want: Vector3 = kart.position - forward * C.CAM_DISTANCE + Vector3.UP * C.CAM_HEIGHT
	_cam.position = _cam.position.lerp(want, 1.0 - exp(-C.CAM_FOLLOW * dt))
	_cam.look_at(Vector3(kart.x, floor_y + 1.5, kart.z) + forward * C.CAM_LOOK_AHEAD)
	var pace := minf(absf(kart.speed) / C.MAX_SPEED, 1.0)
	var fov := C.CAM_BOOST_FOV if kart.boost_time > 0.0 else lerpf(C.CAM_FOV, C.CAM_SPEED_FOV, pace)
	_cam.fov = lerpf(_cam.fov, fov, 1.0 - exp(-5.0 * dt))

	var lap := clampi(int(floor(kart.progress / track.samples.size())) + 1, 1, C.LAPS)
	_hud.text = "Lap %d/%d · %.1fs · %d km/h" % [lap, C.LAPS, time, int(absf(kart.speed) * 3.6)]

	_frames += 1
	if _shot != "" and _frames == 60:
		get_viewport().get_texture().get_image().save_png(_shot)
		get_tree().quit()


## Touch: slide a thumb on the left half of the screen to steer (STEER_REACH pixels is full lock);
## hold the right half to drift. shortcut: no brake or item button on touch yet; add them with the HUD.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var left: bool = event.position.x < get_viewport().get_visible_rect().size.x / 2.0
		if event.pressed and left and _steer_touch < 0:
			_steer_touch = event.index
			_steer_anchor = event.position.x
		elif event.pressed and not left:
			_drift_touch = event.index
		elif not event.pressed and event.index == _steer_touch:
			_steer_touch = -1
			_touch_steer = 0.0
		elif not event.pressed and event.index == _drift_touch:
			_drift_touch = -1
	elif event is InputEventScreenDrag and event.index == _steer_touch:
		_touch_steer = clampf((event.position.x - _steer_anchor) / C.STEER_REACH, -1.0, 1.0)
