extends SceneTree
const Race = preload("res://scripts/race.gd")
const Brain = preload("res://scripts/racecraft.gd")
const C = preload("res://scripts/config.gd")
var failures := 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		printerr(message)

func _init():
	var kitchen=load("res://tracks/kitchen.tscn").instantiate()
	kitchen.build()
	var race=Race.new()
	race.setup(kitchen,"nardy","box",false)
	check(race._distance_catchup, "solo must use approved distance assist")
	check(race.karts[1].brain.experiment==0,"stock default changed")
	race.set_kitchen_experiment(15)
	check(race.karts[0].brain==null,"human has acquired a brain")
	for k in race.karts.slice(1):
		check(k.brain.experiment==15,"solo bot not configured")
	var k=race.karts[1]
	var rival=race.karts[0]
	for j in [0,1]:
		var b: Dictionary=kitchen.branches[j]
		k.branch=j
		k.branch_at=b.samples.size()-8
		k.speed=60
		k.y=0
		rival.branch=-1
		rival.speed=60
		rival.y=0
		rival.track_index=b.to-8
		var point: Dictionary=kitchen.samples[b.to]
		rival.x=point.x
		rival.z=point.z
		check(k.brain.merge_brake(k,[k,rival]),"expected overlap at "+b.label)
		rival.track_index=b.to-20
		check(not k.brain.merge_brake(k,[k,rival]),"should not yield to late arrival")
		rival.track_index=b.to-8
		rival.y=3
		check(not k.brain.merge_brake(k,[k,rival]),"should not yield to elevated kart")
		rival.y=0
		k.brain.experiment=3
		check(not k.brain.merge_brake(k,[k,rival]),"merge experiment off")
		k.brain.experiment=15
		k.branch=-1
	check(not k.brain.merge_brake(k,[k,rival]),"main road must not yield")
	var multiplayer=Race.new()
	var drivers=[{"cat":"nardy","kart":"box","bot":false,"remote":false,"skill":1.0},{"cat":"biscuit","kart":"box","bot":true,"remote":false,"skill":.9}]
	multiplayer.setup_drivers(kitchen,drivers,0,false)
	multiplayer.set_kitchen_experiment(15)
	check(multiplayer.karts[1].brain.experiment==0,"multiplayer affected")
	multiplayer.free()
	var trial=Race.new()
	trial.setup_trial(kitchen,"nardy","box",false)
	trial.set_kitchen_experiment(15)
	check(trial.karts[0].brain==null and not trial._distance_catchup,"trial affected")
	trial.free()
	race.free()
	kitchen.free()
	print(failures," phase1c failures")
	quit(failures)
