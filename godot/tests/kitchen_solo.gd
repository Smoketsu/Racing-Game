extends SceneTree
## Standalone telemetry for f71b501. No export or game files are edited.
const C = preload("res://scripts/config.gd")
const Planner = preload("res://scripts/racecraft.gd")
const Stock = preload("res://scripts/race.gd")
var race_script
var track
var out: String
var contacts: Array
var held := 0.0
var brain
var frame := 0
var tier := 0
var controls := {}
var rows := PackedFloat32Array()
var route_events := []
var last_branch := []
var leader := -1
var changes := 0
var lap_len: int

class Pilot extends Planner:
	var level: int
	func takes(lap: int, route: int) -> bool:
		if level == 0:
			return false
		if level == 1:
			return (lap+route)%2 == 0
		return true

func _init():
	var args = OS.get_cmdline_user_args()
	if args.size()<2:
		printerr("Pass absolute job list and output folder")
		quit(1)
		return
	out = args[1]
	# Observe the exact bumper resolution site and pre-physics catch-up.
	var src: String = FileAccess.get_file_as_string("res://scripts/race.gd")
	var marker := "\t\t\t_bump(ka, kb, gap, dist)"
	var measure := "\t\tk.speed_mult = (k.skill + catchup(k))"
	if src.count(marker)!=1 or src.count(measure)!=1:
		printerr("Instrumentation site changed")
		quit(2)
		return
	src = src.replace(marker, "\t\t\tobserver.call(time,a,b,ka,kb,gap,dist)\n"+marker)
	src = src.replace(measure, "\t\tif k.finish_time < 0:\n\t\t\tvar aid: float = catchup(k)\n\t\t\tk.set_meta(&\"given\",aid)\n"+measure)
	race_script = GDScript.new()
	race_script.source_code = src+"\nvar observer: Callable\n"
	if race_script.reload()!=OK:
		quit(3)
		return
	track=load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	lap_len=track.samples.size()
	var roads = [track]+track.branches
	var geo = []
	for road in roads:
		geo.append([road.width,road.samples.map(func(s): return [s.x,s.z]), [road.from,road.to] if road is Dictionary else [0,lap_len]])
	save_json(out+"/track_"+args[0].get_file()+".json",geo)
	for job in FileAccess.get_file_as_string(args[0]).strip_edges().split("\n"):
		if job.length()==0: continue
		var j = job.split(" ")
		run(int(j[0]),int(j[1]),int(j[2]),int(j[3]),int(j[4]),j.size()>5 and j[5]=="stock",int(j[5]) if j.size()>5 and j[5]!="stock" else 0)
	track.free()
	quit()

func save_json(path, obj):
	var f = FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(obj))
	f.close()

func collision(t,a,b,k,o,gap,dist):
	if k.finish_time>=0 or o.finish_time>=0: return
	var n: Vector2 = gap/dist if dist>.001 else Vector2(cos(k.travel),-sin(k.travel))
	var f := Vector2(sin(k.travel),cos(k.travel))
	var g := Vector2(sin(o.travel),cos(o.travel))
	var closing: float = (f*k.speed + k.recoil - g*o.speed - o.recoil).dot(n)
	var impulse: bool = closing>=2.5 and k.impact<=.12 and o.impact<=.12
	contacts.append([t,a,b,closing,impulse,k.track_index,o.track_index,k.branch,o.branch,n.dot(f),n.dot(g),k.x,k.z])

func input_for(r,k,dt,hz):
	# Borrow the steering helper only while computing inputs. Restore the
	# human seat before Race.step. No direct changes to speed, position or boosts.
	if k.finish_time>=0: return {"steer":0.0,"drift":false,"brake":false}
	if r.countdown>0:
		return {"steer":0.0,"brake":false,"drift":false,"launch":r.countdown<=[0.,.75,.30][tier]}
	if frame%maxi(1,roundi(hz*[.15,.06667,0.0][tier]))==0:
		k.brain=brain
		k.is_bot=true
		brain.plan(k,r.karts,r.time)
		controls=k.bot_input(r.time)
		k.brain=null
		k.is_bot=false
		if tier==0:
			controls.trick=false
			if k.drift_dir==0 and absf(controls.steer)<.95: controls.drift=false
		elif tier==1:
			controls.trick=k.can_trick()
		elif tier==2 and k.drift_dir!=0 and k.charge_level(k.drift_time)>0 and k.chain.count>0 and absf(controls.steer)<.85:
			controls.drift=false
	frame+=1
	held=held+dt if k.item!="" else 0.0
	controls.item=held>=1.25
	if controls.item: held=0.0
	return controls

func run(id,hz,level,planner,items,stock,flags):
	var key = "%02d_%d_%d_%d_%d"%[id,hz,level,planner,items]
	seed(99173+id*7919)
	var r = Stock.new() if stock else race_script.new()
	if not stock: r.observer=collision
	var cat = C.CATS[(id*5+int(id/6))%8]
	var kart = C.KARTS[id%6]
	r.setup(track,cat,kart,false)
	r.set_kitchen_experiment(flags)
	if items==0: r.bags.clear()
	var people = []
	for k in r.karts:
		if not planner: k.brain=null
		people.append([k.cat_id,k.profile.name,k.skill/C.speed_factor(k.profile),k.lane])
	assert(r._distance_catchup and not r.trial and not r.rolling and r.me==0 and not r.karts[0].is_bot)
	assert(r.karts.size()==8 and r.karts[0].brain==null and r.karts[0].skill==C.speed_factor(r.karts[0].profile))
	var player=r.karts[0]
	r._leader_progress=player.progress+80./C.SAMPLE_SPACING
	assert(is_equal_approx(r.catchup(player),.06))
	r._leader_progress=0.
	tier=level
	brain=Pilot.new(["miso","nardy","mochi"][tier])
	brain.level=tier
	if tier==0: brain.drift_angle=.27
	held=0.
	frame=0
	controls={}
	contacts=[]
	route_events=[]
	last_branch=[-1,-1,-1,-1,-1,-1,-1,-1]
	leader=-1
	changes=0
	rows.clear()
	var dt: float = 1.0/hz
	var tick := 0
	var stats = []
	for k in r.karts: stats.append([0,0,0,0,0.,0,0,0,0,0,0,0,0,0,0])
	var started=Time.get_ticks_msec()
	while r.time<240. and r.order.back().finish_time<0:
		var input=input_for(r,player,dt,hz)
		r.step(input,dt)
		if r.time==0.: continue
		if leader!=-1 and leader!=r.karts.find(r.order[0]) and r.time>5: changes+=1
		leader=r.karts.find(r.order[0])
		for i in 8:
			var k=r.karts[i]
			if k.finish_time>=0 and k.finish_time<r.time: continue
			var s=stats[i]
			var aid: float=k.get_meta(&"given",0.)
			s[0]+=1
			s[1]+=int(k.offroad)
			s[2]+=int(aid>0)
			s[3]+=int(aid>=.119999)
			s[4]+=aid
			s[5]+=int(k.stun_time>0)
			s[6]+=int(k.drift_dir!=0)
			s[7]+=int(k.boost_time>0)
			s[8]=k.tight_exits+k.long_exits
			s[9]=k.tricks_landed
			s[10]=k.chain.links
			s[11]=k.passing.charges
			s[12]=k.passing.shots
			s[13]=k.passing.passes
			s[14]=k.passing.assists
			if last_branch[i]!=k.branch:
				route_events.append([r.time,i,last_branch[i],k.branch,k.track_index,k.branch_at,k.progress])
				last_branch[i]=k.branch
		if tick%(hz/10)==0:
			for k in r.karts:
				rows.append_array(PackedFloat32Array([k.x,k.z,k.progress,k.speed,k.branch,k.branch_at,k.y,k.finish_time,k.place,k.offroad as int,k.track_index,k.heading,k.stun_time,k.slow_time,k.boost_time,k.lateral]))
		tick+=1
	var times=r.karts.map(func(k): return k.finish_time)
	var path=out+"/"+key+("_stock" if stock else "")
	var f=FileAccess.open(path+".bin",FileAccess.WRITE)
	f.store_buffer(rows.to_byte_array())
	f.close()
	save_json(path+".json",{"job":[id,hz,level,planner,items],"people":people,"times":times,"stats":stats,"contacts":contacts,"routes":route_events,"changes":changes,"engine":Engine.get_version_info().string,"seed":99173+id*7919,"grade":r.start_grade,"flags":flags})
	print(key," ",times," ",Time.get_ticks_msec()-started," ms")
	r.free()
