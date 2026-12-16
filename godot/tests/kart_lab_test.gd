extends SceneTree
const C = preload("res://scripts/config.gd")
const Race = preload("res://scripts/race.gd")
const Main = preload("res://scripts/main.gd")
const Lab = preload("res://scripts/kart_lab.gd")
const IDLE := {"steer":0.0,"brake":false,"drift":false}
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ",label)
		failures += 1


func _init() -> void:
	seed(331)
	for id in Main.track_ids():
		var track = load("res://tracks/"+id+".tscn").instantiate()
		track.build()
		var r := Race.new()
		r.setup(track,"nardy","box",false)
		var k = r.karts[0]
		check(not r.rolling and r.karts.filter(func(o): return o.feedback!=null).size()==1,id+" local feedback")
		check(k.feedback.FLOORS[id].size()==track.branches.size()+1,id+" all surfaces")
		r.free()
		r = Race.new()
		r.setup_trial(track,"nardy","sink",false)
		check(r.karts[0].feedback!=null and r.karts[0].profile.coast==.56 and is_equal_approx(r.karts[0].skill,1.0256),id+" Sink in time trial")
		r.free()
		r = Race.new()
		r.setup(track,"nardy","basket",false)
		check(r.karts[0].profile.response==1.58 and is_equal_approx(r.karts[0].skill,.9872),id+" Basket in races")
		r.free()
		if id=="kitchen":
			for fps in [20,60]:
				compare(track,fps)
				specialists(track,fps)
			splits(track)
			client(track)
		track.free()
	print(failures," Kart Lab failures")
	quit(int(failures>0))


func compare(track, fps: int) -> void:
	var original: Dictionary = C.KART_INFO.duplicate(true)
	var steering := {}
	var coast := {}
	var dt := 1.0/fps
	for id in ["box","sink","basket"]:
		var r := Race.new()
		r.setup_trial(track,"nardy",id,false)
		var k = r.karts[0]
		check(r.trial and r.bags.is_empty() and r.karts.size()==1 and k.feedback!=null,"solo with Rush")
		k.speed = 76.
		k.speed_mult = k.skill
		k.earn_boost(.1)
		k.boost_time = 0
		for i in fps:
			k.step(IDLE,dt)
		coast[id] = k.speed
		for i in roundi(.10*fps):
			k.step({"brake":false,"steer":1.0,"drift":false},dt)
		steering[id] = k.steer
		k.step({"brake":true,"steer":0.0,"drift":false},dt)
		check(not k.chain.carrying,"brakes interrupt coasting")
		r.free()
	check(is_equal_approx(coast.box,69.28) and is_equal_approx(steering.box,.64),"Box remains the reference")
	check(steering.basket>steering.box and steering.box>steering.sink,"distinct steering")
	check(coast.sink>coast.box+2.0,"clean Sink exit carries speed")
	check(C.KART_INFO==original,"stock roster intact")
	print(fps," fps  steering after 100 ms ",steering,"  speed after 1 s ",coast)


func specialists(track, fps: int) -> void:
	var original: Dictionary = C.KART_INFO.duplicate(true)
	var dt := 1.0/fps
	for id in Lab.OPTIONS:
		var stock := Race.new()
		var proto := Race.new()
		stock.setup_trial(track,"nardy",id,false)
		proto.setup_kart_lab(track,"nardy",id,false)
		var base = stock.karts[0]
		var k = proto.karts[0]
		check(proto.trial and proto.bags.is_empty() and k.feedback!=null,id+" solo practice")
		check(base.profile==original[id] and base.chain.window==1.05,id+" standard unchanged")
		for driver in [k,base]:
			driver.speed = 49.0
			driver.speed_mult = driver.skill
		match id:
			"can":
				for tick in roundi(.6*fps):
					for driver in [k,base]:
						driver.step({"steer":.65,"drift":true,"brake":false},dt)
				check(absf(k.heading-k.travel)>absf(base.heading-base.travel),"longer slide")
				for driver in [k,base]:
					driver.step(IDLE,dt)
				check(is_equal_approx(k.boost_time-base.boost_time,.12),"blue drift bonus")
			"scratcher":
				check(k.profile.air>base.profile.air,"air control")
				base.setup(track,"nardy",id,track.jumps[0]-5,0,false)
				for key in ["x","z","heading","travel","track_index","lateral","speed","speed_mult"]:
					k.set(key,base.get(key))
				var late := false
				for tick in 4*fps:
					var tap: bool = k.ramped and k.trick==0 and k.air_remaining()<.84
					if tap:
						late = k.can_trick() and not base.can_trick()
					for driver in [k,base]:
						driver.step({"steer":0.0,"brake":false,"trick":tap,"drift":false},dt)
					if k.tricks_landed: break
				check(late and k.tricks_landed==1 and base.tricks_landed==0,"late trick still completes")
				var expected := C.PERFECT_BOOST if k.perfect_landings else C.LAND_BOOST_TIME
				check(is_equal_approx(k.boost_time,expected+C.TRICK_REWARD+.24),"one trick bonus")
			"litter":
				for tick in roundi(.4*fps):
					for driver in [k,base]:
						driver.step({"steer":.6,"drift":true,"brake":false},dt)
				check(k.drift_time>base.drift_time,"accelerated charge")
				for driver in [k,base]:
					driver.earn_boost(.54)
					driver.boost_time = 0
					for tick in roundi(1.15*fps):
						driver.chain.advance(driver,false,57.,dt)
					driver.earn_boost(.54)
				check(k.chain.count==2 and base.chain.count==1,"extended link window")
				for driver in [k,base]:
					driver.speed = 40.0
					driver.drift_dir = 0
					driver.step(IDLE,dt)
				check(k.speed>base.speed,"quicker boost pickup")
				k.item_boost(1.0)
				k.speed = 40.
				k.step(IDLE,dt)
				check(k.chain.count==0 and is_equal_approx(k.speed,40.+C.BOOST_ACCEL*dt),"item unaffected")
		stock.free()
		proto.free()
	check(C.KART_INFO==original,"no prototype changes to roster")


func splits(track) -> void:
	var lab := Lab.new()
	var k := {"track":track,"branch":-1,"progress":track.branches[0].to+8}
	lab.begin("can")
	check(not lab.observe(k,13.0).contains("vs"),"initial run")
	check(lab.observe(k,14.0).is_empty(),"one split per start")
	lab.begin("scratcher")
	k.branch = 0
	k.progress = track.branches[0].from+20
	lab.observe(k,9.0)
	k.branch = -1
	k.progress = track.branches[0].to+8
	check(not lab.observe(k,12.0).contains("vs"),"separate routes")
	lab.begin("litter")
	check(lab.observe(k,12.5).contains("-0.50 vs Sardine Can"),"same route comparison")
	lab.begin("can")
	lab.observe(k,15.0)
	check(lab.best["Main road"].can==13.0,"slower retry keeps best")


func client(track) -> void:
	var r := Race.new()
	var drivers := [{"cat":"oreo","kart":"sink","bot":false,"skill":1.0,"remote":true},
		{"cat":"nardy","kart":"box","bot":false,"skill":1.0,"remote":false}]
	r.setup_drivers(track,drivers,1,false)
	r.authority = false
	r.countdown = 0
	var k = r.karts[1]
	k.speed = 55.0
	r.step(IDLE,.02)
	check(r.karts[0].feedback==null and k.feedback!=null,"only client seat gets Rush")
	check(k.feedback.road==k.feedback.Surface.TILE,"client surface")
	var other = r.karts[0]
	other.travel = k.travel
	for ahead in [6.,-6.]:
		other.x = k.x+sin(k.travel)*ahead+cos(k.travel)*3.8
		other.z = k.z+cos(k.travel)*ahead-sin(k.travel)*3.8
		r.step(IDLE,.01)
	check(k.feedback.misses==1 and k.chain.grace==.35,"client can earn near misses")
	r.free()
