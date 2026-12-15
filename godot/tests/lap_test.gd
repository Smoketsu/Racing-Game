extends SceneTree
## Checks every track scene: a computer driver must complete a lap without touching a wall or falling into a gap,
## and the track must have its two jumps.
## Run from the repository root with:  godot --headless --path godot -s res://tests/lap_test.gd

const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")
const Race = preload("res://scripts/race.gd")
const Main = preload("res://scripts/main.gd")


func _init() -> void:
	var failed := 0
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		root.add_child(track)
		track.build()
		var n: int = track.samples.size()
		var kart = Node3D.new()
		kart.set_script(Kart)
		root.add_child(kart)
		kart.setup(track, "nardy", "box", 0, 0.0, false)
		var seconds := 0.0
		var widest := 0.0  # furthest it got from the centre line (m)
		var falls := 0  # times it fell into a gap and was put back
		var dt := 1.0 / 60.0
		while seconds < 120.0 and kart.progress < n:
			var was: bool = kart.rescued
			kart.step(kart.bot_input(), dt, seconds)
			if kart.rescued and not was:
				falls += 1
			widest = maxf(widest, absf(kart.lateral))
			seconds += dt
		var limit: float = track.width / 2.0 + C.OFFROAD_MARGIN
		var ok: bool = kart.progress >= n and widest < limit - 0.01 and falls == 0 and track.jumps.size() == 2
		if not ok:
			failed += 1
		print("%s %s: %d m lap in %.1f s, up to %.1f m from the centre (wall at %.1f), %d jumps, %d strips, %d tunnels, fell in %d times" % ["ok  " if ok else "FAIL", id, int(n * C.SAMPLE_SPACING), seconds, widest, limit, track.jumps.size(), track.pads.size(), track.tunnels.size(), falls])
		kart.free()
		track.free()
	# A full race on every track: eight karts with items and hazards, and every kart must finish.
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		root.add_child(track)
		track.build()
		var race = Node3D.new()
		race.set_script(Race)
		root.add_child(race)
		race.setup(track, "nardy", "box", false)
		race.countdown = 0.0
		race.karts[0].is_bot = true
		var items := 0  # how many items were picked up
		var hits := 0  # how many times a kart was spun out
		var held: Array = race.karts.map(func(k): return k.item)
		var used := {}  # which branches some kart drove on
		while race.time < 400.0 and race.karts.any(func(k): return k.finish_time < 0.0):
			race.step({ "steer": 0.0, "brake": false, "drift": false }, 1.0 / 60.0)
			for i in race.karts.size():
				if race.karts[i].item != "" and held[i] == "":
					items += 1
				held[i] = race.karts[i].item
				if race.karts[i].stun_time > C.HIT_STUN_TIME - 0.01:
					hits += 1
				if race.karts[i].branch >= 0:
					used[race.karts[i].branch] = true
		var done: bool = race.karts.all(func(k): return k.finish_time >= 0.0) and used.size() == track.branches.size() and track.branches.size() >= 2
		if not done:
			failed += 1
		print("%s %s race: winner %.0f s, last %.0f s, %d items picked up, %d spin-outs, %d hazards, %d bag rows, %d of %d branches driven" % ["ok  " if done else "FAIL", id, race.order[0].finish_time, race.order[-1].finish_time, items, hits, track.hazards.size(), track.bags.size(), used.size(), track.branches.size()])
		race.free()
		track.free()
	print("%d checks failed" % failed)
	quit(1 if failed else 0)
