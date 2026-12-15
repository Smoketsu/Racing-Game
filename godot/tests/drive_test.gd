extends SceneTree
## Deterministic handling and Kitchen route checks, independent of graphics.
const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")
const Race = preload("res://scripts/race.gd")
const DT := 1.0/60.0
var track
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("ok   " if ok else "FAIL ", label)


func _init() -> void:
	track = load("res://tracks/kitchen.tscn").instantiate()
	root.add_child(track)
	track.build()
	# Both edges of the banked catch lane must fit inside the gold hoop.
	for j in track.jumps:
		var mid: Dictionary = track.samples[j+C.RAMP_SAMPLES+C.RUNWAY_SAMPLES/2]
		for side in [-1,1]:
			var x: float = side * (track.width*.5 + C.KART_RADIUS)
			check(Vector2(x,9+x*mid.slope).length() < track.hoop_radius-1.3,
				"clear landing edge at ramp %d, side %d" % [j,side])
	for tier in 3:
		var k := Kart.new()
		k.setup(track,"nardy","box",track.samples.size()-7,8,false)
		k.speed = 29
		k.step(input_for(.8,true),DT)
		for tick in 190:
			if Kart.charge_level(k.drift_time) == tier+1:
				break
			k.step(input_for(-1,true),DT)
		k.step(input_for(),DT)
		check(is_equal_approx(k.boost_time,C.PURR_BOOST_TIME[tier]-DT),"drift release tier %d" % (tier+1))
		k.free()
	for dir in [0,1,-1]:
		jump(dir,false)
		jump(dir,false,1.0/20.0)
	jump(0,true)
	toaster(0)
	toaster(9.1)
	check(impact_speed(.22) > impact_speed(1.45)+20,"scrape retains more speed than direct impact")
	draft()
	track.free()
	print(failures," handling failures")
	quit(int(failures>0))


func input_for(steer := 0.0, drift := false) -> Dictionary:
	return {"steer":steer,"brake":false,"drift":drift}


func impact_speed(angle: float) -> float:
	var k := Kart.new()
	k.setup(track,"nardy","box",2,track.width*.5+C.OFFROAD_MARGIN-C.KART_RADIUS-.04,false)
	k.heading += angle
	k.travel = k.heading
	k.speed = 55
	k.step(input_for(),DT)
	var retained := k.speed
	check(k.impact>0,"wall feedback")
	k.free()
	return retained


func jump(dir: int, held: bool, dt := DT) -> void:
	var k := Kart.new()
	k.setup(track,"nardy","box",track.jumps[0]-5,0,false)
	k.speed = 54
	var stunt := 0
	var flew := false
	for tick in 200:
		var tap := k.can_trick() and k.y>1 and not held
		k.step(input_for(dir*.6 if tap else 0.0,held or tap),dt)
		if k.trick:
			stunt = k.trick
		if k.ramped:
			flew = true
		elif flew:
			break
	if held:
		check(flew and not stunt and k.tricks_landed==0,"holding through takeoff never triggers a trick")
	else:
		var expected: float = (C.PERFECT_BOOST if k.perfect_landings else C.LAND_BOOST_TIME) + C.TRICK_REWARD
		check(stunt==(2 if dir==0 else dir) and k.tricks_landed==1 and is_equal_approx(k.boost_time,expected),
			"one trick and one landing payout, direction %d at %d fps" % [dir,roundi(1.0/dt)])
	k.free()


func toaster(side: float) -> void:
	var k := Kart.new()
	var at: int = track.toaster-1
	var s: Dictionary = track.branches[0].samples[at]
	k.setup(track,"nardy","box",s.main,side,false)
	k.x = s.x + side*s.nx
	k.z = s.z + side*s.nz
	k.heading = atan2(s.tx,s.tz)
	k.travel = k.heading
	k.speed = 47
	k.branch = 0
	k.branch_at = at
	var count := 0
	for tick in 160:
		var up := k.ramped
		var controls := k.bot_input() if side==0 else input_for()
		controls.drift = false
		controls.trick = k.can_trick()
		k.step(controls,DT)
		if not up and k.ramped:
			count += 1
		if count and not k.ramped or (side!=0 and k.branch_at>=at+6):
			break
	if side==0:
		check(count==1 and k.tricks_landed==1,"toaster launches and pays out on landing")
	else:
		check(count==0 and k.branch_at>=at+6,"paved lane next to the plate")
	k.free()


func draft() -> void:
	var race := Race.new()
	race.setup(track,"nardy","box",false)
	var k = race.karts[0]
	var leader = race.karts[1]
	leader.travel = k.travel
	leader.x = k.x+12*sin(k.travel)
	leader.z = k.z+12*cos(k.travel)
	k.speed = 45
	leader.speed = 45
	leader.branch = 0
	for i in 70:
		k.passing.step(k,race.karts,DT)
	check(k.draft==0 and k.draft_boosts==0,"parallel branch excluded")
	leader.branch = -1
	for i in 60:
		k.passing.step(k,race.karts,DT)
	check(k.passing.window>0 and k.boost_time==0,"same-lane draft waits for a pass")
	for i in 36:
		k.passing.step(k,race.karts,DT)
	check(k.draft_boosts==1 and k.passing.assists==1,"holding the line earns the soft boost")
	leader.trick = -1
	leader.trick_time = .41
	var state := race.snapshot()
	leader.trick = 0
	leader.trick_time = 0
	race.apply_snapshot(state)
	check(leader.trick==-1 and is_equal_approx(leader.trick_time,.41),"remote spin phase")
	race.free()
