extends Node3D
## One race: the karts, bots, items, Treat Bags, hazards, bumping and positions.
## A port of src/race.js from the web version (the parts a single machine needs).

const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")
const SpeedFeedback = preload("res://scripts/speed_feedback.gd")
const BoostChain = preload("res://scripts/boost_chain.gd")
const Racecraft = preload("res://scripts/racecraft.gd")
const Passing = preload("res://scripts/passing.gd")
const Models = preload("res://scripts/models.gd")

var track  ## the track.gd node being raced on
var karts: Array = []  ## every kart; the player's is the first
var order: Array = []  ## the karts sorted first to last
var time := 0.0  ## seconds since the start
var countdown := C.COUNTDOWN_TIME  ## seconds left before the start
## Treat Bags as { x, z, respawn, look }: position, seconds until it reappears (0 = there now), and its model.
var bags: Array[Dictionary] = []
## Loose items on the track as { type, x, z, vx, vz, index, life, owner, age, look }:
## type is "yarn", "hairball" or "cucumber"; v is velocity (m/s); owner is the kart that used it.
var objects: Array[Dictionary] = []
var trial := false
var rolling := false
var kitchen_grid := []  ## Retain the solo lineup for a same-grid comparison.
var catchup_percent := 8
var _leader_progress := 0.0
var _rush := true  ## Disabled only by the old comparison test.
var splits: Array[float] = []
var _lap_start := -1.0
var start_grade := -1  ## waiting, early, good, perfect
var _launched := false
var me := 0  ## which kart this machine's player drives, or -1 on the server
## True if this machine decides shared things (items, places, finishing): solo play and the server.
## A phone in a multiplayer race sets it false and follows the server's snapshots.
var authority := true
var item_requested := false  ## set when the player presses Item without authority; the network code asks the server and clears it
var _next_id := 1  ## id the next loose item will get
var _item_was_down := false  ## whether the player's Item button was held last step, to act once per press
var _skids: MultiMesh  ## tyre marks: dark strips left on the road by drifting karts, drawn in one batch
var _next_skid := 0  ## which mark is reused next
var _models := true  ## false in tests: nothing is drawn


## Builds a solo race on a track: the player (first driver) at the back of the grid, seven bots ahead.
##   start_at - lap fraction the grid is placed at (0 = the start line; other values are for testing)
func setup(on_track, player_cat := "nardy", player_kart := "box", models := true, start_at := 0.0,
		percent := 8, rematch: Array = []) -> void:
	var compare: bool = on_track.room_id == "kitchen" and not rolling and not trial
	var drivers: Array = rematch if compare else []
	if drivers.is_empty():
		drivers = fill_with_bots([{ "cat": player_cat, "kart": player_kart, "bot": false, "remote": false, "skill": 1.0 }])
	if compare:
		kitchen_grid = drivers
		if percent in [12,16]:
			catchup_percent = percent
	setup_drivers(on_track, drivers, 0, models, start_at)


## Same physics, hazards and pads as a race. No opponents or item pickups.
func setup_trial(on_track, cat: String, kart_id: String, models := true) -> void:
	trial = true
	setup_drivers(on_track, [{"cat": cat, "kart": kart_id, "bot": false, "remote": false, "skill": 1.0}], 0, models)


## Kitchen practice uses a flying start. The first rival is three samples
## ahead on the same line, with six other karts racing up from behind.
func setup_passing(on_track, cat: String, kart_id: String, instant: bool, models := true, fixed_grid := false) -> void:
	rolling = true
	if fixed_grid:
		var drivers := [{"cat":cat,"kart":kart_id,"bot":false,"remote":false,"skill":1.0}]
		for rival in C.CATS:
			if rival==cat or drivers.size()>=C.MAX_PLAYERS:
				continue
			var i := drivers.size()-1
			drivers.append({"cat":rival,"kart":C.KARTS[i%C.KARTS.size()],"bot":true,"remote":false,"skill":C.BOT_SKILLS[i]})
		setup_drivers(on_track,drivers,0,models)
	else:
		setup(on_track,cat,kart_id,models)
	for i in karts.size():
		var k = karts[i]
		k.passing.instant = instant
		var back := 22 if i==0 else (19 if i==1 else 25+(i-2)/2*3)
		var side := 0.0 if i<2 else (-5.0 if i%2 else 5.0)
		k.track_index = track.samples.size()-back
		var s: Dictionary = track.samples[k.track_index]
		k.x = s.x+s.nx*side
		k.z = s.z+s.nz*side
		k.heading = atan2(s.tx,s.tz)
		k.travel = k.heading
		k.lateral = side
		k.progress = -float(back)
		k.speed = 48.0
		k.place = 2 if i==0 else (1 if i==1 else i+1)
		if i==1:
			k.lane = 0.0
			k.skill = karts[0].skill*.97
		if models:
			k.draw(0.0)
	order.sort_custom(func(a,b): return a.place < b.place)


## Both versions share the flying start, rival and handling.
func setup_speed(on_track, cat: String, kart_id: String, enhanced: bool, models := true) -> void:
	_rush = enhanced
	setup_passing(on_track,cat,kart_id,false,models,true)


## Tops a driver list up to MAX_PLAYERS with bots in random karts, taking the cats nobody chose.
static func fill_with_bots(drivers: Array) -> Array:
	var free: Array = C.CATS.filter(func(c): return not drivers.any(func(d): return d.cat == c))
	free.shuffle()
	var skills := C.BOT_SKILLS.duplicate()
	skills.shuffle()
	var all := drivers.duplicate()
	while all.size() < C.MAX_PLAYERS:
		all.append({ "cat": free[all.size() % free.size()], "kart": C.KARTS[randi() % C.KARTS.size()], "bot": true, "remote": false, "skill": skills[all.size() % skills.size()] })
	return all


## The server also hands a departing player's kart to a bot mid-race.
func assign_bot(k) -> void:
	k.is_bot = true
	if not trial and not rolling and track.room_id == "kitchen":
		k.brain = Racecraft.new(k.cat_id)


## Builds a race from a driver list.
##   drivers  - one per kart: { cat, kart, bot, remote, skill }. bot = the computer drives it; remote = another
##              machine simulates it (in multiplayer: on a phone, everyone but you; on the server, the humans)
##   my_index - which kart this machine's player drives, or -1 on the server
func setup_drivers(on_track, drivers: Array, my_index := 0, models := true, start_at := 0.0) -> void:
	track = on_track
	me = my_index
	_models = models
	var n: int = track.samples.size()
	var count := drivers.size()
	for i in count:
		var d: Dictionary = drivers[i]
		var row := count - 1 - i  # grid slot counted from the front; the first driver starts at the back
		var back := C.GRID_FIRST_ROW + (row / 2) * C.GRID_ROW_GAP  # samples behind the start line
		var stats: Dictionary = C.KART_INFO[d.kart]
		var k = Node3D.new()
		k.set_script(Kart)
		add_child(k)
		k.setup(track, d.cat, d.kart, posmod(int(start_at * n) - back, n), (1.0 if row % 2 else -1.0) * C.GRID_SIDE_OFFSET, models)
		k.progress = -float(back)
		k.place = row + 1
		k.remote = d.remote
		k.chain = BoostChain.new()
		k.chain.window += stats.get("link_extra",0.0)
		if not trial:
			k.passing = Passing.new()
		if d.bot:
			assign_bot(k)
			k.lane = (float((i * 3) % count) / maxi(1, count - 1) - 0.5) * 2.0 * C.BOT_LANE_SPREAD
		k.skill = d.skill * C.speed_factor(stats)
		k.accel_mult = 1.0 + (stats.accel - 3) * C.ACCEL_PER_STAT
		k.turn_mult = 1.0 + (stats.handling - 3) * C.HANDLING_PER_STAT
		if _rush and i == me and not k.remote and not k.is_bot:
			k.feedback = SpeedFeedback.new()
			if models:
				k.feedback.attach(k)
		karts.append(k)
	if models:
		track.set_rush_inlays(_rush)
	order = karts.duplicate()
	if models:
		_skids = MultiMesh.new()
		_skids.transform_format = MultiMesh.TRANSFORM_3D
		var strip := QuadMesh.new()
		strip.size = Vector2(0.24, 1.0)  # one metre long: each mark is stretched to the distance driven since the last
		strip.orientation = PlaneMesh.FACE_Y  # lying flat
		var rubber := StandardMaterial3D.new()
		rubber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rubber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rubber.albedo_color = Color(0.11, 0.08, 0.06, 0.16)
		strip.material = rubber
		_skids.mesh = strip
		_skids.instance_count = C.SKID_COUNT
		for i in C.SKID_COUNT:
			_skids.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))  # hidden until used
		var marks := MultiMeshInstance3D.new()
		marks.multimesh = _skids
		add_child(marks)
	if trial:
		return
	for index in track.bags:
		var s: Dictionary = track.samples[index]
		for lateral in C.BAG_LATERALS:
			var bag := { "x": s.x + s.nx * lateral, "z": s.z + s.nz * lateral, "respawn": 0.0, "look": null }
			if models:
				bag.look = Models.fitted("prop-treatbag", 2.4)
				bag.look.position = Vector3(bag.x, track.ground_y(bag.x, bag.z, index) + 0.8, bag.z)
				add_child(bag.look)
			bags.append(bag)


## Picks a random item a kart in this place is allowed to get.
static func roll_item(place: int, kart_count: int) -> String:
	var rank := float(place - 1) / maxi(1, kart_count - 1)  # 0 = first place, 1 = last
	var allowed: Array = C.ITEMS.keys().filter(func(name): return rank >= C.ITEMS[name].from and rank <= C.ITEMS[name].to)
	return allowed[randi() % allowed.size()]


## Changes a physics value on a kart. If another machine simulates that kart, the change is also queued
## in its nudges so the network code can deliver it there.
static func _nudge(k, field: String, value) -> void:
	if field=="boost_time":
		k.item_boost(value)
	else:
		k.set(field, value)
	if k.remote:
		k.nudges.append([field, value])


## Applies an effect to a kart, unless Zoomies or a Box Fort protects it.
## effect: "stun", "slow", "startle", "laser", "slip" or "bounce".
static func hit(k, effect: String) -> void:
	if k.zoomies_time > 0.0:
		return
	if k.shield_time > 0.0:
		k.shield_time = 0.0  # the shield absorbs one hit
		return
	if k.feedback:
		k.feedback.cancel()
	if k.chain:
		k.chain.clear()
	if k.remote:
		k.nudges.append(["clear_draft", true])
	elif k.passing:
		k.passing.clear(k)
	match effect:
		"stun": k.stun_time = C.HIT_STUN_TIME
		"slow": k.slow_time = C.SLOW_TIME
		"startle":
			k.slow_time = C.SLOW_TIME
			if k.y == 0.0:
				_nudge(k, "vy", C.STARTLE_JUMP)
		"slip": k.slip_time = C.SLIP_TIME
		"bounce":
			if k.y == 0.0:
				_nudge(k, "vy", C.BOUNCE_JUMP)
		"laser":
			k.laser_time = C.LASER_TIME
			k.laser_dir = -1.0 if randf() < 0.5 else 1.0


## Uses the kart's held item, if it has one.
func use_item(k) -> void:
	var item: String = k.item
	k.item = ""
	match item:
		"catnip": _nudge(k, "boost_time", maxf(k.boost_time, C.CATNIP_TIME))
		"zoomies":
			k.zoomies_time = C.ZOOMIES_TIME
			_nudge(k, "boost_time", C.ZOOMIES_TIME)
		"boxfort": k.shield_time = C.SHIELD_TIME
		"yarn": _drop(k, "yarn", 1.0, C.YARN_SPEED, C.YARN_LIFE)
		"hairball": _drop(k, "hairball", -1.0, 0.0, C.TRAP_LIFE)
		"cucumber": _drop(k, "cucumber", -1.0, 0.0, C.TRAP_LIFE)
		"laser":
			if k.place > 1:
				hit(order[k.place - 2], "laser")  # the kart one place ahead
		"spray":
			for o in karts:
				if o.place < k.place and Vector2(o.x - k.x, o.z - k.z).length() < C.SPRAY_RANGE:
					hit(o, "slow")


## Puts a loose item on the track in front of (side 1) or behind (side -1) a kart.
func _drop(k, type: String, side: float, speed: float, life: float) -> void:
	var forward := Vector2(sin(k.heading), cos(k.heading))
	var o := { "type": type, "x": k.x + forward.x * side * C.DROP_DISTANCE, "z": k.z + forward.y * side * C.DROP_DISTANCE,
		"vx": forward.x * speed, "vz": forward.y * speed, "index": k.track_index, "branch": k.branch, "life": life, "owner": k, "age": 0.0, "look": null, "id": _next_id }
	_next_id += 1
	if _models:
		o.look = Models.fitted("prop-" + type, 2.2)
		add_child(o.look)
	objects.append(o)


## Upper rails cross over active roads. A kart, item or hazard on the other deck cannot make contact.
func _on_shelf(k) -> bool:
	return k.branch >= 0 and track.branches[k.branch].samples[k.branch_at].get("high", false)


## The zone hazards a kart is in right now: switched on, and the kart on the ground within their stretch.
func _zones_around(k) -> Array:
	if k.y != 0.0 or k.branch >= 0 or absf(k.lateral) > track.width * .5:
		return []
	return track.hazards.filter(func(h):
		return h.is_zone and track.in_zone(k.track_index, h.index, h.length) and track.zone_on(h, time) \
			and absf(k.lateral - track.clear_lane(h, time)) >= C.SAFE_HALF)


## Each machine runs the draft for its own drivers only. The existing
## snapshots already carry boost time and velocity for the other karts.
func _passing_step(dt: float) -> void:
	if not trial:
		for k in karts:
			if not k.remote:
				k.passing.step(k,karts,dt)
	# The client and solo race both reach this point after local movement.
	if me >= 0 and karts[me].feedback:
		karts[me].feedback.update(karts[me],karts,time,dt)


## Only the two opt-in Kitchen solo settings use distance. Lap progress
## keeps shortcuts comparable and counts through the start line.
func catchup(k) -> float:
	if catchup_percent != 8:
		var metres: float = (_leader_progress-k.progress)*C.SAMPLE_SPACING
		return (float(catchup_percent)/100.0)*smoothstep(10.0,150.0,metres)
	return C.CATCHUP_MAX * (k.place - 1) / maxf(1.0, karts.size() - 1)


## Advances the whole race by dt seconds. `mine` is the player's input:
## { steer, brake, drift, item } (item: the Item button is held).
func step(mine: Dictionary, dt: float) -> void:
	if countdown > 0.0:
		if not rolling and not _launched and me >= 0 and start_grade < 0 and mine.get("launch",false):
			start_grade = 2 if countdown <= C.PERFECT_WINDOW else (1 if countdown <= C.START_WINDOW else 0)
		countdown = maxf(0.0, countdown - dt)
		return
	# Local physics owns launch timing even when a snapshot skips GO.
	if not _launched:
		_launched = true
		if me >= 0 and start_grade > 0:
			karts[me].earn_boost(C.START_BOOST[start_grade])
	time += dt
	var n: int = track.samples.size()
	var item_pressed: bool = mine.get("item", false) and not _item_was_down
	_item_was_down = mine.get("item", false)

	if catchup_percent != 8:
		# One pre-movement reference for every kart. A finished kart's
		# autopilot must never pull the reference past the finish.
		_leader_progress = -INF
		for k in karts:
			_leader_progress = maxf(_leader_progress,k.progress)
		_leader_progress = minf(_leader_progress,C.LAPS*n)

	# Everyone plans from the same grid, including on a dedicated server.
	for k in karts:
		if k.brain and not k.remote and k.finish_time < 0:
			k.brain.plan(k,karts,time)
	for k in karts:
		for timer in ["stun_time", "slow_time", "slip_time", "safe_time", "shield_time", "laser_time", "zoomies_time"]:
			k.set(timer, maxf(0.0, k.get(timer) - dt))
		var driven: bool = k.is_bot or k.finish_time >= 0.0  # the computer takes over a finished kart
		# Items: bots wait a moment then use theirs; the player uses theirs on a button press.
		if k.remote:
			# Another machine simulates this kart; glide it along its last known course until the next update.
			k.x += sin(k.travel) * k.speed * dt
			k.z += cos(k.travel) * k.speed * dt
			if authority and k.finish_time < 0.0 and k.progress >= C.LAPS * n:
				k.finish_time = time
			continue
		if authority and driven and k.item != "":
			k.item_timer -= dt
			if k.item_timer <= 0.0:
				use_item(k)
		elif not driven and item_pressed and k.item != "":
			if authority:
				use_item(k)
			else:
				item_requested = true  # the server owns items; ask it
		# Top speed: driver skill, plus catch-up for karts further back, minus any item effects.
		k.speed_mult = (k.skill + catchup(k)) \
			* (C.STUN_SPEED_MULT if k.stun_time > 0.0 else 1.0) * (C.SLOW_SPEED_MULT if k.slow_time > 0.0 else 1.0)
		if k.zoomies_time > 0.0:
			k.offroad = false  # Zoomies ignores off-road
		# Zones the kart is driving through change its grip and top speed, and may shove it sideways.
		k.grip_mult = C.SLIP_GRIP_MULT if k.slip_time > 0.0 else 1.0
		var push := 0.0
		for h in _zones_around(k):
			k.grip_mult *= h.grip
			k.speed_mult *= h.speed
			push += h.push
		var control: Dictionary = k.bot_input(time) if driven else mine
		if k.stun_time > 0.0:
			control = { "steer": 0.0, "brake": false, "drift": false }  # spun out: no control
		elif k.laser_time > 0.0:
			control = { "steer": clampf(control.steer + k.laser_dir * C.LASER_PULL, -1.0, 1.0), "brake": control.brake, "drift": control.drift }
		k.step(control, dt, time)
		if trial and k.finish_time < 0.0 and k.progress >= 0:
			if _lap_start < 0:
				_lap_start = time
			elif k.progress >= (splits.size()+1)*n:
				splits.append(time - _lap_start)
				_lap_start = time
		var s: Dictionary = track.samples[k.track_index]  # (zones are only on the main road)
		k.x += s.nx * push * dt
		k.z += s.nz * push * dt
		if authority and k.finish_time < 0.0 and k.progress >= C.LAPS * n:
			k.finish_time = time
	if not authority:
		_passing_step(dt)
		_glide_objects(dt)
		return  # everything below is decided by the server

	# Track hazards: movers affect a kart that touches them, zones with an effect a kart inside them.
	for k in karts:
		if k.safe_time > 0.0 or k.y > 0.0 or _on_shelf(k):
			continue
		var effect := ""
		for h in track.hazards:
			if h.is_zone:
				continue
			var at: Vector2 = track.mover_at(h, time)
			if Vector2(k.x - at.x, k.z - at.y).length() < h.size / 2.0 + 1.0:
				effect = h.effect
		for h in _zones_around(k):
			if h.effect != "none":
				effect = h.effect
		if effect != "":
			k.safe_time = C.HAZARD_SAFE_TIME
			hit(k, effect)

	# Treat Bags: a kart with no item that touches one gets a random item.
	for bag in bags:
		bag.respawn = maxf(0.0, bag.respawn - dt)
		if bag.respawn > 0.0:
			continue
		for k in karts:
			if k.item == "" and k.y < 1.0 and Vector2(k.x - bag.x, k.z - bag.z).length() < C.BAG_RADIUS and not _on_shelf(k):
				k.item = roll_item(k.place, karts.size())
				k.item_timer = randf_range(C.BOT_ITEM_DELAY[0], C.BOT_ITEM_DELAY[1])
				bag.respawn = C.ITEM_BOX_RESPAWN
				break

	# Loose items: move, bounce off walls, and hit the first kart they touch.
	var wall: float = track.width / 2.0 + C.OFFROAD_MARGIN
	for o in objects:
		o.life -= dt
		o.age += dt
		o.x += o.vx * dt
		o.z += o.vz * dt
		var loc: Array = track.locate(o.x, o.z, o.index, o.branch)
		o.index = loc[0]
		o.branch = loc[2]
		var elevated: bool = track.sample_of(loc).get("high", false)
		var reach: float = wall if loc[2] < 0 else track.branches[loc[2]].width / 2.0 + track.branches[loc[2]].margin
		if absf(loc[1]) > reach:
			var s: Dictionary = track.sample_of(loc)
			var into: float = o.vx * s.nx + o.vz * s.nz  # speed toward the wall
			if into * loc[1] > 0.0:  # reflect, only if still heading outward
				o.vx -= 2.0 * into * s.nx
				o.vz -= 2.0 * into * s.nz
		for k in karts:
			# A yarn ball cannot hit the kart that threw it for its first half second.
			if k.y < 1.0 and elevated == _on_shelf(k) and not (k == o.owner and o.age < 0.5) and Vector2(k.x - o.x, k.z - o.z).length() < C.HAZARD_RADIUS:
				hit(k, "startle" if o.type == "cucumber" else "stun")
				o.life = 0.0
				break
	for o in objects:
		if o.life <= 0.0 and o.look:
			o.look.queue_free()
	objects = objects.filter(func(o): return o.life > 0.0)

	# Bumping: karts that overlap are pushed apart. A kart with Zoomies spins out the other.
	for a in karts.size():
		for b in range(a + 1, karts.size()):
			var ka = karts[a]
			var kb = karts[b]
			var gap := Vector2(kb.x - ka.x, kb.z - ka.z)
			var dist := gap.length()
			if dist >= 2.0*C.KART_RADIUS or absf(ka.y-kb.y)>1.5 or _on_shelf(ka)!=_on_shelf(kb):
				continue
			for k in [ka,kb]:
				if k.feedback:
					k.feedback.cancel()
				if k.chain:
					k.chain.clear()
				if k.remote:
					k.nudges.append(["clear_draft", true])
				else:
					k.passing.contact(k,kb if k==ka else ka)
			_bump(ka, kb, gap, dist)
			if ka.zoomies_time > 0.0 and kb.stun_time == 0.0:
				hit(kb, "stun")
			if kb.zoomies_time > 0.0 and ka.stun_time == 0.0:
				hit(ka, "stun")

	_passing_step(dt)

	# Positions: finishers by time, then everyone else by distance covered.
	order = karts.duplicate()
	order.sort_custom(func(a, b) -> bool:
		if (a.finish_time >= 0.0) != (b.finish_time >= 0.0):
			return a.finish_time >= 0.0
		return a.finish_time < b.finish_time if a.finish_time >= 0.0 else a.progress > b.progress)
	for i in order.size():
		order[i].place = i + 1


## Separate overlapping tyres and exchange a short impulse along the contact
## normal. Parallel karts can rub without repeatedly knocking each other away.
static func _bump(a, b, gap: Vector2, dist: float) -> void:
	var normal := gap/dist if dist > .001 else Vector2(cos(a.travel), -sin(a.travel))
	var va: Vector2 = Vector2(sin(a.travel),cos(a.travel))*a.speed + a.recoil
	var vb: Vector2 = Vector2(sin(b.travel),cos(b.travel))*b.speed + b.recoil
	var closing := (va-vb).dot(normal)
	var ma: float = a.profile.mass
	var mb: float = b.profile.mass
	var correction := normal * (2.0*C.KART_RADIUS-dist) / (ma+mb)
	a.x -= correction.x*mb
	a.z -= correction.y*mb
	b.x += correction.x*ma
	b.z += correction.y*ma
	if closing < 2.5 or a.impact > .12 or b.impact > .12:
		return
	var impulse := normal * minf(18.0,closing*.82)/(ma+mb)
	_nudge(a, "recoil", (a.recoil-impulse*mb).limit_length(13.0))
	_nudge(b, "recoil", (b.recoil+impulse*ma).limit_length(13.0))
	for k in [a,b]:
		_nudge(k, "impact", clampf(closing/24.0,.22,.86))


func lap_elapsed() -> float:
	return maxf(0.0,time-_lap_start) if _lap_start >= 0 else 0.0


## On a phone in multiplayer: loose items keep moving between the server's updates.
func _glide_objects(dt: float) -> void:
	for o in objects:
		o.x += o.vx * dt
		o.z += o.vz * dt


# ---- Multiplayer snapshots ----
## What the machine simulating a kart owns and reports, and what only the server decides.
const PHYSICS := ["x", "z", "heading", "travel", "speed", "steer", "drift_dir", "drift_time", "boost_time", "y", "track_index", "branch", "branch_at", "trick", "trick_time", "impact", "vy"]
const RULES := ["place", "progress", "finish_time", "item", "stun_time", "slow_time", "slip_time", "shield_time", "laser_time", "laser_dir", "zoomies_time", "is_bot"]


## Server side: everything a phone needs to draw the race right now.
func snapshot() -> Dictionary:
	return {
		"countdown": countdown, "time": time,
		"karts": karts.map(func(k): return (PHYSICS + RULES).map(func(f): return k.get(f))),
		"bags": bags.map(func(b): return b.respawn),
		"objects": objects.map(func(o): return [o.id, o.type, o.x, o.z, o.vx, o.vz, o.index, o.branch]),
	}


## Phone side: brings this race up to date with a server snapshot. The player's own kart keeps its own
## physics and takes only the values the server decides.
func apply_snapshot(snap: Dictionary) -> void:
	countdown = snap.countdown
	time = snap.time
	var fields := PHYSICS + RULES
	for i in mini(karts.size(), snap.karts.size()):
		var was_bot: bool = karts[i].is_bot
		for j in fields.size():
			if i != me or j >= PHYSICS.size():
				karts[i].set(fields[j], snap.karts[i][j])
		if not was_bot and karts[i].is_bot:
			assign_bot(karts[i])
		if karts[i].remote:
			karts[i].sync_lane()
	for i in mini(bags.size(), snap.bags.size()):
		bags[i].respawn = snap.bags[i]
	var known := {}
	for o in objects:
		known[o.id] = o
	var now: Array[Dictionary] = []
	for row in snap.objects:
		var o: Dictionary = known.get(row[0], { "id": row[0], "type": row[1], "life": 1.0, "age": 1.0, "owner": null, "look": null })
		o.x = row[2]; o.z = row[3]; o.vx = row[4]; o.vz = row[5]; o.index = row[6]
		o.branch = row[7] if row.size() > 7 else -1
		if o.look == null and _models:
			o.look = Models.fitted("prop-" + o.type, 2.2)
			add_child(o.look)
		known.erase(row[0])
		now.append(o)
	for gone in known.values():
		if gone.look:
			gone.look.queue_free()
	objects = now
	order = karts.duplicate()
	order.sort_custom(func(a, b) -> bool: return a.place < b.place)


## Moves every model to match the race.
func draw(dt: float) -> void:
	track.animate_strips(time)
	for k in karts:
		k.draw(dt)
		# Tyre marks under the rear wheels of a drifting kart.
		k.skid_run += absf(k.speed) * dt
		if k.drift_dir != 0 and k.y == 0.0 and k.skid_run > C.SKID_EVERY and absf(k.lateral) < (track.branches[k.branch].width if k.branch >= 0 else track.width) / 2.0:  # (only on the road itself, not the grass)
			var along: Basis = k.global_basis  # lying on the road as the kart does, hills and banking included
			var run: float = minf(k.skid_run, 4.0) + 0.1  # length of this mark (m): back to where the last one ended
			k.skid_run = 0.0
			for side in [-1.4, 1.4]:
				var at: Vector3 = k.position + along * Vector3(side, 0.09, -1.2 - run / 2.0)
				_skids.set_instance_transform(_next_skid, Transform3D(along * Basis.from_scale(Vector3(1.0, 1.0, run)), at))
				_next_skid = (_next_skid + 1) % C.SKID_COUNT
	for bag in bags:
		bag.look.visible = bag.respawn == 0.0
		bag.look.rotation.y += dt * 2.0
	for o in objects:
		o.look.position = Vector3(o.x, track.ground_y(o.x, o.z, o.index, o.branch), o.z)
		if o.type == "yarn":
			o.look.rotation.y += dt * 8.0  # rolling
	for i in track.hazard_looks.size():
		var h: Dictionary = track.hazards[i]
		var look: Node3D = track.hazard_looks[i]
		if h.is_zone:
			var active: bool = track.zone_on(h, time)
			var warning: bool = not active and track.zone_on(h, time + .8)
			var intensity := .17 + .3 * absf(sin(time*13.0)) if warning else .07
			look.material_override.set_shader_parameter("strength", .78 if active else intensity)
			look.material_override.set_shader_parameter("safe_center", track.clear_lane(h, time))
		else:
			var at: Vector2 = track.mover_at(h, time)
			var to := Vector3(at.x, track.ground_y(at.x, at.y), at.y)
			if to.distance_to(look.position) > 0.01:
				look.rotation.y = atan2(to.x - look.position.x, to.z - look.position.z)  # face the way it moves
			look.position = to
