extends SceneTree
## Exercise the actual Kitchen straight, ramp and toaster without a renderer.
const C = preload("res://scripts/config.gd")
const Race = preload("res://scripts/race.gd")
const Kart = preload("res://scripts/kart.gd")
const Main = preload("res://scripts/main.gd")
var errors := 0
var kitchen


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		print("FAIL ", label)


func _init() -> void:
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		track.build()
		for trial in [false, true]:
			var race := Race.new()
			if trial:
				race.setup_trial(track, "nardy", "box", false)
			else:
				race.setup(track, "nardy", "box", false)
			for k in race.karts:
				check(k.precision_exits and not k.passing and not k.landing_drifts, id+" defaults")
			race.free()
		track.free()
	kitchen = load("res://tracks/kitchen.tscn").instantiate()
	kitchen.build()
	for fps in [20, 60]:
		for instant in [true, false]:
			var passes := 0
			var bumps := 0
			for i in 10:
				var result := overtake(fps, instant, 1 if i%2 else -1, i)
				passes += result.x
				bumps += result.y
			print("Instant" if instant else "Slingshot", " at ", fps, " fps, 10 starts, ", passes, " passes, ", bumps, " rear contacts")
		overtake(fps, false, 0, 0)
		overtake(fps, false, 0, 0, true)
		for action in ["left","right","held","release","reverse","stun","straight","early","offroad","no trick"]:
			landing(fps,action,false)
		for action in ["straight","left","right"]:
			landing(fps,action,true)
	cancellations()
	kitchen.free()
	print(errors," Kitchen move failures")
	quit(int(errors>0))


func overtake(fps: int, instant: bool, side: int, index: int, bot := false) -> Vector2i:
	seed(243+index)
	var r := Race.new()
	r.setup_passing(kitchen,"nardy","box",instant,false)
	r.countdown = 0
	var k = r.karts[0]
	k.is_bot = bot
	var p = k.passing
	var ready := -1.0
	# Replay the same steering in both modes with five reaction delays on each side.
	for i in range(3*fps):
		var u := r.time-ready-.02*floori(index*.5)
		var wheel := 0.0
		if ready >= 0 and u > .1 and u < .48:
			wheel = .73*side
		elif ready >= 0 and u >= .48 and u < .88:
			wheel = -.73*side
		r.step({"steer":wheel,"drift":false,"brake":false},1.0/fps)
		if ready < 0 and p.charges:
			ready = r.time
	var label := "%d fps side %d run %d" % [fps,side,index]
	check(p.charges==1 and k.draft_boosts==1, "single payout "+label)
	if not instant:
		if side or bot:
			check(p.shots==1 and p.passes==1 and p.rear_hits==0, "clear pass "+label)
		else:
			check(p.assists==1 and p.shots==0, "gentle push "+label)
	var result := Vector2i(p.passes,p.rear_hits)
	r.free()
	return result


func cancellations() -> void:
	for reason in ["branch","air","stun","boost","offroad","bump","tiny steer"]:
		var r := Race.new()
		r.setup_passing(kitchen,"nardy","box",false,false)
		var k = r.karts[0]
		var p = k.passing
		for tick in 54:
			p.step(k,r.karts,1./60)
		check(p.window>0, "draft ready")
		match reason:
			"branch": r.karts[1].branch = 0
			"air": k.y = 1.0
			"stun": Race.hit(k,"stun")
			"boost": k.boost_time = .8
			"offroad": k.offroad = true
			"bump": p.contact(k,r.karts[1])
			"tiny steer": k.steer = .12
		for i in 42:
			p.step(k,r.karts,1./60)
		check(p.window==0 and p.shots==0 and p.assists==int(reason=="tiny steer"), reason)
		r.free()


func landing(fps: int, action: String, toaster: bool) -> void:
	var k := Kart.new()
	if toaster:
		var at: int = kitchen.toaster-1
		var sample: Dictionary = kitchen.branches[0].samples[at]
		k.setup(kitchen,"nardy","box",sample.main,0,false)
		k.x = sample.x
		k.z = sample.z
		k.heading = atan2(sample.tx,sample.tz)
		k.travel = k.heading
		k.branch = 0
		k.branch_at = at
		k.speed = 47
	else:
		k.setup(kitchen,"nardy","box",kitchen.jumps[0]-5,0,false)
		k.speed = 54
	k.landing_drifts = true
	var side := -1 if action=="left" else 1
	var ready := false
	var flew := false
	var held := false
	for i in 5*fps:
		var wheel := float(k.bot_input().steer) if toaster else 0.0
		if k.can_trick() and action!="no trick":
			held = true
		elif k.trick and action!="held" and not ready:
			held = action=="early" and k.vy<0 and k.air_remaining()<.35
		if k.landing_ready():
			wheel = side*.55
			held = action!="straight"
			if ready:
				match action:
					"offroad":
						var row: Dictionary = kitchen.samples[k.track_index]
						k.x = row.x + row.nx*(kitchen.width*.5+2)
						k.z = row.z + row.nz*(kitchen.width*.5+2)
					"release": held = false
					"stun": k.stun_time = .5
					"reverse": wheel = -.55
			ready = true
		k.step({"steer":wheel,"drift":held,"brake":false},1.0/fps)
		if k.ramped:
			flew = true
		elif flew:
			break
	var label := "%s at %d fps, toaster %s" % [action,fps,toaster]
	check(flew and not k.ramped and ready==(action!="no trick"),"window "+label)
	if action in ["left","right"]:
		var reward: float = (C.PERFECT_BOOST if k.perfect_landings else C.LAND_BOOST_TIME)+C.TRICK_REWARD
		check(k.landing_count==1 and k.drift_dir==side and k.drift_time==0,"slide "+label)
		check(k.tricks_landed==1 and is_equal_approx(k.boost_time,reward),"reward "+label)
	else:
		k.step({"steer":.55,"drift":held,"brake":false},1.0/fps)
		check(k.landing_count==0 and k.drift_dir==0,"no unintended slide "+label)
	if toaster:
		for i in 6*fps:
			if k.branch < 0 and k.track_index >= kitchen.branches[0].to+8:
				break
			var control := k.bot_input()
			# Toast Express turns right. Recover a wrong-way landing by
			# braking and steering back towards the curve.
			if action=="left" and i < fps*.55:
				control.drift = false
				control.brake = true
				control.steer = 1.0
			k.step(control,1.0/fps)
		check(k.branch<0 and k.track_index>=kitchen.branches[0].to+8 and not k.offroad,"shortcut rejoin "+label)
	k.free()
