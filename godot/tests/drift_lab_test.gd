extends SceneTree
## Compare identical wheel inputs from the Kitchen fork, then drive full trials.
const Kart = preload("res://scripts/kart.gd")
const Lab = preload("res://scripts/drift_lab.gd")
const Race = preload("res://scripts/race.gd")
const C = preload("res://scripts/config.gd")
const IDLE := {"steer":0., "brake":false, "drift":false}
var track
var failed := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ",label)
		failed += 1


func _init() -> void:
	seed(243)
	track = load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	for fps in [20, 60]:
		for id in C.KARTS:
			var classic := fork(id, fps, false, 1.0)
			var precision := fork(id, fps, true, 1.0)
			var long_exit := fork(id, fps, true, 0.0)
			var gain := classic - precision
			print("%s at %d fps   %.2f m inside Classic   %.2f m inside centred release" % [id, fps, gain, long_exit-precision])
			check(gain >= 1.0 and gain <= 2.0, id + " line change")
			var max_gap := 2.25 if id=="can" and fps==20 else 2.1  # long slide plus 0.12 s extra on blue
			check(long_exit-precision > 1.0 and long_exit-precision < max_gap, id + " two exits")
		releases(fps)
		check(straight(fps, 0.0) > straight(fps, 1.0), "full boost carries farther on the straight")
	compare()
	for id in C.KARTS:
		full_run(id)
	track.free()
	print(failed," Drift Lab failures")
	quit(int(failed>0))


func fork(id: String, fps: int, enabled: bool, wheel: float) -> float:
	var k := Kart.new()
	k.setup(track, "nardy", id, track.branches[0].from-10, 5.0, false)
	k.precision_exits = enabled
	k.speed = 55.0
	k.turn_mult = 1.0 + (k.profile.handling-3)*C.HANDLING_PER_STAT
	k.speed_mult = C.speed_factor(k.profile)
	for i in roundi(.55*fps):
		k.step({"steer":1., "drift":true, "brake":false}, 1.0/fps)
	var start := Vector2(k.x,k.z)
	var across := Vector2(cos(k.travel),-sin(k.travel))
	check(k.charge_level(k.drift_time) == 1, id+" blue charge")
	for i in roundi(.4*fps):
		var heading := k.heading
		k.step({"steer":wheel if i==0 else 0., "drift":false, "brake":false}, 1.0/fps)
		check(absf(k.heading-heading) < 1.7/fps and not k.offroad, id+" controlled exit")
	var offset := (Vector2(k.x,k.z)-start).dot(across)
	check(k.tight_exits == int(enabled and wheel>0) and k.exit_time == 0.0, id+" grip duration")
	k.free()
	return offset


func releases(fps: int) -> void:
	var dt := 1.0/fps
	for side in [-1, 1]:
		for tier in 3:
			for pressure in [-1., 0., .5, .675, .85, 1.]:
				var k := Kart.new()
				k.setup(track,"nardy","box",0,0,false)
				k.precision_exits = true
				k.speed = 50.0
				for tick in roundi(.3*fps):
					k.step({"steer":float(side), "drift":true, "brake":false},dt)
				k.drift_time = C.DRIFT_CHARGE_TIMES[tier]
				k.step({"steer":pressure*side, "drift":false, "brake":false},dt)
				var fraction := smoothstep(.5,.85,pressure)
				var expected: float = C.PURR_BOOST_TIME[tier]*(1.-.25*fraction)
				check(is_equal_approx(k.boost_time+dt,expected), "tier %d at %.3f" % [tier,pressure])
				check(k.tight_exits+k.long_exits == 1 and k.exit_level == tier+1, "one payout")
				k.free()
	for condition in ["air","offroad","stun","no charge","existing boost","twitch"]:
		var k := Kart.new()
		k.setup(track,"nardy","box",0,0,false)
		k.precision_exits = true
		k.speed = 50.0
		k.drift_dir = 1
		k.drift_time = .6
		k._exit_pressure = 1.0
		match condition:
			"air": k.y = 2.0
			"offroad": k.offroad = true
			"stun": k.stun_time = .5
			"no charge": k.drift_time = .1
			"existing boost": k.boost_time = 1.5
			"twitch": k._exit_pressure = 0.0
		k.step({"steer":1., "drift":false, "brake":false},dt)
		if condition == "existing boost":
			check(is_equal_approx(k.boost_time,1.5-dt), "preserve stronger boost")
		else:
			check(k.exit_time == 0 and k.tight_exits == 0, condition)
		k.free()


# Both karts have already straightened out. At equal charge, buying more
# grip should cost distance when there is no corner left to take.
func straight(fps: int, wheel: float) -> float:
	var k := Kart.new()
	k.setup(track,"nardy","box",0,0,false)
	k.speed = C.MAX_SPEED
	k.precision_exits = true
	k._exit_pressure = 1.0
	k.drift_dir = 1
	k.drift_time = 1.2
	var start := Vector2(k.x,k.z)
	var forward := Vector2(sin(k.heading),cos(k.heading))
	for tick in fps:
		k.step({"steer":wheel if tick==0 else 0., "brake":false, "drift":false},1.0/fps)
	var distance := (Vector2(k.x,k.z)-start).dot(forward)
	k.free()
	return distance


func compare() -> void:
	var k := Kart.new()
	k.setup(track,"nardy","box",0,0,false)
	var lab := Lab.new()
	var b: Dictionary = track.branches[0]
	for spec in [[Lab.Mode.CLASSIC,"box",0], [Lab.Mode.PRECISION,"box",-1],
			[Lab.Mode.PRECISION,"sink",0], [Lab.Mode.PRECISION,"box",0]]:
		lab.begin(spec[0],spec[1])
		k.progress = b.from-12
		lab.observe(k,1.0)
		k.progress = b.from+20
		k.branch = spec[2]
		lab.observe(k,2.0)
		k.progress = b.to+8
		k.branch = -1
		var result := lab.observe(k,5.0)
		var matched: bool = spec[0]==Lab.Mode.PRECISION and spec[1]=="box" and spec[2]==0
		check(result.contains("vs Classic") == matched, "same kart and route only")
		check(lab.observe(k,5.1).is_empty(), "one split per lap")
	k.free()


func full_run(id: String) -> void:
	var r := Race.new()
	r.setup_trial(track,"nardy",id,false)
	var k = r.karts[0]
	var lab := Lab.new()
	lab.begin(Lab.Mode.PRECISION,id)
	k.precision_exits = true
	k.is_bot = true
	r.countdown = 0
	while k.finish_time < 0.0 and r.time<270.:
		r.step(IDLE,1.0/30)
		lab.observe(k,r.time)
	check(r.splits.size()==C.LAPS and lab.sectors.size()==C.LAPS, id+" three laps")
	print(id, "  ",lab.sectors)
	r.free()
