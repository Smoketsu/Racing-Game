extends SceneTree
## Traffic decisions and real Slingshot physics.
const Race = preload("res://scripts/race.gd")
const Brain = preload("res://scripts/racecraft.gd")
const C = preload("res://scripts/config.gd")
const IDLE := {"steer":0.0,"brake":false,"drift":false}
var failed := 0
var track


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ",label)
		failed += 1


func _init() -> void:
	seed(523)
	track = load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	var drivers := []
	for id in C.CATS:
		drivers.append({"cat":id,"bot":true,"remote":false,"kart":"box","skill":.93})
	var r := Race.new()
	r.setup_drivers(track,drivers,-1,false)
	var styles := {}
	for k in r.karts:
		styles[k.brain.style] = true
	check(styles.size()==8,"distinct styles")
	for i in track.branches.size():
		check(r.karts[5].brain.takes(0,i) and not r.karts[4].brain.takes(0,i),"Biscuit and Miso routes")
	var pack := r.karts.slice(0,4)
	decisions(pack)
	r.free()
	r = Race.new()
	r.setup(track,"oreo","litter",false)
	check(not r.karts[0].brain and r.karts[1].brain!=null,"solo player keeps control")
	r.free()
	r = Race.new()
	r.setup_trial(track,"void","litter",false)
	check(r.karts.size()==1 and not r.karts[0].brain,"time trial isolated")
	r.free()
	r = Race.new()
	drivers[1].remote = true
	r.setup_drivers(track,drivers,-1,false)
	r.countdown = 0
	r.step(IDLE,.05)
	check(r.karts[1].brain.line==0 and r.karts[1].speed==0,"no steering remote opponents")
	r.free()
	var server := Race.new()
	var client := Race.new()
	var humans := drivers.slice(0,2).duplicate(true)
	for driver in humans:
		driver.bot = false
		driver.remote = true
	server.setup_drivers(track,humans,-1,false)
	humans[0].remote = false
	client.setup_drivers(track,humans,0,false)
	server.assign_bot(server.karts[1])
	server.karts[1].remote = false
	client.apply_snapshot(server.snapshot())
	check(client.karts[1].remote and client.karts[1].brain.cat=="oreo","disconnected driver's replacement")
	client.free()
	server.free()
	var other = load("res://tracks/laundry.tscn").instantiate()
	other.build()
	r = Race.new()
	r.setup(other,"oreo","litter",false)
	check(r.karts.all(func(k):return (k.brain!=null)==k.is_bot),"rivals on every course")
	r.free()
	other.free()
	for fps in [20,30,60]:
		pass_on_straight(fps,drivers)
	track.free()
	print(failed," racecraft failures")
	quit(int(failed>0))


func place(k, index: int, forward: float, side: float, speed: float) -> void:
	k.setup(track,k.cat_id,"box",index,side,false)
	var s: Dictionary = track.samples[index]
	k.x += s.tx*forward
	k.z += s.tz*forward
	k.speed = speed


func decisions(pack: Array) -> void:
	var k = pack[0]
	var leader = pack[1]
	var pair := [k,leader]
	place(k,0,0,0,51)
	place(leader,0,16,0,46)
	k.brain = Brain.new("void")
	k.brain.plan(k,pair,5.0)
	check(k.brain.move=="Drafting","Void waits for the tow")
	k.brain = Brain.new("oreo")
	k.brain.plan(k,pair,5.0)
	check(k.brain.move=="Passing","Oreo attacks the same gap")
	var side := signf(k.brain.line)
	place(pack[2],0,-7,side*8,61)
	k.brain.plan(k,pack.slice(0,3),5.2)
	check(k.brain.line*side<0,"change plan for a fast closing flank")
	place(pack[3],0,0,-side*8,51)
	place(leader,0,7,0,37)
	k.brain.plan(k,pack,5.4)
	check(k.brain.brake and k.bot_input().brake,"boxed in and closing")
	pack[3].branch = 0
	k.brain.plan(k,pack,5.6)
	check(not k.brain.brake and k.brain.line*side<0,"other route ignored")
	k.passing.target = leader
	k.passing.window = .65
	k.brain = Brain.new("void")
	k.brain.plan(k,pair,7.)
	check(k.brain.move=="Passing" and absf(k.brain.line)>5,"pull clear when charged")
	k.passing.clear(k)
	k.brain = Brain.new("smokey")
	var defended := false
	for index in range(10,230,10):
		place(k,index,0,0,45)
		place(leader,index,-16,0,51)
		k.brain.plan(k,pair,10.+index)
		if k.brain.move=="Defending":
			defended = true
			break
	check(defended,"Smokey covers an open inside line")
	k.ramped = true
	k.y = 12
	k.vy = 10
	k.brain = Brain.new("mochi")
	check(k.bot_input().trick,"Mochi uses an available trick")
	k.brain.plan(k,pair,300.)
	check(k.brain.move=="" and not k.brain.brake,"no traffic moves in flight")


func pass_on_straight(fps: int, drivers: Array) -> void:
	var r := Race.new()
	var pair := drivers.slice(0,2).duplicate(true)
	pair[0].cat = "void"
	pair[1].remote = true
	r.setup_drivers(track,pair,-1,false)
	var k = r.karts[0]
	var leader = r.karts[1]
	var start: int = track.samples.size()-16
	place(k,start,0,0,53)
	place(leader,start+4,0,0,49)
	k.progress = -16
	leader.progress = -12
	r.countdown = 0
	r.time = 5
	var dt := 1.0/fps
	# A remote player follows the centre line. Never give the bot a free charge.
	for i in 3*fps:
		var steps := i*dt*49/C.SAMPLE_SPACING
		place(leader,(start+4+int(steps))%track.samples.size(),(steps-int(steps))*C.SAMPLE_SPACING,0,49)
		leader.progress = -12+steps
		r.step(IDLE,dt)
		if k.passing.passes>0:
			break
	print(fps," fps   shots ",k.passing.shots,"  passes ",k.passing.passes,"  rear hits ",k.passing.rear_hits)
	check(k.passing.shots==1 and k.passing.passes==1 and k.passing.rear_hits==0,"clean pass at %d fps"%fps)
	r.free()
