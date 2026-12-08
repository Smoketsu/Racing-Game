extends Node3D
## One kart: its physics (a port of src/kart.js from the web version) and its model.

const C = preload("res://scripts/config.gd")
const Models = preload("res://scripts/models.gd")

var track  ## the track.gd node it is driving on
var x := 0.0  ## position on the ground plane (m)
var z := 0.0
var heading := 0.0  ## where the kart points (rad; 0 = +Z, turning right decreases it)
var travel := 0.0  ## where it is actually moving, which lags the heading in a slide (rad)
var speed := 0.0  ## forward speed (m/s; negative in reverse)
var steer := 0.0  ## smoothed steering, -1 full left to +1 full right
var drift_dir := 0  ## -1 or +1 while drifting, else 0
var drift_time := 0.0  ## how long the current drift has been held (s)
var boost_time := 0.0  ## seconds of boost left
var track_index := 0  ## nearest track sample, also the hint for the next search
var lateral := 0.0  ## metres left of the centre line
var offroad := false  ## beyond the road edge
var grade := 0.0  ## gradient of the road under the kart
var bank := 0.0  ## how banked the road under the kart is (0-1)
var progress := 0.0  ## track samples covered since the start line

var _body: Node3D  ## the part that leans and swings
var _rider: Node3D  ## the cat
var _wheels: Array = []  ## one [steer node, spin node, is front] per wheel


## Puts the kart on the track at a sample, facing along it, and builds its model.
func setup(on_track, cat_id: String, kart_id: String, index := 0) -> void:
	track = on_track
	var s: Dictionary = track.samples[index]
	x = s.x
	z = s.z
	heading = atan2(s.tx, s.tz)
	travel = heading
	track_index = index
	_build(cat_id, kart_id)
	draw(1.0)


## Purr Boost level earned by a drift held this long: 0, 1 or 2.
static func charge_level(time: float) -> int:
	var level := 0
	for t in C.DRIFT_CHARGE_TIMES:
		if time >= t:
			level += 1
	return level


## Advances the kart by dt seconds. input: { steer: -1..1 (+ is right), brake: bool, drift: bool }.
func step(input: Dictionary, dt: float) -> void:
	steer += clampf(input.steer - steer, -C.STEER_RESPONSE * dt, C.STEER_RESPONSE * dt)

	# Drift: starts when Drift is held while steering, pays out a boost on release.
	if drift_dir == 0 and input.drift and absf(input.steer) > 0.1 and speed > C.DRIFT_MIN_SPEED:
		drift_dir = int(signf(input.steer))
		drift_time = 0.0
	elif drift_dir != 0:
		if input.drift and speed > C.DRIFT_MIN_SPEED:
			drift_time += dt
		else:
			var level := 0 if input.drift else charge_level(drift_time)  # no boost if the drift died from low speed
			if level > 0:
				boost_time = maxf(boost_time, C.PURR_BOOST_TIME[level - 1])
			drift_dir = 0
			drift_time = 0.0

	# Turning. Harder the faster you go, except in a drift and on banking.
	var turn := (drift_dir * C.DRIFT_BASE + steer * (1.0 - C.DRIFT_BASE)) * C.DRIFT_TURN_MULT if drift_dir != 0 else steer
	var steer_scale := clampf(speed / C.TURN_FULL_SPEED, -1.0, 1.0)
	var fade := 1.0
	if drift_dir == 0:
		fade = 1.0 - (1.0 - C.TURN_AT_TOP_SPEED) * maxf(0.0, (absf(speed) - C.TURN_FADE_FROM) / (C.MAX_SPEED - C.TURN_FADE_FROM)) * (1.0 - bank * C.BANK_GRIP)
	heading -= turn * C.TURN_RATE * steer_scale * fade * dt

	# Slide: the direction of travel chases the heading; slowly while drifting.
	var slip := wrapf(heading - travel, -PI, PI)
	travel += slip * (1.0 - exp(-(C.DRIFT_GRIP if drift_dir != 0 else C.GRIP) * dt))

	# Speed.
	var boosting := boost_time > 0.0
	var top := C.MAX_SPEED * (C.BOOST_SPEED_MULT if boosting else 1.0) * (C.OFFROAD_SPEED_MULT if offroad else 1.0) * (1.0 - clampf(grade, -0.3, 0.3) * C.SLOPE_SPEED)
	if input.brake:
		speed = maxf(speed - C.BRAKE_DECEL * dt, -C.REVERSE_SPEED)
	elif speed < top:
		var accel := C.BOOST_ACCEL if boosting else C.ACCEL * maxf(C.ACCEL_MIN_SHARE, 1.0 - speed / top)
		speed = minf(speed + accel * dt, top)
	else:
		speed = maxf(speed - C.DRAG_DECEL * dt, top)
	boost_time = maxf(0.0, boost_time - dt)

	x += sin(travel) * speed * dt
	z += cos(travel) * speed * dt

	# Where are we on the track?
	var before := track_index
	var loc: Array = track.locate(x, z, track_index)
	track_index = loc[0]
	lateral = loc[1]
	var s: Dictionary = track.samples[track_index]
	grade = s.grade
	bank = s.bank
	var half: float = track.width / 2.0
	offroad = absf(lateral) > half
	var limit := half + C.OFFROAD_MARGIN
	if absf(lateral) > limit:  # the wall: push back inside and cut the speed
		var over := lateral - signf(lateral) * limit
		x -= s.nx * over
		z -= s.nz * over
		lateral -= over
		speed = clampf(speed, -C.WALL_SPEED_CAP, C.WALL_SPEED_CAP)

	# Progress round the lap, allowing for crossing the start line either way.
	var n: int = track.samples.size()
	var moved := track_index - before
	if moved > n / 2:
		moved -= n
	if moved < -n / 2:
		moved += n
	progress += moved


## Moves the model to match the physics. dt is only used to smooth the leaning and to spin the wheels.
func draw(dt: float) -> void:
	var ease := 1.0 - exp(-10.0 * dt)
	position = Vector3(x, track.ground_y(x, z, track_index), z)
	rotation = Vector3(lerp_angle(rotation.x, -atan(grade), ease), heading, lerp_angle(rotation.z, 0.0, ease))
	_body.rotation.y = lerpf(_body.rotation.y, -drift_dir * C.DRIFT_YAW, ease)
	_body.rotation.z = steer * C.BODY_ROLL
	_rider.rotation.z = lerpf(_rider.rotation.z, -steer * 0.3, ease)
	_rider.rotation.y = lerpf(_rider.rotation.y, -steer * 0.35, ease)
	for w in _wheels:
		w[1].rotation.x += speed / C.WHEEL_RADIUS * dt
		if w[2]:
			w[0].rotation.y = -steer * C.WHEEL_STEER


## Builds the model: kart body, the cat sitting in it, and four wheels that spin and steer.
func _build(cat_id: String, kart_id: String) -> void:
	_body = Node3D.new()
	add_child(_body)
	var shell := Models.fitted("kart-" + kart_id, C.KART_LENGTH, "z")
	shell.position.y = C.KART_CLEARANCE
	_body.add_child(shell)
	_rider = Node3D.new()
	_rider.position.y = C.CAT_SEAT
	_body.add_child(_rider)
	_rider.add_child(Models.fitted("cat-" + cat_id, C.CAT_HEIGHT, "y"))
	var tyre := CylinderMesh.new()
	tyre.top_radius = C.WHEEL_RADIUS
	tyre.bottom_radius = C.WHEEL_RADIUS
	tyre.height = C.WHEEL_WIDTH
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("2b2b2b")
	tyre.material = rubber
	for side in [-1.0, 1.0]:
		for end in [1.0, -1.0]:
			var steer_node := Node3D.new()
			steer_node.position = Vector3(side * 1.4, C.WHEEL_RADIUS, end * 1.2)
			_body.add_child(steer_node)
			var spin := Node3D.new()
			steer_node.add_child(spin)
			var wheel := MeshInstance3D.new()
			wheel.mesh = tyre
			wheel.rotation.z = PI / 2.0  # the cylinder's axis lies across the kart
			spin.add_child(wheel)
			var bar := MeshInstance3D.new()  # a pale bar across the hub, so the spinning shows
			var bar_mesh := BoxMesh.new()
			bar_mesh.size = Vector3(C.WHEEL_WIDTH + 0.1, C.WHEEL_RADIUS * 1.6, 0.16)
			var pale := StandardMaterial3D.new()
			pale.albedo_color = Color("fff4e0")
			bar_mesh.material = pale
			bar.mesh = bar_mesh
			spin.add_child(bar)
			_wheels.append([steer_node, spin, end > 0.0])
