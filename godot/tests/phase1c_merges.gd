extends SceneTree
const C = preload("res://scripts/config.gd")
var script_source
var track
var out: FileAccess
var contacts:=0
var hard:=0
var last_contact:=-100.0

func _init():
	var src=FileAccess.get_file_as_string("res://scripts/race.gd")
	var marker="\t\t\t_bump(ka, kb, gap, dist)"
	assert(src.count(marker)==1)
	script_source=GDScript.new()
	script_source.source_code=src.replace(marker,"\t\t\tobserver.call(time,ka,kb,gap,dist)\n"+marker)+"\nvar observer: Callable\n"
	assert(script_source.reload()==OK)
	track=load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	out=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	out.store_line("route,hz,speed,offset,lane,flags,contacts,hard,yield_ticks,offroad,clear_time")
	for j in [0,1]:
		for hz in [20,30,60]:
			for speed in [45.,65.]:
				for offset in [-4,0,4]:
					for lane in [-4.,4.]:
						for mode in [0,4]:
							probe(j,hz,speed,offset,lane,(1<<j)|mode)
	out.close()
	track.free()
	quit()

func bump(t,a,b,gap,dist):
	if t-last_contact>.5:
		contacts+=1
		var n: Vector2=gap/maxf(dist,.001)
		var va=Vector2(sin(a.travel),cos(a.travel))*a.speed+a.recoil
		var vb=Vector2(sin(b.travel),cos(b.travel))*b.speed+b.recoil
		if (va-vb).dot(n)>=10: hard+=1
	last_contact=t

func place(k,branch,at,speed,lane):
	var p: Dictionary=track.samples[at] if branch<0 else track.branches[branch].samples[at]
	k.branch=branch
	k.branch_at=0 if branch<0 else at
	k.track_index=at if branch<0 else p.main
	k.progress=k.track_index
	k.x=p.x+p.nx*lane
	k.z=p.z+p.nz*lane
	k.lateral=lane
	k.lane=lane
	k.heading=atan2(p.tx,p.tz)
	k.travel=k.heading
	k.speed=speed
	k.skill=.9*C.speed_factor(k.profile)
	k.speed_mult=k.skill

func probe(j,hz,speed,offset,lane,flags):
	seed(8142+j)
	var r=script_source.new()
	r.observer=bump
	r.setup(track,"nardy","box",false)
	r.set_kitchen_experiment(flags)
	var a=r.karts.filter(func(k):return k.cat_id=="biscuit")[0]
	var b=r.karts.filter(func(k):return k.cat_id=="miso")[0]
	r.karts=[a,b]
	r.order=[a,b]
	r.me=-1
	r.countdown=0
	r.bags.clear()
	var road=track.branches[j]
	place(a,j,road.samples.size()-13,speed,0.)
	place(b,-1,road.to-13+offset,speed,lane)
	var dt=1./hz
	contacts=0
	hard=0
	last_contact=-100
	var yield_ticks:=0
	var off:=0.
	while r.time<7 and (a.track_index<road.to+10 or b.track_index<road.to+10):
		r.step({"steer":0.,"brake":false,"drift":false},dt)
		if a.brain.yielding:yield_ticks+=1
		if a.offroad:off+=dt
	out.store_csv_line(PackedStringArray([road.label,hz,speed,offset,lane,flags,contacts,hard,yield_ticks,off,r.time].map(func(v):return str(v))))
	r.free()
