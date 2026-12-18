extends SceneTree
## Isolate production Biscuit steering from traffic, items and combat.
const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")
const Brain = preload("res://scripts/racecraft.gd")
const Passing = preload("res://scripts/passing.gd")
const Chain = preload("res://scripts/boost_chain.gd")
var track
var output
func _init():
	track=load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	output=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	output.store_line("route,kart,hz,skill,initial_lane,initial_speed,start_before,mid,exit,entry_speed,entry_offset,offroad,elapsed")
	for j in 3:
		for kart in C.KARTS:
			for hz in [20,30,60]:
				for skill in [.8,.94]:
					for side in [-6.,0.,6.]:
						for speed in [45.,70.]:
							for before in [16,36]:
								probe(j,kart,hz,skill,side,speed,before)
	output.close()
	track.free()
	quit()

func probe(j,id,hz,skill,side,speed,before):
	var road = track.branches[j]
	var k = Kart.new()
	k.setup(track,"biscuit",id,road.from-before,side,false)
	k.is_bot=true
	k.brain=Brain.new("biscuit")
	k.brain.experiment=int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size()>1 else 0
	k.chain=Chain.new()
	k.chain.window+=k.profile.get("link_extra",0.)
	k.passing=Passing.new()
	k.progress=k.track_index
	k.lane=0.
	k.speed=speed
	k.skill=skill*C.speed_factor(k.profile)
	k.speed_mult=k.skill
	k.accel_mult=1.+(k.profile.accel-3)*C.ACCEL_PER_STAT
	k.turn_mult=1.+(k.profile.handling-3)*C.HANDLING_PER_STAT
	var t:=0.
	var mid:=0
	var reached:=0
	var off:=0.
	var entry:=-1.
	var offset:=0.
	var dt:float=1./hz
	while t<16 and k.track_index<road.to+10:
		t+=dt
		k.brain.plan(k,[k],t+10)
		k.step(k.bot_input(t+10),dt,t+10)
		if k.track_index>=road.from and entry<0:
			entry=k.speed
			var s=track.samples[road.from]
			offset=(k.x-s.x)*s.nx+(k.z-s.z)*s.nz
		if k.offroad: off+=dt
		if k.branch==j:
			if k.branch_at>=road.samples.size()*.4 and k.branch_at<=road.samples.size()*.6: mid=1
			if mid and k.branch_at>=road.samples.size()*.8: reached=1
	output.store_csv_line(PackedStringArray([road.label,id,hz,skill,side,speed,before,mid,reached,entry,offset,off,t].map(func(v):return str(v))))
	k.free()
