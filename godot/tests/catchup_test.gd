extends SceneTree
## Verify the solo distance rule on every track and the modes that keep their own rules.
const Main = preload("res://scripts/main.gd")
const CAP := 0.12
const IDLE := {"steer":0.0,"brake":false,"drift":false}
const Race = preload("res://scripts/race.gd")
const C = preload("res://scripts/config.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FAIL ",what)
		failures += 1


func check_positions(race, mode: String) -> void:
	for k in race.karts:
		check(is_equal_approx(race.catchup(k), .08 * (k.place - 1) / 7.0), mode)


func _init() -> void:
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		track.build()
		var race := Race.new()
		race.setup(track,"nardy","box",false)
		var player = race.karts[0]
		var bot = race.karts[3]
		var n: int = track.samples.size()
		race._leader_progress = n+1
		for k in [player,bot]:
			for pair in [[-5,0.],[0,0.],[10,0.],[80,.5],[150,1.],[400,1.]]:
				k.progress = race._leader_progress - pair[0]/C.SAMPLE_SPACING
				check(is_equal_approx(race.catchup(k),CAP*pair[1]),id+" gap across lap seam")
		var previous := 0.0
		for gap in 251:
			player.progress = race._leader_progress-gap/C.SAMPLE_SPACING
			var aid := race.catchup(player)
			check(aid>=previous and aid<=CAP,id+" monotone and bounded")
			previous = aid
		# Move the leader to the last slot in iteration order. No kart may
		# use a reference already advanced by its movement this tick.
		for k in race.karts:
			k.progress = 0.0
		race.karts.back().progress = 80./C.SAMPLE_SPACING
		race.countdown = 0
		race.step(IDLE,.05)
		check(is_equal_approx(player.speed_mult,player.skill+CAP*.5),id+" initial gap")
		race.karts.back().progress = n*C.LAPS+50
		race.step(IDLE,.05)
		check(race._leader_progress==n*C.LAPS,id+" finish reference")
		race.free()
		track.free()

	var kitchen = load("res://tracks/kitchen.tscn").instantiate()
	kitchen.build()
	var trial := Race.new()
	trial.setup_trial(kitchen,"nardy","box",false)
	check(trial.catchup(trial.karts[0])==0,"Time Trial")
	trial.free()
	for seat in [-1,0]:
		var multiplayer := Race.new()
		multiplayer.setup_drivers(kitchen,Race.fill_with_bots([]),seat,false)
		check_positions(multiplayer,"multiplayer seat %d" % seat)
		multiplayer.free()
	for fixed_grid in [true,false]:
		var practice := Race.new()
		practice.setup_passing(kitchen,"nardy","box",false,false,fixed_grid)
		check_positions(practice,"flying start")
		practice.free()
	kitchen.free()
	print(failures," catch-up failures")
	quit(int(failures>0))
