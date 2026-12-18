extends Node3D
## One kart: its physics (a port of src/kart.js from the web version) and its model.

const C = preload("res://scripts/config.gd")
const Models = preload("res://scripts/models.gd")

var track  ## the track.gd node it is driving on
var cat_id := ""  ## which cat is driving (shown in the results)
var x := 0.0  ## position on the ground plane (m)
var z := 0.0
var heading := 0.0  ## where the kart points (rad; 0 = +Z, turning right decreases it)
var travel := 0.0  ## where it is actually moving, which lags the heading in a slide (rad)
var speed := 0.0  ## forward speed (m/s; negative in reverse)
var steer := 0.0  ## smoothed steering, -1 full left to +1 full right
var draft := 0.0  ## seconds spent in another kart's wake
var draft_lock := 0.0
var draft_boosts := 0
var impact := 0.0
var profile: Dictionary
var recoil := Vector2.ZERO  ## short-lived velocity from a bumper contact, in world XZ
var _recovery := 0.0
var precision_exits := true  ## Classic comparison is the only opt-out
var feedback  ## Local driver speed cues
var chain  ## All race drivers except the Kitchen baseline comparison.
var brain  ## Kitchen race opponents only
var passing  ## Each driver tracks the rival in front locally.
var landing_drifts := true
var landing_side := 0
var landing_count := 0
var _wait_release := false
var _exit_pressure := 0.0
var exit_preview := 0.0
var exit_strength := 0.0
var exit_time := 0.0
var exit_level := 0
var tight_exits := 0
var long_exits := 0
var trick := 0  ## -1 or 1 spins, 2 front flip, 3 backflip
var trick_time := 0.0
var tricks_landed := 0
var _tap := 0.0
var _drift_down := false
var _toast_armed := true
var drift_dir := 0  ## -1 or +1 while drifting, else 0
var drift_time := 0.0  ## how long the current drift has been held (s)
var boost_time := 0.0  ## seconds of boost left
var track_index := 0  ## nearest track sample, also the hint for the next search
var lateral := 0.0  ## metres left of the centre line
var offroad := false  ## beyond the road edge
var grade := 0.0  ## gradient of the road under the kart
var bank := 0.0  ## how banked the road under the kart is (0-1)
var progress := 0.0  ## track samples covered since the start line
var y := 0.0  ## height above the road (m); above 0 while airborne (briefly below 0 while rising to a skyway)
var branch := -1  ## which shortcut or skyway the kart is on (index into track.branches), or -1 on the main loop
var branch_at := 0  ## on a branch, the nearest branch sample
var surface := INF  ## height of the road under the kart at the last step (m), to notice it rising or dropping away
var vy := 0.0  ## upward speed (m/s)
var perfect := false  ## crossed the centre ring on this flight
var perfect_landings := 0
var _dip := 0.0  ## interpolated depth of the catch lane under the flight path
var ramped := false  ## in the air from a jump ramp, so a clean landing can be rewarded
var speed_mult := 1.0  ## top-speed multiplier set by the race: bot skill and catch-up
var lane := 0.0  ## bots only: where it likes to drive, metres left of the centre line
var is_bot := false  ## the computer drives it
var place := 1  ## current position in the race, 1 = first
var finish_time := -1.0  ## race time when it finished (s), or -1 while still racing
var skill := 1.0  ## share of full top speed this driver reaches (bots are below 1; the kart's Speed stat folds in)
var accel_mult := 1.0  ## acceleration multiplier from the kart's Accel stat
var turn_mult := 1.0  ## turn-rate multiplier from the kart's Handling stat
var remote := false  ## another machine simulates this kart (multiplayer); here it only glides between updates
var nudges: Array = []  ## physics changes ([field, value]) waiting to be sent to the machine that simulates this kart
var skid_run := 0.0  ## metres driven since this kart last left tyre marks
var _was_air := false  ## airborne at the last draw
var _shadow: MeshInstance3D  ## a soft dark blob on the road under the kart
var _flame: MeshInstance3D  ## the boost flame behind the kart
var _shield: MeshInstance3D  ## the Box Fort bubble
var _dot: MeshInstance3D  ## the Laser Pointer dot the cat is chasing
var _confetti: CPUParticles3D  ## thrown up when this kart finishes on the podium
var _smoke: CPUParticles3D  ## puffs from the rear: drift smoke, off-road dust, boost exhaust
var grip_mult := 1.0  ## grip multiplier set by the race each step (soap, puddles)
var item := ""  ## name of the held item (a key of C.ITEMS), or "" for none
var item_timer := 0.0  ## bots only: seconds until the held item is used
var stun_time := 0.0  ## seconds left spun out (no steering, slowed)
var slow_time := 0.0  ## seconds left slowed
var slip_time := 0.0  ## seconds left with almost no grip
var safe_time := 0.0  ## seconds left during which track hazards leave this kart alone
var shield_time := 0.0  ## seconds left on a Box Fort shield
var laser_time := 0.0  ## seconds left chasing a Laser Pointer
var laser_dir := 1.0  ## which way the laser drags the steering: -1 left, +1 right
var zoomies_time := 0.0  ## seconds left of Zoomies

var _pivot: Node3D
var _chassis: Node3D
var _sprays: Array[CPUParticles3D] = []
var _puff: CPUParticles3D
var _spring_y := 0.0
var _spring_v := 0.0
var _last_vy := 0.0
var _last_speed := 0.0
var _last_hit := 0.0
var _body: Node3D  ## the part that leans and swings
var _rider: Node3D  ## the cat
var _tail: Node3D
var _wheels: Array = []  ## one [steer node, spin node, is front] per wheel


## Puts the kart on the track at a sample (and `side` metres left of the centre line), facing along it, and builds its model.
func setup(on_track, cat_id_in: String, kart_id: String, index := 0, side := 0.0, models := true) -> void:
	track = on_track
	cat_id = cat_id_in
	profile = C.KART_INFO[kart_id]
	var s: Dictionary = track.samples[index]
	x = s.x + s.nx * side
	z = s.z + s.nz * side
	lateral = side
	heading = atan2(s.tx, s.tz)
	travel = heading
	track_index = index
	if models:  # (tests run without them)
		_build(cat_id_in, kart_id)
		draw(1.0)


## Recover the lane for remote rivals from their existing physics snapshot.
func sync_lane() -> void:
	var path = track if branch < 0 else track.branches[branch]
	var row: Dictionary = path.samples[track_index if branch < 0 else branch_at]
	lateral = (x-row.x)*row.nx + (z-row.z)*row.nz
	offroad = y == 0.0 and absf(lateral) > path.width*.5


## Purr Boost level earned by a drift held this long: 0 through 3.
static func charge_level(time: float) -> int:
	var level := 0
	for t in C.DRIFT_CHARGE_TIMES:
		if time >= t:
			level += 1
	return level


## Conservative flight time above the undipped road. End the animation
## before the wheels touch even when crossing the crest under boost.
func can_trick() -> bool:
	if not ramped or trick != 0 or stun_time > 0.0:
		return false
	return air_remaining() >= C.TRICK_SECONDS / profile.get("trick_rate",1.0) + .12


func air_remaining() -> float:
	return (vy + sqrt(vy*vy + 2.0*C.GRAVITY*maxf(0.0, y-_dip))) / C.GRAVITY


func landing_ready() -> bool:
	return landing_drifts and ramped and vy < 0.0 and trick != 0 and trick_time >= C.TRICK_SECONDS \
		and stun_time <= 0.0 and speed > C.DRIFT_MIN_SPEED and not offroad and finish_time < 0.0 \
		and absf(lateral) <= .5 * (track.width if branch < 0 else track.branches[branch].width) \
		and air_remaining() <= profile.get("landing_window",C.LANDING_WINDOW)


func _begin_drift(side: int) -> void:
	_recovery = 0.0
	exit_time = 0.0
	_exit_pressure = 0.0
	drift_dir = side
	drift_time = 0.0


## Filter steering while charging, but let a thumb lifted or centred at
## release cancel the trade immediately. Never steer towards a track marker.
func exit_intent(wheel: float) -> float:
	if not precision_exits or finish_time >= 0.0 or drift_dir == 0 or y != 0.0 or vy != 0.0:
		return 0.0
	return smoothstep(.50, .85, minf(wheel * drift_dir, _exit_pressure))


## Catnip and Zoomies have their own duration. Never turn them into links.
func item_boost(duration: float) -> void:
	boost_time = maxf(duration,boost_time)
	if passing:
		passing.clear(self)
	if chain:
		chain.clear()
		chain.item_left = duration


func earn_boost(duration: float) -> void:
	if chain:
		chain.award(self,duration)
	else:
		boost_time = maxf(boost_time,duration)


func _strip_boost(id: int) -> void:
	if chain:
		chain.strip(self,id,C.PAD_BOOST_TIME)
	else:
		boost_time = maxf(boost_time,C.PAD_BOOST_TIME)


func _release(level: int, wheel: float) -> void:
	var strength := exit_intent(wheel)
	# Reward a held slide at release. A precision exit still trades duration for grip.
	var bonus: float = profile.get("exit_bonus",0.0) * level
	var duration: float = (C.PURR_BOOST_TIME[level-1] + bonus) * (1.0 - strength * C.EXIT_COST)
	earn_boost(duration)
	if precision_exits and finish_time < 0.0 and y == 0.0 and vy == 0.0:
		exit_strength = strength
		exit_level = level
		if strength > 0.0:
			tight_exits += 1
			exit_time = C.EXIT_SECONDS
		else:
			long_exits += 1


## Advances the kart by dt seconds. input: { steer: -1..1 (+ is right), brake: bool, drift: bool }.
func step(input: Dictionary, dt: float, race_time := 0.0) -> void:
	# Faster response when unwinding a turn, with progressive input near centre.
	var reversing: bool = input.steer * steer < 0.0
	var response := C.STEER_RESPONSE * (1.55 if reversing else (1.32 if absf(input.steer)<.05 else 1.0))
	if drift_dir != 0 and input.steer * drift_dir < 0.0 and y == 0.0:
		response *= profile.get("counter_response",1.0)
	steer = move_toward(steer, input.steer, response * dt * profile.get("response",1.0))
	_recovery = maxf(0, _recovery - dt)

	impact = maxf(0.0, impact - dt * 3.7)
	# Buffer a fresh press just before the lip. A long hold through a drift
	# never counts as a second press. Only a full rotation earns the boost.
	var fresh: bool = input.drift and not _drift_down
	if landing_drifts:
		if not input.drift:
			_wait_release = false
		if not landing_ready() or not input.drift or input.steer*landing_side < -.14:
			landing_side = 0
		if fresh and landing_ready() and absf(input.steer) > .14:
			landing_side = int(signf(input.steer))
	_tap = .18 if fresh or input.get("trick", false) else maxf(0.0, _tap-dt)
	if landing_side != 0:
		_tap = 0.0
	_drift_down = input.drift
	if ramped and stun_time <= 0.0:
		if trick == 0 and _tap > 0.0 and can_trick():
			if input.brake or input.get("backflip",false):
				trick = 3
			else:
				trick = int(signf(input.steer)) if absf(input.steer) > .33 else 2
			_tap = 0.0
		if trick != 0:
			# Keep animation and meter on the same clock. Still require a full rotation.
			trick_time = minf(trick_time + dt * profile.get("trick_rate",1.0), C.TRICK_SECONDS)
	elif stun_time > 0.0:
		trick = 0
		trick_time = 0.0

	var grounded := y == 0.0 and vy == 0.0
	exit_time = maxf(0.0, exit_time-dt)
	var can_slide := speed > C.DRIFT_MIN_SPEED and not offroad and stun_time <= 0.0
	if not grounded or not can_slide:
		exit_time = 0.0
	if drift_dir == 0 and grounded and input.drift and not _wait_release and absf(input.steer) > .14 and can_slide:
		_begin_drift(int(signf(input.steer)))
	elif drift_dir != 0:
		if not can_slide or not input.drift:
			if grounded and can_slide:
				_recovery = C.DRIFT_RECOVERY
			var level := charge_level(drift_time) if can_slide else 0
			if level > 0:
				_release(level, input.steer)
			drift_dir = 0
			drift_time = 0.0
		elif grounded:
			# Tightening the slide builds charge faster than countersteering.
			drift_time += dt * float(profile.charge) * clampf(.89 + .27 * steer * drift_dir, .62, 1.16)

	exit_preview = 0.0
	if precision_exits and drift_dir != 0 and grounded:
		# 95% response in 100 ms, independent of frame rate.
		_exit_pressure = lerpf(_exit_pressure, input.steer*drift_dir, 1.0-exp(-30.0*dt))
		exit_preview = exit_intent(input.steer)

	# Turning. Harder the faster you go, except in a drift and on banking.
	var turn := steer
	var counter := maxf(0.0, -steer * drift_dir)
	if drift_dir != 0 and grounded:
		# Full opposite lock straightens the slide while the button stays held.
		turn = (drift_dir*C.DRIFT_BASE + steer*(1.0-C.DRIFT_BASE) - drift_dir*.052*counter) * C.DRIFT_TURN_MULT
	var steer_scale := clampf(speed / C.TURN_FULL_SPEED, -1.0, 1.0)
	var fade := 1.0
	if drift_dir == 0:
		# A landing boost can exceed top speed. It must still leave enough
		# steering to set up the following turn.
		var ratio := clampf((absf(speed)-C.TURN_FADE_FROM)/(C.MAX_SPEED-C.TURN_FADE_FROM),0.0,1.0)
		fade = 1.0 - (1.0-C.TURN_AT_TOP_SPEED)*ratio*(1.0-bank*C.BANK_GRIP)
	if not grounded and ramped:
		# Smaller yaw at full lock but quicker changes in flight direction.
		fade = .51 * float(profile.air)
	heading -= turn * C.TURN_RATE * turn_mult * steer_scale * fade * dt

	# Slide: the direction of travel chases the heading; slowly while drifting.
	var slip := wrapf(heading - travel, -PI, PI)
	if y == 0.0:
		var sliding := C.DRIFT_GRIP * float(profile.slide)
		var grip := C.GRIP * float(profile.grip)
		if drift_dir != 0:
			grip = sliding * (1.0 + counter*.46)
		elif _recovery > 0:
			# Bleed off the remaining yaw without snapping onto the old nose angle.
			var blend := _recovery / C.DRIFT_RECOVERY
			grip = lerpf(grip, sliding, blend)
			heading -= slip * (1.0-exp(-3.8*blend*dt))
			slip = wrapf(heading - travel, -PI, PI)
		if exit_time > 0.0:
			# Ease off over the second half. Preserve surface grip and kart stats.
			grip += C.EXIT_GRIP * exit_strength * smoothstep(0.0, C.EXIT_SECONDS*.5, exit_time)
		travel += slip * (1.0 - exp(-grip * grip_mult * dt))
	elif ramped or (branch >= 0 and track.branches[branch].lift == 0.0):
		# In the air, steering can trim the flight path without the grip of the road.
		var rate := 4.7 * float(profile.air) if ramped else 2.8
		travel += clampf(slip * (1.0-exp(-rate*dt)), -.94*dt, .94*dt)

	# A backflip also uses Brake on a keyboard.
	var braking: bool = input.brake and not (ramped and trick == 3)
	# Speed.
	var boosting := boost_time > 0.0
	var top := C.MAX_SPEED * speed_mult * (C.BOOST_SPEED_MULT if boosting else 1.0) * (C.OFFROAD_SPEED_MULT if offroad else 1.0) * (1.0 - clampf(grade, -0.3, 0.3) * C.SLOPE_SPEED)
	if chain:
		chain.advance(self,braking,top,dt)
	if braking:
		speed = maxf(speed - C.BRAKE_DECEL * dt, -C.REVERSE_SPEED)
	elif speed < top:
		var accel := C.BOOST_ACCEL if boosting else C.ACCEL * accel_mult * maxf(C.ACCEL_MIN_SHARE, 1.0 - speed / top)
		if boosting and chain and chain.count > 0 and chain.item_left <= 0.0:
			accel *= profile.get("boost_pickup",1.0)
		speed = minf(speed + accel * dt, top)
	else:
		var drag: float = chain.drag() if chain else 1.0
		# The Sink rewards a straight, clean boost exit. Brakes, rough
		# ground, steering scrub and slow zones retain their full effect.
		if chain and chain.carrying and not offroad and speed_mult >= skill:
			drag *= lerpf(1.0,profile.get("coast",1.0),chain.grip)
		speed = maxf(speed - C.DRAG_DECEL * drag * dt, top)
	boost_time = maxf(0.0, boost_time - dt)

	var decay := exp(-5.2*dt)
	var displacement := recoil * ((1.0-decay)/5.2)
	x += sin(travel) * speed * dt + displacement.x
	z += cos(travel) * speed * dt + displacement.y
	recoil *= decay

	# Where are we on the track?
	var before := track_index
	var loc: Array = track.locate(x, z, track_index, branch)
	track_index = loc[0]
	lateral = loc[1]
	branch = loc[2]
	branch_at = loc[3]
	var s: Dictionary = track.sample_of(loc)
	var on = track.branches[branch] if branch >= 0 else null  # the branch the kart is on, if any
	grade = s.grade
	bank = s.bank
	# Keep the kart's real height when the surface under it steps up or down (the edge of a skyway):
	# a kart in the air is measured from the new surface, and one whose road drops away is left in the air to fall.
	var along: float = (x - s.x) * s.tx + (z - s.z) * s.tz  # metres past this sample
	var here: float = s.y + along * s.grade
	var dropped := (surface if surface != INF else here) - here
	if absf(dropped) > C.DROP_STEP and (y != 0.0 or vy > 0.0):
		y += dropped
	elif dropped > C.DROP_STEP:
		y = dropped
	surface = here
	var half: float = (on.width if on else track.width) / 2.0
	offroad = y == 0.0 and absf(lateral) > half
	var limit: float = half + (on.margin if on else C.OFFROAD_MARGIN) - C.KART_RADIUS
	var upper: bool = s.get("high", false)
	var spring: bool = on != null and on.lift > 0.0 and branch_at < C.SKY_PAD_SAMPLES
	if (spring or upper) and (y != 0.0 or vy > 0.0) and not ramped and branch_at < C.SKY_PAD_SAMPLES + C.SKY_GAP_SAMPLES + 19:
		# Keep a spring launch clear of the lip, even with the brake held.
		# Follow the curve until touchdown, then release steering to the driver.
		speed = clampf(speed, C.SKY_LAUNCH_SPEED, C.MAX_SPEED)
		var pull := 1.0 - exp(-C.SKY_GUIDE * dt)
		var next: Dictionary = on.samples[mini(branch_at + 2, on.samples.size()-1)]
		heading = atan2(next.tx, next.tz) - .10 * steer
		travel = atan2(next.x - s.x, next.z - s.z) - .09 * steer
		x -= s.nx * lateral * pull
		z -= s.nz * lateral * pull
		lateral -= lateral * pull
	elif upper and speed > 0.0:
		# Gentle rail assist on the tight elevated curves. Preserve lane choice.
		var turn_to := atan2(s.tx, s.tz)
		var edge := smoothstep(.38, .96, absf(lateral) / limit)
		var guide := turn_to - signf(lateral) * edge * .24
		var weight := 1.0 - exp(-dt * (1.5 + 6.0 * edge))
		heading = lerp_angle(heading, guide, weight)
		travel = lerp_angle(travel, guide, weight)
	if absf(lateral) > limit:  # the wall: push back inside, and cut the speed unless in the air
		var over := lateral - signf(lateral) * limit
		x -= s.nx * over
		z -= s.nz * over
		lateral -= over
		if y == 0.0:
			var outward: float = signf(over) * (s.nx * sin(travel) + s.nz * cos(travel))
			if speed > 0.0 and outward > 0.0:
				impact = maxf(impact, clampf(speed * outward / 28.0, .18, 1.0))
				# Project a brush down the rail. Direct hits still lose most of their speed.
				var loss := .025 + .72*pow(outward,1.6)
				speed = minf(speed, maxf(C.WALL_SPEED_CAP, speed*(1.0-loss)))
				var forward := 1.0 if sin(travel)*s.tx + cos(travel)*s.tz >= 0 else -1.0
				var deflect := signf(over)*(.038 + .15*outward)
				travel = atan2(s.tx*forward - deflect*s.nx, s.tz*forward - deflect*s.nz)
				heading = lerp_angle(heading, travel, .9)
				recoil = recoil.slide(Vector2(s.nx,s.nz))
				exit_time = 0.0
				drift_dir = 0
				drift_time = 0.0
			elif speed < 0.0:
				speed = maxf(speed, -C.WALL_SPEED_CAP)

	# The ring is a skill bonus. The landing straight below it is ordinary road.
	var launch := false
	if on == null:
		for j in track.jumps:
			if before < j + C.RAMP_SAMPLES and track_index >= j + C.RAMP_SAMPLES:
				launch = speed > 4.0 and sin(travel)*s.tx + cos(travel)*s.tz > .35
			if track.in_zone(track_index, j + C.RAMP_SAMPLES, C.RUNWAY_SAMPLES):
				var target: int = j + C.RAMP_SAMPLES + C.RUNWAY_SAMPLES / 2
				if ramped and (track_index == target % track.samples.size() or (before == target - 1 and track_index == target + 1)):
					var delta_y: float = y + 1.0 - C.TARGET_HEIGHT - lateral * s.slope
					if Vector2(lateral, delta_y).length() <= C.TARGET_RADIUS:
						perfect = true
	if y != 0.0 or vy > 0.0:
		if ramped and not on:
			# Stay ballistic above the dip instead of following its contour.
			var next: Dictionary = track.samples[(track_index + 1) % track.samples.size()]
			var slope: float = (next.bowl - s.bowl) / C.SAMPLE_SPACING
			var depth: float = s.bowl + slope * along
			y += depth - _dip
			_dip = depth
			grade += slope
		y += vy * dt
		vy -= C.GRAVITY * dt
		# Under an elevated road there is only something to land on where the road is actually drawn. Over the open
		# air at either end of it, or when coming at it from underneath, the kart falls on down to the ground below.
		var no_road := false
		if s.get("high", false):
			var rows: Array = on.samples
			no_road = s.get("air", false) or (along < 0.0 and rows[maxi(branch_at - 1, 0)].get("air", false)) \
				or (along > 0.0 and not rows[mini(branch_at + 1, rows.size() - 1)].get("high", false)) or y < -C.DROP_STEP
		var floor_y: float = -on.lift if no_road else 0.0
		if y <= floor_y and vy <= 0.0:
			if no_road:  # down on the ground under the skyway: back on the lower level
				branch = -1
				surface -= on.lift
			y = 0.0
			vy = 0.0
			if landing_drifts:
				# A held trick or an early press cannot start a slide one tick later.
				_wait_release = input.drift and drift_dir == 0
			if ramped:
				_recovery = .12
				var payout: float = C.PERFECT_BOOST if perfect else C.LAND_BOOST_TIME
				if trick != 0 and trick_time >= C.TRICK_SECONDS and absf(lateral) <= half and impact <= 0.0:
					payout += C.TRICK_REWARD + profile.get("trick_bonus",0.0)
					tricks_landed += 1
					if landing_side != 0 and can_slide and not no_road:
						_begin_drift(landing_side)
						_wait_release = false
						landing_count += 1
				earn_boost(payout)
				if perfect:
					perfect_landings += 1
			landing_side = 0
			trick = 0
			trick_time = 0.0
			perfect = false
			ramped = false
			_dip = 0.0
	elif spring:
		vy = C.SKY_JUMP  # a skyway's spring pad
		speed = maxf(speed, C.SKY_LAUNCH_SPEED)
	elif launch:
		vy = C.JUMP_SPEED * clampf(speed / C.MAX_SPEED / C.JUMP_FULL_AT, .35, 1.0)
		ramped = true

	# The red spring plate just past the toaster. Missing the plate leaves
	# a continuous strip of road, and a slow kart cannot retrigger on landing.
	if branch != 0 or track.toaster < 0 or branch_at < track.toaster-2 or branch_at >= track.toaster+4:
		_toast_armed = true
	elif _toast_armed and branch_at >= track.toaster and y == 0.0 and vy == 0.0 and absf(lateral) < C.TOAST_HALF:
		if speed > 4.0 and sin(travel)*s.tx + cos(travel)*s.tz > .45:
			_toast_armed = false
			vy = C.TOAST_JUMP
			speed = maxf(42.0, speed)
			ramped = true

	# Treat Strips: the main road's, or the one half way along a branch.
	if y == 0.0:
		if on:
			if on.pad >= 0 and branch_at >= on.pad and branch_at < on.pad + C.PAD_SAMPLES and absf(lateral) < C.PAD_WIDTH / 2.0:
				if on.lift == 0.0 and branch_at <= on.pad+1 and speed > 10.0:
					vy = 12.0
				_strip_boost(track.samples.size()+branch)
		else:
			for p in track.pads:
				if track.in_zone(track_index, p.index, C.PAD_SAMPLES) and absf(lateral - track.pad_offset(p, race_time)) < C.PAD_WIDTH / 2.0:
					_strip_boost(p.index)

	if chain and (offroad or impact > 0 or (y == 0 and absf(lateral)>half)):
		chain.clear()

	# Progress round the lap, allowing for crossing the start line either way.
	var n: int = track.samples.size()
	var moved := track_index - before
	if moved > n / 2:
		moved -= n
	if moved < -n / 2:
		moved += n
	progress += moved


## Steering for a computer-driven kart: aim at a point further along its lane, steer back from the road's
## edges, swerve round moving hazards, and drift when the turn needed is sharp. Returns the same shape as player input.
func bot_input(time := -1.0) -> Dictionary:
	var n: int = track.samples.size()
	var ahead := clampi(roundi(speed * 0.23), 8, C.BOT_LOOK_AHEAD)
	if branch >= 0 and track.branches[branch].lift > 0.0:
		ahead = clampi(roundi(speed * .14), 5, 9)
	var lap := int(floor(progress / n))
	var on = track.branches[branch] if branch >= 0 else null
	var next = on  # the branch it is on, or the one it is about to enter
	if next == null and is_bot:
		for i in track.branches.size():
			var b: Dictionary = track.branches[i]
			# Bots take about half the branches, differently each lap: decided from the lane, the lap and the branch number.
			var takes: bool = (absi(roundi(lane * 10.0)) + lap + i) % 2 == 0
			if brain:
				takes = brain.takes(lap,i)
			var approach: bool = track_index < b.from and track_index + (C.BOT_PAD_AHEAD if b.lift > 0.0 else ahead) >= b.from
			if brain and brain.route_enabled(b):
				approach = track_index >= b.from-(24 if b.label=="Cupboard Cut" else ahead) and track_index <= b.from+8
			if takes and approach:
				next = b
				break
	var assisted: bool = brain != null and next != null and brain.route_enabled(next)
	var local_at := -1
	if assisted:
		ahead = clampi(roundi(speed*.23),8,16)
		local_at = branch_at if on else track_index-next.from
		if not on and local_at >= 0:
			# Once past the split, use the actual branch projection, not main-equivalent progress.
			var distance := INF
			for m in mini(20,next.samples.size()):
				var q: Dictionary = next.samples[m]
				var d: float = Vector2(x-q.x,z-q.z).length_squared()
				if d < distance:
					distance = d
					local_at = m
	var aim: Dictionary = track.samples[(track_index + ahead) % n]  # the sample being aimed at: on the main loop...
	if next:
		var j: int = local_at + ahead if assisted else (branch_at + ahead if on else track_index + ahead - next.from)  # ...or this far along the branch...
		aim = next.samples[j] if j < next.samples.size() and j >= 0 else track.samples[(next.to + maxi(0, j - next.samples.size())) % n]  # ...or back on the main loop past its end
		if assisted and j < 0:
			aim = track.samples[(track_index+ahead)%n]
		if assisted and next.label=="Cupboard Cut" and not on:
			if local_at < -9:
				aim = track.samples[mini(next.from-1,track_index+ahead)]
			else:
				aim = next.samples[clampi(j,3,9)]
		if next.lift > 0.0 and on == null:
			aim = next.samples[1]  # a skyway is entered by its spring pad, off to one side: drive straight at it
	var wide: float = next.width if next else track.width
	var my_lane: float = 0.0 if next and next.lift > 0.0 else lane * wide / track.width  # squeezed in on narrow roads; dead centre on a skyway
	if brain and next:
		my_lane *= .5
	if assisted:
		my_lane *= .7
		if next.label=="Cupboard Cut" and not on and local_at < -9:
			my_lane = -6.0
	if passing and not next:
		my_lane = brain.line if brain else passing.bot_lane(my_lane)
	var diff := wrapf(atan2(aim.x + aim.nx * my_lane - x, aim.z + aim.nz * my_lane - z) - heading, -PI, PI)
	var local_lateral := lateral
	if assisted and not on:
		wide = track.width
		if local_at >= 0:
			local_lateral = lateral
	var off: float = (local_lateral - my_lane) / (wide / 2.0)  # how far from its lane, as a share of half the road
	var away := signf(off) * maxf(0.0, absf(off) - C.BOT_EDGE_FROM) * C.BOT_EDGE_GAIN
	if assisted and next.label=="Cupboard Cut" and not on and local_at>=-5:
		away = 0.0
	# Swerve round a moving hazard that is close ahead and in the way (only when told the time, which says where they are).
	var dodge := 0.0
	if time >= 0.0 and branch < 0:
		var forward := Vector2(sin(heading), cos(heading))
		for h in track.hazards:
			if h.is_zone:
				continue
			var to: Vector2 = track.mover_at(h, time) - Vector2(x, z)
			var ahead_by := to.dot(forward)
			var right_by := -to.x * forward.y + to.y * forward.x
			if ahead_by > 0.0 and ahead_by < C.BOT_DODGE_AHEAD and absf(right_by) < h.size / 2.0 + C.KART_RADIUS + 1.0:
				dodge = -C.BOT_DODGE if right_by >= 0.0 else C.BOT_DODGE  # steer to the side it is not on
	if brain and y == 0 and not ramped and (not next or on and on.lift <= 0.0):
		# Start countersteering before a fast slide reaches the edge.
		var road: Dictionary = on.samples[branch_at] if on else track.samples[track_index]
		var across: float = speed*(sin(travel)*road.nx + cos(travel)*road.nz)
		var projected := lateral + across*.55
		if absf(projected)>wide*.36 and absf(projected)>absf(lateral):
			away += signf(projected)*minf(.85,(absf(projected)-wide*.36)*.13)
	var wheel := clampf(-diff * C.BOT_STEER_GAIN + away + dodge, -1.0, 1.0)
	var drift: bool = signf(wheel) == drift_dir if drift_dir != 0 else absf(diff) > (brain.drift_angle if brain else C.BOT_DRIFT_ANGLE)
	# Brake into hairpins, then accelerate through the exit. Never brake into a jump.
	var brake := false
	if not next and y == 0.0 and speed > 34.0:
		var safe := INF
		for distance in [3, 7, 11, 15, 20]:
			var curvature: float = track.samples[(track_index + distance) % n].curvature
			var bend_speed := 1.04 * turn_mult / maxf(0.001, curvature)
			safe = minf(safe, sqrt(bend_speed * bend_speed + 2.0 * C.BRAKE_DECEL * C.SAMPLE_SPACING * (distance - 3)))
		brake = speed > safe and not track.jumps.any(func(j): return posmod(j - track_index, n) < 24)
		if brake:
			drift = false
	if assisted and y == 0.0 and speed > 34.0:
		# Estimate curvature on the branch from tangent changes. Do not alter physics.
		var safe := INF
		for d in [3,6,10,15]:
			var j: int = local_at+d
			if j < 1 or j+1 >= next.samples.size():
				continue
			var a: Dictionary = next.samples[j-1]
			var b: Dictionary = next.samples[j+1]
			var curv: float = absf(atan2(a.tx*b.tz-a.tz*b.tx,a.tx*b.tx+a.tz*b.tz))/(2*C.SAMPLE_SPACING)
			var bend_speed := 1.12*turn_mult/maxf(.001,curv)
			safe = minf(safe,sqrt(bend_speed*bend_speed+2*C.BRAKE_DECEL*C.SAMPLE_SPACING*(d-2)))
		if speed > safe or (next.label == "Cupboard Cut" and local_at < 5 and absf(diff)>.28 and speed>59.0):
			brake = true
			drift = false
	if assisted and next.label=="Cupboard Cut" and local_at < 11 and y == 0.0:
		drift = false
		if speed > sqrt(pow(40.0*turn_mult,2)+2.0*C.BRAKE_DECEL*maxf(0.,-local_at*C.SAMPLE_SPACING-12.)):
			brake = true
	if assisted and next.label=="Cupboard Cut" and on and next.samples.size()-local_at <= 10 and y == 0.0:
		drift = false
		if speed > 44.0*turn_mult:
			brake = true
	if absf(off) > 0.85 and y == 0.0 and speed > 48.0 and not track.jumps.any(func(j): return posmod(j - track_index, n) < 24):
		brake = true
		drift = false
	if brain:
		if brain.yielding and y == 0.0:
			brake = true
			drift = false
		if ramped:
			drift = brain.cat in ["patches","mochi"] and landing_ready() and absf(wheel) > .14
		elif not next and y == 0.0:
			if brain.brake and not track.jumps.any(func(j): return posmod(j-track_index,n) < 24):
				brake = true
				drift = false
			elif brain.cat == "mochi" and drift_dir and charge_level(drift_time)>0 and absf(wheel)<.75:
				drift = false
			elif brain.cat == "patches" and drift_dir and exit_preview>.65 and charge_level(drift_time)>0:
				drift = false
		var trick_policy: bool = brain.cat in ["mochi","patches"] or profile.air > 1.3
		if (brain.experiment & 8) != 0 and brain.cat != "miso":
			trick_policy = true
			if ramped and brain.cat in ["nardy","biscuit","void"] and landing_ready() and absf(wheel)>.18:
				drift = true
			elif not next and not brake and y == 0.0 and vy == 0.0 and chain and chain.count > 0 and chain.count < 3 and drift_dir != 0 and charge_level(drift_time)>0 and absf(wheel)<.55 and absf(lateral)<track.width*.24:
				drift = false
		return { "steer": wheel, "brake": brake, "drift": drift, "trick": can_trick() and trick_policy }
	return { "steer": wheel, "brake": brake, "drift": drift }


## Moves the model to match the physics. dt is only used to smooth the leaning and to spin the wheels.
func draw(dt: float) -> void:
	var ease := 1.0 - exp(-10.0 * dt)
	position = Vector3(x, track.ground_y(x, z, track_index, branch) + y, z)
	var sample: Dictionary = track.samples[track_index] if branch < 0 else track.branches[branch].samples[branch_at]
	var roll := -atan(float(sample.slope)) if y == 0.0 else 0.0
	rotation = Vector3(lerp_angle(rotation.x, -atan(grade), ease), heading, lerp_angle(rotation.z, roll, ease))
	if _tail:
		_tail.rotation.y = lerpf(_tail.rotation.y, -steer * .21 + drift_dir * .14, 1.0 - exp(-5.0 * dt))
		_tail.rotation.x = lerpf(_tail.rotation.x, clampf(vy * .011, -.15, .14), ease)
	_body.rotation.y = stun_time * 14.0 if stun_time > 0.0 else lerpf(_body.rotation.y, -drift_dir * C.DRIFT_YAW, ease)  # spins while spun out
	_body.rotation.z = steer * C.BODY_ROLL + sin(impact*TAU)*impact*.10
	_rider.rotation.z = lerpf(_rider.rotation.z, sin(Time.get_ticks_msec() / 40.0) * 0.5 if stun_time > 0.0 else -steer * 0.3, ease)  # flails when spun out
	_rider.rotation.y = lerpf(_rider.rotation.y, -steer * 0.35, ease)
	# The cat bounces for joy after finishing on the podium, and droops if it did not.
	var cheer := absf(sin(Time.get_ticks_msec() / 110.0 + lane)) if finish_time >= 0.0 and place <= 3 else 0.0
	_rider.position.y = C.CAT_SEAT + cheer * 0.9
	_rider.rotation.x = lerpf(_rider.rotation.x, -0.22 if boost_time > 0.0 else (0.3 if finish_time >= 0.0 and place > 3 else 0.0), ease)
	# Rotate the whole vehicle around its centre of mass. The shadow stays
	# on the pavement and suspension travel is independent of wheel contact.
	var phase := smoothstep(0.0, 1.0, trick_time / C.TRICK_SECONDS)
	if trick >= 2:
		_pivot.rotation = Vector3(TAU*phase*(1 if trick==2 else -1), 0, 0)
	else:
		_pivot.rotation = Vector3(0, -trick*TAU*phase, -.32*trick*sin(PI*phase))
	var descent := _last_vy
	var landed := _was_air and y == 0.0
	if landed:
		_spring_v = clampf(_last_vy * .38, -9.0, -2.0)
	if landed or impact > _last_hit + .14:
		_puff.color = Color("fff0bd") if landed else Color("ffb55d")
		_puff.restart()
		_puff.emitting = true
	_last_hit = impact
	_was_air = y != 0.0
	_last_vy = vy
	# Semi-implicit spring in short steps for slow phones.
	var remaining := minf(dt, .1)
	while remaining > 0.0:
		var h := minf(remaining, 1.0/120.0)
		_spring_v -= (360.0*profile.get("spring",1.0)*_spring_y + 17.0*_spring_v) * h
		_spring_y += _spring_v*h
		remaining -= h
	var catch_phase := 1.0 - exit_time / C.EXIT_SECONDS
	_chassis.position.y = _spring_y - .105 * exit_strength * sin(PI * catch_phase)
	var accel := (speed - _last_speed)/maxf(.001, dt)
	_last_speed = speed
	var pitch := clampf(-accel * .0016, -.068, .085) if y == 0.0 else clampf(-vy*.006, -.12, .13)
	_chassis.rotation.x = lerpf(_chassis.rotation.x, pitch, ease)
	var level := charge_level(drift_time)
	var catching := exit_time > 0.0 and y == 0.0
	for spray in _sprays:
		spray.emitting = catching or (drift_dir != 0 and level > 0 and y == 0.0)
		if spray.emitting:
			var side := signf(spray.position.x)
			spray.direction = Vector3(-side, .42, -.66) if catching else Vector3(side*.7,.64,-1)
			var colour_level := exit_level if catching else level
			spray.color = C.SPARK_COLORS[colour_level]
			spray.initial_velocity_max = 6.0 + 2.0*colour_level

	# Smoke: white while drifting, then blue and orange as the boost charges; dust off-road; exhaust when boosting.
	_smoke.emitting = y == 0.0 and absf(speed) > 6.0 and (drift_dir != 0 or offroad or boost_time > 0.0)
	if drift_dir != 0:
		_smoke.color = C.SPARK_COLORS[charge_level(drift_time)]
	elif boost_time > 0.0:
		_smoke.color = Color("ffd23f")
	else:
		_smoke.color = track.shoulder_color
	_shadow.position.y = 0.08 - maxf(y, 0.0)  # stays on the road while the kart is in the air
	_shadow.scale = Vector3.ONE * (1.0 / (1.0 + maxf(y, 0.0) * 0.08))
	_flame.visible = boost_time > 0.0
	_flame.scale = Vector3.ONE * (0.8 + 0.4 * randf())  # flicker
	if feedback:
		feedback.draw(self,dt,landed,descent)
	_shield.visible = shield_time > 0.0
	_dot.visible = laser_time > 0.0
	_confetti.emitting = finish_time >= 0.0 and place <= 3
	for w in _wheels:
		w[1].rotation.x += speed / C.WHEEL_RADIUS * dt
		if w[2]:
			w[0].rotation.y = -steer * C.WHEEL_STEER * profile.get("lock",1.0)


## Builds the model: kart body, the cat sitting in it, and four wheels that spin and steer.
func _build(cat_id: String, kart_id: String) -> void:
	_pivot = Node3D.new()
	_pivot.position.y = 1.6
	add_child(_pivot)
	_body = Node3D.new()
	_body.position.y = -1.6
	_pivot.add_child(_body)
	_chassis = Node3D.new()
	_body.add_child(_chassis)
	var shell := Models.fitted("kart-" + kart_id, C.KART_LENGTH, "z")
	shell.position.y = C.KART_CLEARANCE
	_chassis.add_child(shell)
	_rider = Node3D.new()
	_rider.position.y = C.CAT_SEAT
	_chassis.add_child(_rider)
	_rider.add_child(Models.fitted("cat-" + cat_id, C.CAT_HEIGHT, "y"))
	_tail = _rider.find_child("Tail", true, false)
	# Extras that show the kart's state.
	_shadow = _part(CylinderMesh.new(), Color(0, 0, 0, 0.28), self)
	_shadow.mesh.top_radius = 1.9
	_shadow.mesh.bottom_radius = 1.9
	_shadow.mesh.height = 0.02
	_flame = _part(CylinderMesh.new(), Color("ffd23f"), _body)
	_flame.mesh.top_radius = 0.0
	_flame.mesh.bottom_radius = 0.5
	_flame.mesh.height = 1.8
	_flame.position = Vector3(0.0, 1.0, -2.6)
	_flame.rotation.x = -PI / 2.0  # points backwards
	_shield = _part(SphereMesh.new(), Color(0.79, 0.6, 0.36, 0.35), self)
	_shield.mesh.radius = 2.6
	_shield.mesh.height = 5.2
	_shield.position.y = 1.4
	_dot = _part(SphereMesh.new(), Color("ff1744"), self)
	_dot.mesh.radius = 0.35
	_dot.mesh.height = 0.7
	_dot.position = Vector3(0.0, 0.3, 5.0)
	_confetti = CPUParticles3D.new()
	_confetti.position.y = 2.0
	_confetti.amount = 40
	_confetti.lifetime = 1.2
	_confetti.emitting = false
	_confetti.direction = Vector3.UP
	_confetti.spread = 50.0
	_confetti.initial_velocity_min = 5.0
	_confetti.initial_velocity_max = 9.0
	_confetti.gravity = Vector3(0, -12.0, 0)
	_confetti.hue_variation_min = -1.0
	_confetti.hue_variation_max = 1.0
	_confetti.color = Color("ff6f61")
	var bit := BoxMesh.new()
	bit.size = Vector3(0.25, 0.25, 0.05)
	var paper := StandardMaterial3D.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.vertex_color_use_as_albedo = true
	bit.material = paper
	_confetti.mesh = bit
	add_child(_confetti)
	_smoke = CPUParticles3D.new()
	_smoke.position = Vector3(0.0, 0.4, -1.9)
	_smoke.amount = 17
	_smoke.lifetime = 0.30
	_smoke.local_coords = false
	_smoke.emitting = false
	_smoke.direction = Vector3.UP
	_smoke.spread = 60.0
	_smoke.initial_velocity_min = 1.0
	_smoke.initial_velocity_max = 2.5
	_smoke.gravity = Vector3.ZERO
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_smoke.emission_box_extents = Vector3(1.3, 0.1, 0.2)
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.0
	var fade := Curve.new()  # each puff swells a little, then shrinks away
	fade.add_point(Vector2(0.0, 0.6))
	fade.add_point(Vector2(0.3, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	_smoke.scale_amount_curve = fade
	var ball := SphereMesh.new()
	ball.radius = 0.28
	ball.height = 0.56
	ball.radial_segments = 8
	ball.rings = 4
	var puff := StandardMaterial3D.new()
	puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.vertex_color_use_as_albedo = true
	ball.material = puff
	_smoke.mesh = ball
	add_child(_smoke)
	_puff = _smoke.duplicate()
	_puff.one_shot = true
	_puff.explosiveness = .96
	_puff.amount = 15
	_puff.position.z = -.6
	_puff.lifetime = .32
	_puff.initial_velocity_min = 3.0
	_puff.initial_velocity_max = 7.0
	_puff.spread = 83.0
	add_child(_puff)
	var spark := BoxMesh.new()
	spark.size = Vector3(.076, .076, .42)
	spark.material = paper
	for side in [-1, 1]:
		var spray := CPUParticles3D.new()
		spray.emitting = false
		spray.mesh = spark
		spray.local_coords = true
		spray.position = Vector3(side*1.45,.23,-1.35)
		spray.amount = 13
		spray.lifetime = .26
		spray.spread = 25.0
		spray.gravity = Vector3(0,-24,0)
		spray.direction = Vector3(side*.7,.64,-1)
		spray.initial_velocity_min = 5.0
		spray.initial_velocity_max = 9.0
		spray.scale_amount_curve = fade
		_body.add_child(spray)
		_sprays.append(spray)
	var wheel_scene := preload("res://models/wheel-tour.glb")
	for side in [-1.0, 1.0]:
		for end in [1.0, -1.0]:
			var steer_node := Node3D.new()
			steer_node.position = Vector3(side * 1.4, C.WHEEL_RADIUS, end * 1.2)
			_body.add_child(steer_node)
			var spin := Node3D.new()
			steer_node.add_child(spin)
			var wheel := wheel_scene.instantiate()
			Models._toon(wheel)
			spin.add_child(wheel)
			_wheels.append([steer_node, spin, end > 0.0])


## Adds a plain unshaded shape (optionally see-through) to a parent and returns it.
func _part(mesh: PrimitiveMesh, color: Color, parent: Node3D) -> MeshInstance3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = color
	if color.a < 1.0:
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = look
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.visible = color.a < 0.3  # only the shadow shows from the start; the rest are switched on by draw()
	parent.add_child(node)
	return node
