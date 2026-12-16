extends SceneTree
## Repeatable three-lap traffic benchmark. Pass -- --baseline to switch off
## planning while retaining the same six production karts, grid and seeds.
const Race = preload("res://scripts/race.gd")
const C = preload("res://scripts/config.gd")
const KARTS := ["box","can","basket","box","sink","scratcher","litter","can"]
const IDLE := {"steer":0.0,"brake":false,"drift":false}


func _init() -> void:
	var track = load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	var failed := false
	var shuffled := "--shuffle" in OS.get_cmdline_user_args()
	var seeds := [8172,2034,4417] if shuffled else [315,711,849]
	for id in seeds:
		seed(id)
		var drivers := []
		for i in C.CATS.size():
			drivers.append({"cat":C.CATS[i],"kart":KARTS[i],"bot":true,"remote":false,"skill":.88+.012*(i%4)})
		if shuffled:
			drivers.shuffle()
		var race := Race.new()
		race.setup_drivers(track,drivers,-1,false)
		if "--baseline" in OS.get_cmdline_user_args():
			for k in race.karts:
				k.brain = null
		race.countdown = 0
		var contacts := 0
		var previous := {}
		var clean := 0
		var ahead := {}
		var off := 0
		while race.time<200 and race.karts.any(func(k):return k.finish_time<0):
			race.step(IDLE,1./30.)
			for i in race.karts.size():
				var k = race.karts[i]
				if k.finish_time>=0:
					continue
				if k.offroad:
					off += 1
				# Estimate contact from post-physics separation, collapsing repeated
				# touches of a pair into one event until half a second clear.
				for j in i:
					var o = race.karts[j]
					var key: int = i*race.karts.size()+j
					var delta := Vector2(k.x-o.x,k.z-o.z)
					if o.finish_time>=0 or delta.length_squared()>900:
						ahead.erase(key)
						continue
					if absf(k.y-o.y)<=1.5 and delta.length_squared()<9.01:
						ahead.erase(key)
						if race.time-previous.get(key,-2.)>.5:
							contacts += 1
						previous[key] = race.time
						continue
					# Count a clean overtake when a full kart-length lead reverses
					# on the same road without contact or a route change.
					if k.branch!=o.branch or absf(k.progress-o.progress)>12:
						ahead.erase(key)
						continue
					var road: Dictionary = track.samples[k.track_index] if k.branch<0 else track.branches[k.branch].samples[k.branch_at]
					var lead: float = delta.x*road.tx+delta.y*road.tz
					if absf(lead)>C.KART_LENGTH:
						if ahead.get(key,lead)*lead<0:
							clean += 1
						ahead[key] = lead
		var passes := 0
		var rear := 0
		var tricks := 0
		for k in race.karts:
			passes += k.passing.passes
			rear += k.passing.rear_hits
			tricks += k.tricks_landed
			if k.finish_time<0:
				failed = true
		print(id," clean passes ",clean," draft passes ",passes," rear hits ",rear," contacts ",contacts," offroad ticks ",off,
				" tricks ",tricks," winner ",race.order[0].finish_time," last ",race.order[-1].finish_time)
		race.free()
	track.free()
	quit(int(failed))
