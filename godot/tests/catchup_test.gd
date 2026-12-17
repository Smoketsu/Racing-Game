extends SceneTree
## Check the live rule and the two Kitchen variants independently of race outcomes.
const IDLE := {"steer":0.0,"brake":false,"drift":false}
const Race = preload("res://scripts/race.gd")
const C = preload("res://scripts/config.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FAIL ",what)
		failures += 1


func _init() -> void:
	var track = load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	var live := Race.new()
	live.setup(track,"nardy","box",false)
	for k in live.karts:
		check(is_equal_approx(live.catchup(k),.08*(k.place-1)/7.0),"live position weighting")
	live.free()
	for cap in [.12,.16]:
		var race := Race.new()
		race.setup(track,"nardy","box",false,0.0,roundi(100*cap))
		var replay := Race.new()
		replay.setup(track,"nardy","box",false,0.0,16 if cap==.12 else 12,race.kitchen_grid)
		check(replay.catchup_percent!=race.catchup_percent and replay.kitchen_grid==race.kitchen_grid,"same grid")
		replay.free()
		var player = race.karts[0]
		var bot = race.karts[3]
		var n: int = track.samples.size()
		race._leader_progress = n+1
		for k in [player,bot]:
			for pair in [[-5,0.],[0,0.],[10,0.],[80,.5],[150,1.],[400,1.]]:
				k.progress = race._leader_progress - pair[0]/C.SAMPLE_SPACING
				check(is_equal_approx(race.catchup(k),cap*pair[1]),"gap across lap seam")
		var previous := 0.0
		for gap in 251:
			player.progress = race._leader_progress-gap/C.SAMPLE_SPACING
			var aid := race.catchup(player)
			check(aid>=previous and aid<=cap,"monotone and bounded")
			previous = aid
		# Move the leader to the last slot in iteration order. No kart may
		# use a reference already advanced by its movement this tick.
		for k in race.karts:
			k.progress = 0.0
		race.karts.back().progress = 80./C.SAMPLE_SPACING
		race.countdown = 0
		race.step(IDLE,.05)
		check(is_equal_approx(player.speed_mult,player.skill+cap*.5),"initial gap")
		race.karts.back().progress = n*C.LAPS+50
		race.step(IDLE,.05)
		check(race._leader_progress==n*C.LAPS,"finish reference")
		race.free()
	var other = load("res://tracks/laundry.tscn").instantiate()
	other.build()
	var outside := Race.new()
	outside.setup(other,"nardy","box",false,0.0,16)
	check(outside.catchup_percent==8 and outside.kitchen_grid.is_empty(),"other course")
	outside.free()
	other.free()
	var solo := Race.new()
	solo.setup_trial(track,"nardy","box",false)
	check(solo.catchup(solo.karts[0])==0 and solo.kitchen_grid.is_empty(),"Time Trial")
	solo.free()
	var server := Race.new()
	server.setup_drivers(track,Race.fill_with_bots([]),-1,false)
	check(server.catchup_percent==8 and server.kitchen_grid.is_empty(),"multiplayer")
	server.free()
	track.free()
	print(failures," catch-up failures")
	quit(int(failures>0))
