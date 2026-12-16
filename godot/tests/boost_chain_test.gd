extends SceneTree
## Compare the Kitchen opening and isolated coasting at both phone tick rates.
const C = preload("res://scripts/config.gd")
const Race = preload("res://scripts/race.gd")
const Chain = preload("res://scripts/boost_chain.gd")
const Kart = preload("res://scripts/kart.gd")
var track
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ",label)
		failures += 1


func _init() -> void:
	track = load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	for fps in [20,60]:
		var base := coast(fps,false,0.0)
		var smooth := coast(fps,true,0.0)
		var hard := coast(fps,true,1.0)
		print("Speed after 0.6 s at %d fps in km/h, base %.1f, smooth %.1f, hard %.1f" % [fps,base,smooth,hard])
		check(smooth > base+14.0 and smooth < base+23.0 and smooth > hard+11.0,"coasting reward")
		for id in C.KARTS:
			opening(id,fps)
		bounds(fps)
		remote_draft(fps)
	track.free()
	print(failures," boost failures")
	quit(int(failures>0))


func coast(fps: int, enabled: bool, wheel: float) -> float:
	var k := Kart.new()
	k.setup(track,"nardy","box",track.samples.size()-23,0,false)
	if enabled:
		k.chain = Chain.new()
	k.speed = C.MAX_SPEED*C.BOOST_SPEED_MULT
	k.earn_boost(.5)
	while k.boost_time > 0:
		k.step({"steer":0.0,"drift":false,"brake":false},1.0/fps)
	for i in roundi(.6*fps):
		k.step({"steer":wheel,"drift":false,"brake":false},1.0/fps)
	var result := k.speed * 3.6
	check(result <= C.MAX_SPEED*C.BOOST_SPEED_MULT*3.6+1,"no extra top speed")
	k.free()
	return result


func opening(id: String, fps: int) -> void:
	var r := Race.new()
	r.setup_trial(track,"nardy",id,false)
	r.countdown = 0
	var k = r.karts[0]
	check(k.chain!=null,"trial uses standard chains")
	var first := -1.0
	var started := false
	for i in range(12*fps):
		var direction := 0.0
		var drift := false
		if k.landing_ready():
			direction = .55
			drift = true
		elif k.landing_count>0:
			if first < 0:
				direction = .23
				drift = k.drift_time < .54
				if not drift:
					first = r.time
			elif r.time-first > .26:
				started = true
				direction = .38 if k.drift_time<.15 else .08
				drift = k.drift_time < .57
			else:
				direction = k.bot_input().steer
		r.step({"steer":direction,"drift":drift,"brake":false,"trick":k.can_trick()},1.0/fps)
		if started and not drift:
			break
	var tag := "%s at %d fps" % [id,fps]
	check(k.landing_count==1 and k.tricks_landed==1,"one landing "+tag)
	check(k.chain.best==3 and k.chain.links==2 and not k.offroad,"two blue releases "+tag)
	check(is_equal_approx(k.chain.bonus_time,.48),"capped bonus "+tag)
	r.free()


func bounds(fps: int) -> void:
	var dt := 1.0/fps
	var k := Kart.new()
	k.setup(track,"nardy","box",track.samples.size()-25,0,false)
	k.chain = Chain.new()
	k.speed = 55
	for i in fps:
		k._strip_boost(12)
	check(k.chain.count==1 and k.chain.links==0,"one award per strip")
	k.boost_time = 0
	for i in fps:
		k.step({"steer":0.0,"brake":false,"drift":false},dt)
	check(k.chain.count==1,"grace period")
	k.earn_boost(.54)
	check(k.chain.count==2 and is_equal_approx(k.boost_time,.72),"second link in grace")
	k.earn_boost(2.0)
	check(is_equal_approx(k.boost_time,Chain.CAP),"duration ceiling")
	for i in 10:
		k.earn_boost(.54)
	check(k.chain.count==3 and k.chain.links==2 and is_equal_approx(k.boost_time,Chain.CAP),"no runaway stacking")
	k.boost_time = 0
	for i in roundi(1.2*fps):
		k.step({"steer":0.0,"brake":false,"drift":false},dt)
	check(k.chain.count==0,"timeout")
	k.earn_boost(.6)
	for i in roundi(.2*fps):
		k.step({"steer":0.0,"brake":true,"drift":false},dt)
	check(k.chain.count==0,"braking drops the chain")
	k.step({"steer":0.0,"brake":false,"drift":false},dt)
	for field in ["offroad","impact","stun_time"]:
		k.earn_boost(.6)
		check(k.chain.count==1,"fresh start "+field)
		k.set(field,true if field=="offroad" else 1.0)
		k.step({"steer":0.0,"brake":false,"drift":false},dt)
		check(k.chain.count==0,"reset "+field)
		k.set(field,false if field=="offroad" else 0.0)
	k.free()


func remote_draft(fps: int) -> void:
	var r := Race.new()
	r.setup(track,"nardy","box",false)
	r.countdown = 0
	r.authority = false
	var k = r.karts[0]
	for other in r.karts.slice(1):
		other.remote = true
		other.speed = 0.0
	var rival = r.karts[1]
	k.speed = 52
	rival.speed = 52
	rival.travel = k.travel
	rival.x = k.x+12*sin(k.travel)
	rival.z = k.z+12*cos(k.travel)
	for i in roundi(.9*fps):
		r.step({"steer":0.0,"brake":false,"drift":false},1.0/fps)
	check(k.passing.window>0 and not r.rolling and rival.passing.charges==0,"local draft in a friend room")
	r.apply_snapshot(r.snapshot())
	check(k.passing.window>0,"snapshot preserves local window")
	for i in roundi(.5*fps):
		r.step({"steer":.82,"brake":false,"drift":false},1.0/fps)
	check(k.passing.shots==1 and k.boost_time>0,"local Slingshot payout")
	r.free()
