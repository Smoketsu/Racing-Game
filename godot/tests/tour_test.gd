extends SceneTree
## Regression checks for Grand Tour track data, moving targets and two-level racing.
const Main = preload("res://scripts/main.gd")
const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")
const Race = preload("res://scripts/race.gd")
const DRIVE := {"brake": false, "drift": false, "steer": 0.0}
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _init() -> void:
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		track.build()
		_check_routes(id, track)
		var n: int = track.samples.size()
		check(track.pads.size() == 5 and track.bags.size() == 4, id + " pickup layout")
		check(track.pads.filter(func(p): return p.sweep > 0).size() == 2, id + " moving strips")
		for p in track.pads:
			for tick in range(20):
				var x: float = track.pad_offset(p, tick * .5)
				check(absf(x) + C.PAD_WIDTH * .5 <= track.width * .5, id + " strip crosses the kerb")
		for tunnel in track.tunnels:
			for b in track.branches:
				check(tunnel.index + tunnel.length < b.from or tunnel.index > b.to, id + " tunnel blocks a junction")
			for j in track.jumps:
				check(not track.in_zone(j, tunnel.index, tunnel.length), id + " tunnel blocks ramp")
		for b in track.branches:
			if b.lift <= 0.0:
				continue
			var kart := Kart.new()
			kart.setup(track, "nardy", "box", b.from, 0, false)
			kart.x = b.samples[1].x
			kart.z = b.samples[1].z
			kart.heading = atan2(b.samples[1].tx, b.samples[1].tz)
			kart.travel = kart.heading
			kart.speed = 50
			var landed := false
			for i in range(240):
				kart.step(kart.bot_input(), 1.0 / 60.0)
				if kart.branch >= 0 and track.branches[kart.branch].samples[kart.branch_at].get("high", false) and kart.y == 0.0 and kart.vy == 0.0:
					landed = true
					break
			check(landed, id + " spring launch failed to land on the upper deck")
			kart.free()
		for fps in [20, 60]:
			for speed in [30.0, 47.0, 57.0]:
				_check_launcher(id, track, fps, speed)
				_check_springs(id, track, fps, speed)
		_check_trail(id, track)
		if id == "kitchen":
			_check_contact(track)
		print("%s  %.2f km  %d routes off the main road" % [id, n*C.SAMPLE_SPACING/1000, track.branches.size()])
		track.free()
	print("%d Grand Tour failures" % failures)
	quit(1 if failures else 0)


## The first shortcut's spring plate must throw a kart that can still make the junction afterwards.
func _check_launcher(id: String, track, fps: int, speed: float) -> void:
	var b: Dictionary = track.branches[0]
	var s: Dictionary = b.samples[track.toaster - 1]
	var kart := Kart.new()
	kart.setup(track, "nardy", "box", s.main, 0.0, false)
	kart.x = s.x
	kart.z = s.z
	kart.heading = atan2(s.tx, s.tz)
	kart.travel = kart.heading
	kart.branch = 0
	kart.branch_at = track.toaster - 1
	kart.speed = speed
	var flew := false  # the plate launched it
	var hits := 0  # frames spent against a barrier
	for i in 7 * fps:
		kart.step(kart.bot_input(), 1.0 / fps)
		flew = flew or kart.ramped
		hits += int(kart.impact > 0.0)
		if kart.branch < 0 and kart.track_index >= b.to + 8:
			break
	check(flew and hits == 0 and kart.branch < 0 and kart.track_index >= b.to + 8, "%s launcher at %d fps, %.0f m/s" % [id, fps, speed])
	kart.free()


## Every main-road spring pad must throw a kart and set it down on the road, clear of the barriers.
func _check_springs(id: String, track, fps: int, speed: float) -> void:
	check(track.springs.size() >= 2, id + " spring pads")
	for p in track.springs:
		var kart := Kart.new()
		kart.setup(track, "nardy", "box", p.index - 1, p.offset, false)
		kart.speed = speed
		var flew := false  # the pad launched it
		var hits := 0  # frames spent against a barrier
		for i in 2 * fps:
			kart.step(kart.bot_input(), 1.0 / fps)
			flew = flew or kart.ramped
			hits += int(kart.impact > 0.0)
		check(flew and hits == 0 and not kart.offroad, "%s spring at %d, %d fps, %.0f m/s" % [id, p.index, fps, speed])
		kart.free()


## The final lap's Treat Strips do nothing before that lap, and nothing at all in Time Trial.
func _check_trail(id: String, track) -> void:
	check(track.trail.size() >= 9, id + " final-lap strips")
	for p in track.trail:
		for state in [[1, true, false], [C.LAPS - 1, true, true], [C.LAPS - 1, false, false]]:  # laps done, allowed, expected boost
			var kart := Kart.new()
			kart.setup(track, "nardy", "box", p.index + 1, p.offset, false)
			kart.progress = state[0] * track.samples.size() + p.index
			kart.final_treats = state[1]
			kart.speed = 40.0
			kart.step(DRIVE, 1.0/60.0)
			check((kart.boost_time > 0.0) == state[2], "%s final-lap strip at %d, state %s" % [id, p.index, state])
			kart.free()


func _check_contact(track) -> void:
	var race := Race.new()
	race.setup(track, "nardy", "box", false)
	var k = race.karts[0]
	var hazard: Dictionary = track.hazards[0]
	race.time = fposmod(-float(hazard.index), hazard.period) + .1
	k.track_index = hazard.index
	k.lateral = track.clear_lane(hazard, race.time)
	check(race._zones_around(k).is_empty(), "Clear lane triggered burner")
	k.lateral += C.SAFE_HALF + .3
	check(race._zones_around(k).has(hazard), "Active burner missed kart")
	race.time += hazard.on
	check(race._zones_around(k).is_empty(), "Dormant burner hit kart")
	var pad: Dictionary = track.pads[1]
	var x: float = track.pad_offset(pad, 2.0)
	for offset in [0.0, 4.2]:
		var driver := Kart.new()
		driver.setup(track, "nardy", "box", pad.index + 1, x + offset, false)
		driver.step(DRIVE, 1.0/60.0, 2.0)
		check((driver.boost_time > 0.0) == (offset == 0.0), "Moving strip contact mismatch")
		driver.free()
	var mid: int = track.jumps[0] + C.RAMP_SAMPLES + C.RUNWAY_SAMPLES / 2
	for offset in [0.0, 8.0]:
		var driver := Kart.new()
		driver.setup(track, "nardy", "box", mid, offset, false)
		driver.ramped = true
		driver.y = C.TARGET_HEIGHT - 1.0
		driver.step(DRIVE, 1.0/60.0)
		check(driver.perfect == (offset == 0.0), "Inner ring contact mismatch")
		driver.free()
	var sky: Dictionary = track.branches[-1]
	k.branch = track.branches.size()-1
	k.branch_at = C.SKY_PAD_SAMPLES + C.SKY_GAP_SAMPLES + 2
	var sample: Dictionary = sky.samples[k.branch_at]
	k.x = sample.x
	k.z = sample.z
	k.track_index = sample.main
	race._drop(k, "hairball", -1.0, 0.0, 12.0)
	var client := Race.new()
	client.setup(track, "nardy", "box", false)
	client.apply_snapshot(race.snapshot())
	check(client.objects[0].branch == k.branch and race._on_shelf(k), "Item lost its deck in transit")
	client.free()
	race.free()


func _check_routes(id: String, track) -> void:
	check(track.room_id == id, id + " wrong room theme")
	check(track.branches.size() == 3, id + " missing alternate path")
	check(track.jumps.size() == 2, id + " missing jump")
	for j in track.jumps:
		var lip: int = j + C.RAMP_SAMPLES
		var mid: int = lip + C.RUNWAY_SAMPLES/2
		check(track.samples[lip].y > track.samples[j].y, id + " launch ramp flattened")
		check(track.samples[mid].bowl >= 5.9, id + " missing catch lane")
		var driver := Kart.new()
		driver.setup(track, "nardy", "box", j-1, 0.0, false)
		driver.speed = C.MAX_SPEED
		var peak := 0.0
		for tick in 150:
			driver.step(driver.bot_input(), 1.0/60.0)
			peak = maxf(peak, driver.y)
		check(peak > 10.0, id + " low jump at " + str(j))
		check(driver.perfect_landings > 0, id + " missed ring at " + str(j))
		driver.free()
	for i in track.branches.size():
		var b: Dictionary = track.branches[i]
		check(not b.label.is_empty(), id + " unnamed route")
		if b.lift > 0:
			continue
		var saved: int = b.to - b.from - b.samples.size()
		check(saved >= 7, id + " no distance advantage on " + b.label)
		check((b.pad >= 0) == (i == 1), id + " unexpected hop pad")
		var center: Dictionary = b.samples[b.samples.size()/2]
		var gap: float = sqrt(track._nearest_main(center.x,center.z,-1)[2])
		check(gap > track.width*.5 + C.OFFROAD_MARGIN + b.width*.5 + b.margin, id + " shortcut obstructs main")
		if b.pad >= 0:
			var kart := Kart.new()
			kart.setup(track, "nardy", "box", center.main, 0, false)
			kart.x = center.x
			kart.z = center.z
			kart.branch = i
			kart.branch_at = b.pad
			kart.speed = 40.0
			kart.heading = atan2(center.tx,center.tz)
			kart.travel = kart.heading
			kart.step(DRIVE, 1.0/60.0)
			check(kart.vy > 0.0 and kart.boost_time > 0.0, id + " hop pad failed")
			kart.free()
