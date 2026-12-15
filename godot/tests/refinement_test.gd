extends SceneTree
## Kitchen practice, start timing, countersteering, backflips and bumper response.
const Race = preload("res://scripts/race.gd")
const Kart = preload("res://scripts/kart.gd")
const C = preload("res://scripts/config.gd")
const DT := 1.0/60.0
const IDLE := {"steer":0.0, "drift":false, "brake":false}
var track
var failed := 0


func check(ok: bool, label: String) -> void:
	print("ok   " if ok else "FAIL ",label)
	if not ok:
		failed += 1


func _init() -> void:
	seed(815)
	track = load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	for dt in [DT, .05]:
		start(dt, 1.3, 0)
		start(dt, .81, 1)
		start(dt, .25, 2)
		start(dt, -1, -1)
		backflip(dt)
	drift()
	check(is_equal_approx(turn_at(C.MAX_SPEED),turn_at(C.MAX_SPEED*C.BOOST_SPEED_MULT)),
		"full steering retained above top speed")
	bump()
	for id in C.KARTS:
		benchmark(id)
	track.free()
	print(failed, " refinement failures")
	quit(int(failed>0))


func start(dt: float, when: float, grade: int) -> void:
	var r := Race.new()
	r.setup_trial(track,"nardy","box",false)
	var k = r.karts[0]
	var tap := IDLE.duplicate()
	tap.launch = true
	while r.countdown>0:
		# Repeat the request to make sure the first tap locks the result.
		r.step(tap if r.countdown<=when else IDLE,dt)
	var still: bool = k.speed==0 and r.time==0
	r.step(IDLE,dt)
	var expected := maxf(0,C.START_BOOST[maxi(grade,0)]-dt)
	check(still and r.start_grade==grade and is_equal_approx(k.boost_time,expected),
		"launch %d at %d fps" % [grade,roundi(1/dt)])
	r.free()


func backflip(dt: float) -> void:
	var k := Kart.new()
	k.setup(track,"nardy","box",track.jumps[0]-5,0,false)
	k.speed = 53
	var saw := false
	for tick in 210:
		var controls := IDLE.duplicate()
		controls.trick = k.can_trick()
		controls.backflip = true
		k.step(controls,dt)
		saw = saw or k.trick==3
		if saw and not k.ramped:
			break
	check(saw and k.tricks_landed==1 and k.boost_time>=C.LAND_BOOST_TIME+C.TRICK_REWARD,
		"backflip and landing at %d fps" % roundi(1/dt))
	k.free()


func turn_at(speed: float) -> float:
	var k := Kart.new()
	k.setup(track,"nardy","box",1,0,false)
	k.speed = speed
	k.steer = 1
	var h := k.heading
	k.step({"steer":1.0,"brake":false,"drift":false},DT)
	var change := h - k.heading
	k.free()
	return change


func drift() -> void:
	var k := Kart.new()
	k.setup(track,"nardy","box",1,5,false)
	k.speed = 33
	var slide := {"steer":1., "brake":false, "drift":true}
	for i in 12:
		k.step(slide,DT)
	slide.steer = -1.
	for i in 20:
		k.step(slide,DT)
	var h := k.heading
	for i in 12:
		k.step(slide,DT)
	check(absf(k.heading-h)<.01 and k.drift_dir==1, "countersteering straightens a held drift")
	k.step(IDLE,DT)
	check(k.drift_dir==0 and absf(k.travel-h)<.13, "release retains the exit line")
	k.free()


func bump() -> void:
	var heavy := Kart.new()
	var light := Kart.new()
	heavy.setup(track,"nardy","sink",3,0,false)
	light.setup(track,"oreo","basket",3,0,false)
	light.remote = true
	var normal := Vector2(sin(heavy.travel),cos(heavy.travel))
	heavy.speed = 52
	light.speed = 39
	Race._bump(heavy,light,normal*2.8,2.8)
	check(heavy.recoil.dot(normal)<0 and light.recoil.dot(normal)>0 and heavy.recoil.length()<light.recoil.length(),
		"mass-weighted bumper response")
	check(light.nudges.size()==2 and light.nudges[0][0]=="recoil", "remote receives recoil and feedback")
	Race._bump(heavy,light,normal*2.8,2.8)
	check(light.nudges.size()==2,"no duplicate impact in sustained contact")
	heavy.free()
	light.free()


func benchmark(id: String) -> void:
	var r := Race.new()
	r.setup_trial(track,"nardy",id,false)
	var k = r.karts[0]
	k.is_bot = true
	r.countdown = 0
	while k.finish_time < 0 and r.time < 270:
		r.step(IDLE,1.0/30)
	var valid := r.karts.size()==1 and r.bags.is_empty() and r.splits.size()==C.LAPS
	for split in r.splits:
		valid = valid and split>15 and split<100
	check(valid, "%s three timed Kitchen laps %s" % [id,r.splits])
	r.free()
