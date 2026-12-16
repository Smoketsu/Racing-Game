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
		check(r.karts[0].feedback!=null and not r.karts[0].profile.has("coast"),id+" standard time trial")
		r.free()
		if id=="kitchen":
			for fps in [20,60]:
				compare(track,fps)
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
	for id in ["box","sink","basket","stock"]:
		var r := Race.new()
		if id=="stock":
			r.setup_trial(track,"nardy","box",false)
		else:
			r.setup_kart_lab(track,"nardy",id,false)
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
	check(coast.box==coast.stock and steering.box==steering.stock,"Box remains the reference")
	check(steering.basket>steering.box and steering.box>steering.sink,"distinct steering")
	check(coast.sink>coast.box+2.0,"clean Sink exit carries speed")
	check(C.KART_INFO==original,"stock roster intact")
	print(fps," fps  steering after 100 ms ",steering,"  speed after 1 s ",coast)


func splits(track) -> void:
	var lab := Lab.new()
	var k := {"track":track,"branch":-1,"progress":track.branches[0].to+8}
	lab.begin("box")
	check(not lab.observe(k,13.0).contains("vs"),"initial run")
	check(lab.observe(k,14.0).is_empty(),"one split per start")
	lab.begin("sink")
	k.branch = 0
	k.progress = track.branches[0].from+20
	lab.observe(k,9.0)
	k.branch = -1
	k.progress = track.branches[0].to+8
	check(not lab.observe(k,12.0).contains("vs"),"separate routes")
	lab.begin("basket")
	check(lab.observe(k,12.5).contains("-0.50 vs Box"),"same route comparison")
	lab.begin("box")
	lab.observe(k,15.0)
	check(lab.best["Main road"].box==13.0,"slower retry keeps best")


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
