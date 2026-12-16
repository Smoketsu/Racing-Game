extends SceneTree
## Matched Kitchen races. 0 = current, 1 = items, 2 = rival/lap, 3 = both.
## 4 = existing Kitchen planner on another course, 5 = boost overlap guard alone.
## godot --headless -s tests/awareness_grid.gd -- 0 0 12
const Config = preload("res://scripts/config.gd")
const IDLE := {"steer":0.0,"brake":false,"drift":false}
const DT := 1.0/20.0
const SEEDS := [91271,7288,35311,13379,9143,25651,8880,19026,10457,72219,21454,47301]
const ATTACKS := ["yarn","cucumber","hairball","spray","laser"]

class MeasuredRace extends "res://scripts/race.gd":
	var attacks := 0
	var hits := 0
	var successes := 0
	var used := 0
	var stale := 0
	var resolved := {}
	var serial := 0

	func use_item(k) -> void:
		if k!=karts[0] and k.finish_time < 0:
			used += 1
			if k.item in ATTACKS:
				attacks += 1
				serial += 1
			if k.item in ["catnip","zoomies"] and (k.boost_time>.3 or k.stun_time>0):
				stale += 1
		var before := objects.size()
		super.use_item(k)
		if objects.size()>before:
			objects.back().attempt = serial if k!=karts[0] and k.finish_time<0 else -1

	func item_hit(source, recipient, effect: String, obj: Dictionary = {}) -> void:
		if source and source!=karts[0] and source!=recipient and recipient.finish_time<0 and recipient.shield_time<=0 and recipient.zoomies_time<=0:
			var event: int = obj.get("attempt",serial if source.finish_time<0 else -1)
			if event>0:
				hits += 1
				if not resolved.has(event):
					resolved[event] = true
					successes += 1
		super.item_hit(source,recipient,effect,obj)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := int(args[0])
	var course: String = args[3] if args.size()>3 else "kitchen"
	if mode<0 or mode>5 or (course!="kitchen" and mode not in [0,4]) or (course=="kitchen" and mode==4):
		quit(2)
		return
	var track = load("res://tracks/"+course+".tscn").instantiate()
	track.build()
	for index in range(int(args[1]),int(args[2])):
		var row := simulate(track,mode,index,"--pack" in args)
		print("RESULT ",JSON.stringify(row))
		if not row.finished:
			quit(1)
			return
	track.free()
	quit()


func simulate(track, mode: int, index: int, pack: bool) -> Dictionary:
	seed(SEEDS[index])
	var race := MeasuredRace.new()
	var id: String = Config.KARTS[index%Config.KARTS.size()]
	race.setup(track,"nardy",id,false)
	race.countdown = 0
	# A repeatable proxy for the local player uses the same autopilot and
	# random item delay in every arm. Only the seven opponents get new AI.
	var player = race.karts[0]
	player.is_bot = true
	# Sensitivity check for a driver who stays with the pack.
	if pack:
		player.skill *= .91
	if mode==4:
		# Separate rollout test of the existing Kitchen planner, never the
		# experimental awareness changes, on the other eleven courses.
		for k in race.karts.slice(1):
			k.brain = preload("res://scripts/racecraft.gd").new(k.cat_id)
	elif mode:
		var candidate = load("res://tests/awareness_bot.gd")
		for k in race.karts:
			if k.brain:
				k.brain = candidate.new(k.cat_id)
				k.brain.mode = mode
	var n: int = track.samples.size()
	var ahead := {}
	var touches := {}
	var row := {"pack":pack,"course":track.room_id,"mode":mode,"seed":SEEDS[index],"kart":id,"clean":0,"late":0,"near":0.0,"close":0.0,"contacts":0,"off":0.0,"revenge":0,"push":0,"memory":0,"finished":false}
	var observed := 0.0
	while race.time<220 and race.karts.any(func(k):return k.finish_time<0):
		race.step(IDLE,DT)
		var nearby := false
		for i in race.karts.size():
			var k = race.karts[i]
			if k.finish_time>=0:
				continue
			if k.offroad:
				row.off += DT
			for j in i:
				var o = race.karts[j]
				var key: int = i*8+j
				var delta := Vector2(k.x-o.x,k.z-o.z)
				if o.finish_time>=0 or delta.length_squared()>900:
					ahead.erase(key)
					continue
				if absf(k.y-o.y)<=1.5 and delta.length_squared()<9.01 and race._on_shelf(k)==race._on_shelf(o):
					if race.time-touches.get(key,-2.)>.5:
						row.contacts += 1
					touches[key] = race.time
					ahead.erase(key)
					if mode & 2:
						if k.brain: k.brain.remember(o,race.time)
						if o.brain: o.brain.remember(k,race.time)
					continue
				if k.branch!=o.branch or absf(k.progress-o.progress)>12:
					ahead.erase(key)
					continue
				if j==0 and delta.length_squared()<625:
					nearby = true
				var s: Dictionary = track.samples[k.track_index] if k.branch<0 else track.branches[k.branch].samples[k.branch_at]
				var lead: float = delta.x*s.tx+delta.y*s.tz
				if absf(lead)>Config.KART_LENGTH:
					if ahead.get(key,lead)*lead<0:
						row.clean += 1
						if minf(k.progress,o.progress)>=2*n: row.late += 1
						var overtaken = o if lead>0 else k
						var passer = k if lead>0 else o
						if mode & 2 and overtaken.brain:
							overtaken.brain.remember(passer,race.time)
					ahead[key] = lead
		if race.time>=10 and player.finish_time<0:
			observed += DT
			if nearby: row.near += DT
	row.close = row.near/observed
	row.finished = race.karts.all(func(k):return k.finish_time>=0)
	row.gap = race.order[1].finish_time-race.order[0].finish_time
	row.spread = race.order[-1].finish_time-race.order[0].finish_time
	row.place = player.place
	row.used = race.used
	row.stale = race.stale
	row.attacks = race.attacks
	row.hits = race.hits
	row.success = race.successes
	if mode & 2:
		for k in race.karts:
			if k.brain:
				row.memory += k.brain.memories
				row.revenge += k.brain.answers
				row.push += k.brain.late
	race.free()
	return row
