extends SceneTree
## Slingshot and item interactions, the first Kitchen pass and burner edges.
const Race = preload("res://scripts/race.gd")
const C = preload("res://scripts/config.gd")
const FX = preload("res://scripts/speed_feedback.gd")
const Net = preload("res://scripts/net.gd")
var track
var errors := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		print("FAIL ",label)


func _init() -> void:
	track = load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	for fps in [20,60]:
		for side in [-1,1]:
			run_pass(fps,side,true)
			run_pass(fps,side,false)
		run_pass(fps,0,true)
		items(fps)
		motion(fps)
		for distance in [.3,1.4,-.2]:
			burner(fps,distance)
	clearance()
	network()
	track.free()
	print(errors," speed feedback failures")
	quit(int(errors>0))


func motion(fps: int) -> void:
	var fx := FX.new()
	var dt := 1.0/fps
	fx.motion(0.0,0,dt)
	check(fx.flow==0 and fx.travel_phase==0,"no streaks at rest")
	fx.motion(C.MAX_SPEED,0,0.0)
	var cruise := fx.flow
	fx.motion(75.0,1,0.0)
	check(fx.flow>cruise and cruise>0 and fx.kick==1.0,"boost onset")
	for i in fps:
		fx.motion(75.0,1,dt)
	check(is_equal_approx(fx.travel_phase,.75),"streak phase after 75 metres")
	check(fx.kick<.01,"sustained boost does not repeat the camera kick")
	fx.motion(75.0,2,dt)
	check(fx.kick==1.0,"second link kicks again")
	var held := fx.overdrive
	fx.motion(75.0,0,dt)
	check(held>.85 and fx.overdrive==held,"speed cues survive the end of boost")
	fx.motion(C.MAX_SPEED,0,dt)
	check(fx.overdrive==0 and fx.flow==cruise,"return to cruise")


func run_pass(fps: int, side: int, enhanced: bool) -> void:
	var r := Race.new()
	r.setup_speed(track,"nardy","box",enhanced,false)
	r.countdown = 0
	var k = r.karts[0]
	var ready := -1.0
	var amplitude := .55 if fps==20 else .50
	for i in range(3*fps):
		var u := r.time-ready
		var wheel := 0.0
		if ready>0 and u>.1 and u<.48:
			wheel = amplitude*side
		elif ready>0 and u>=.48 and u<.89:
			wheel = -amplitude*side
		r.step({"steer":wheel,"drift":false,"brake":false},1.0/fps)
		if ready<0 and k.passing.window>0:
			ready = r.time
	if side:
		var label := " at %d fps, side %d" % [fps,side]
		check(k.passing.passes==1 and k.passing.shots==1,"clean shot"+label)
		check(k.chain.count==1 and k.chain.links==0,"one Slingshot award"+label)
		if enhanced:
			check(k.feedback.misses==1 and k.chain.grace==.35,"extra link time"+label)
		else:
			check(not k.feedback and k.chain.grace==0,"normal comparison"+label)
		k.earn_boost(.54)
		check(k.chain.count==2 and k.chain.grace==0 and is_equal_approx(k.boost_time,.72),"link from Slingshot"+label)
	else:
		check(k.passing.assists==1 and k.chain.count==0 and k.feedback.misses==0,"soft push is not a link")
	r.free()


func items(fps: int) -> void:
	for item in ["catnip","zoomies"]:
		var r := Race.new()
		r.setup(track,"nardy","box",false)
		var k = r.karts[0]
		k.earn_boost(.54)
		k.passing.window = .4
		k.item = item
		r.use_item(k)
		var duration := C.ZOOMIES_TIME if item=="zoomies" else C.CATNIP_TIME
		check(k.chain.count==0 and k.passing.window==0 and k.boost_time==duration,"item interrupts "+item)
		k.earn_boost(.54)
		check(k.boost_time==duration and k.chain.links==0,"item cannot be extended "+item)
		k.earn_boost(.98)
		for tick in range(roundi(duration*fps)+1):
			k.chain.advance(k,false,57.0,1.0/fps)
		k.earn_boost(.54)
		check(k.chain.count==1,"restart after "+item)
		r.free()
	var grid := Race.new()
	grid.setup(track,"nardy","box",false)
	var driver = grid.karts[0]
	driver.earn_boost(.54)
	driver.item = "boxfort"
	grid.use_item(driver)
	Race.hit(driver,"stun")
	check(driver.chain.count==1 and driver.stun_time==0,"shield absorbs hit")
	Race.hit(driver,"stun")
	check(driver.chain.count==0 and driver.stun_time>0,"unprotected hit drops chain")
	grid.free()


func network() -> void:
	var r := Race.new()
	r.setup(track,"nardy","box",false)
	r.authority = false
	var k = r.karts[0]
	var net := Net.new()
	net.main = {"race":r,"kart":k}
	k.earn_boost(.54)
	net.cl_nudge([["boost_time",C.CATNIP_TIME]])
	check(k.chain.count==0 and k.chain.item_left==C.CATNIP_TIME,"item reaches the driver")
	k.chain.item_left = 0
	k.earn_boost(.54)
	net.cl_nudge([["clear_draft",true]])
	check(k.chain.count==0,"server contact breaks chain")
	net.free()
	r.free()


func burner(fps: int, distance: float) -> void:
	var r := Race.new()
	r.setup_speed(track,"nardy","box",true,false)
	var k = r.karts[0]
	var h: Dictionary = track.hazards[0]
	var t := float(h.period)-fposmod(h.index,h.period)+.1
	for i in range(h.length+1):
		k.track_index = h.index+i
		k.lateral = track.clear_lane(h,t)+C.SAFE_HALF-distance
		k.feedback.update(k,[k],t,1.0/fps)
		t += 1.0/fps
	check(k.feedback.misses==int(distance==.3) and k.boost_time==0,"burner clearance %s" % distance)
	r.free()


func clearance() -> void:
	var r := Race.new()
	r.setup_speed(track,"nardy","box",true,false)
	var k = r.karts[0]
	var fx = k.feedback
	var forward := Vector2(0,1)
	for gap in [2.9,5.2,3.9]:
		fx._sample(k,1,Vector2(gap,5),forward,3)
		fx._sample(k,1,Vector2(gap,-5),forward,3)
		check(fx.misses==int(gap==3.9),"swept gap %s" % gap)
	check(k.chain.count==1 and k.boost_time==0,"a near miss opens a link without acceleration")
	k.branch = 0
	check(fx.surface(k)==FX.Surface.TOAST,"toast surface")
	k.branch = 2
	check(fx.surface(k)==FX.Surface.METAL,"metal surface")
	k.vy = 1
	check(fx.surface(k)==FX.Surface.AIR,"no tyre sound in flight")
	r.free()
