extends Node3D
## One race: the karts, bots, items, Treat Bags, hazards, bumping and positions.
## A port of src/race.js from the web version (the parts a single machine needs).

const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")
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
var _item_was_down := false  ## whether the player's Item button was held last step, to act once per press
var _models := true  ## false in tests: nothing is drawn


## Builds the race on a track: the player (first driver) at the back of the grid, bots ahead.
##   start_at - lap fraction the grid is placed at (0 = the start line; other values are for testing)
func setup(on_track, player_cat := "nardy", player_kart := "box", models := true, start_at := 0.0) -> void:
	track = on_track
	_models = models
	var n: int = track.samples.size()
	var skills := C.BOT_SKILLS.duplicate()
	skills.shuffle()
	var cats: Array = C.CATS.filter(func(c): return c != player_cat)
	cats.shuffle()
	for i in C.MAX_PLAYERS:
		var row := C.MAX_PLAYERS - 1 - i  # grid slot counted from the front; the player (i = 0) starts at the back
		var back := C.GRID_FIRST_ROW + (row / 2) * C.GRID_ROW_GAP  # samples behind the start line
		var k = Node3D.new()
		k.set_script(Kart)
		add_child(k)
		var id: String = player_kart if i == 0 else C.KARTS[randi() % C.KARTS.size()]
		var stats: Dictionary = C.KART_INFO[id]
		k.setup(track, player_cat if i == 0 else cats[i - 1], id,
			posmod(int(start_at * n) - back, n), (1.0 if row % 2 else -1.0) * C.GRID_SIDE_OFFSET, models)
		k.progress = -float(back)
		k.place = row + 1
		k.is_bot = i > 0
		if k.is_bot:
			k.skill = skills[i - 1]
			k.lane = (float((i * 3) % C.MAX_PLAYERS) / (C.MAX_PLAYERS - 1) - 0.5) * 2.0 * C.BOT_LANE_SPREAD
		k.skill *= 1.0 + (stats.speed - 3) * C.SPEED_PER_STAT  # the kart's stats
		k.accel_mult = 1.0 + (stats.accel - 3) * C.ACCEL_PER_STAT
		k.turn_mult = 1.0 + (stats.handling - 3) * C.HANDLING_PER_STAT
		karts.append(k)
	order = karts.duplicate()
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


## Applies an effect to a kart, unless Zoomies or a Box Fort protects it.
## effect: "stun", "slow", "startle", "laser", "slip" or "bounce".
static func hit(k, effect: String) -> void:
	if k.zoomies_time > 0.0:
		return
	if k.shield_time > 0.0:
		k.shield_time = 0.0  # the shield absorbs one hit
		return
	match effect:
		"stun": k.stun_time = C.HIT_STUN_TIME
		"slow": k.slow_time = C.SLOW_TIME
		"startle":
			k.slow_time = C.SLOW_TIME
			if k.y == 0.0:
				k.vy = C.STARTLE_JUMP
		"slip": k.slip_time = C.SLIP_TIME
		"bounce":
			if k.y == 0.0:
				k.vy = C.BOUNCE_JUMP
		"laser":
			k.laser_time = C.LASER_TIME
			k.laser_dir = -1.0 if randf() < 0.5 else 1.0


## Uses the kart's held item, if it has one.
func use_item(k) -> void:
	var item: String = k.item
	k.item = ""
	match item:
		"catnip": k.boost_time = maxf(k.boost_time, C.CATNIP_TIME)
		"zoomies":
			k.zoomies_time = C.ZOOMIES_TIME
			k.boost_time = C.ZOOMIES_TIME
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
		"vx": forward.x * speed, "vz": forward.y * speed, "index": k.track_index, "life": life, "owner": k, "age": 0.0, "look": null }
	if _models:
		o.look = Models.fitted("prop-" + type, 2.2)
		add_child(o.look)
	objects.append(o)


## The zone hazards a kart is in right now: switched on, and the kart on the ground within their stretch.
func _zones_around(k) -> Array:
	return track.hazards.filter(func(h): return h.is_zone and k.y == 0.0 and k.branch < 0 and track.zone_on(h, time) and track.in_zone(k.track_index, h.index, h.length))


## Advances the whole race by dt seconds. `mine` is the player's input:
## { steer, brake, drift, item } (item: the Item button is held).
func step(mine: Dictionary, dt: float) -> void:
	if countdown > 0.0:
		countdown -= dt
		return
	time += dt
	var n: int = track.samples.size()
	var item_pressed: bool = mine.get("item", false) and not _item_was_down
	_item_was_down = mine.get("item", false)

	for k in karts:
		for timer in ["stun_time", "slow_time", "slip_time", "safe_time", "shield_time", "laser_time", "zoomies_time"]:
			k.set(timer, maxf(0.0, k.get(timer) - dt))
		var driven: bool = k.is_bot or k.finish_time >= 0.0  # the computer takes over a finished kart
		# Items: bots wait a moment then use theirs; the player uses theirs on a button press.
		if driven and k.item != "":
			k.item_timer -= dt
			if k.item_timer <= 0.0:
				use_item(k)
		elif not driven and item_pressed and k.item != "":
			use_item(k)
		# Top speed: driver skill, plus catch-up for karts further back, minus any item effects.
		k.speed_mult = (k.skill + C.CATCHUP_MAX * (k.place - 1) / maxf(1.0, karts.size() - 1)) \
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
		var control: Dictionary = k.bot_input() if driven else mine
		if k.stun_time > 0.0:
			control = { "steer": 0.0, "brake": false, "drift": false }  # spun out: no control
		elif k.laser_time > 0.0:
			control = { "steer": clampf(control.steer + k.laser_dir * C.LASER_PULL, -1.0, 1.0), "brake": control.brake, "drift": control.drift }
		k.step(control, dt)
		var s: Dictionary = track.samples[k.track_index]  # (zones are only on the main road)
		k.x += s.nx * push * dt
		k.z += s.nz * push * dt
		if k.finish_time < 0.0 and k.progress >= C.LAPS * n:
			k.finish_time = time

	# Track hazards: movers affect a kart that touches them, zones with an effect a kart inside them.
	for k in karts:
		if k.safe_time > 0.0 or k.y > 0.0:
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
			if k.item == "" and k.y < 1.0 and Vector2(k.x - bag.x, k.z - bag.z).length() < C.BAG_RADIUS:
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
		var loc: Array = track.locate(o.x, o.z, o.index)
		o.index = loc[0]
		var reach: float = wall if loc[2] < 0 else track.branches[loc[2]].width / 2.0 + track.branches[loc[2]].margin
		if absf(loc[1]) > reach:
			var s: Dictionary = track.sample_of(loc)
			var into: float = o.vx * s.nx + o.vz * s.nz  # speed toward the wall
			if into * loc[1] > 0.0:  # reflect, only if still heading outward
				o.vx -= 2.0 * into * s.nx
				o.vz -= 2.0 * into * s.nz
		for k in karts:
			# A yarn ball cannot hit the kart that threw it for its first half second.
			if k.y < 1.0 and not (k == o.owner and o.age < 0.5) and Vector2(k.x - o.x, k.z - o.z).length() < C.HAZARD_RADIUS:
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
			if dist >= 2.0 * C.KART_RADIUS or dist == 0.0 or absf(ka.y - kb.y) > 1.5:
				continue
			var shove := gap / dist * (2.0 * C.KART_RADIUS - dist) / 2.0
			ka.x -= shove.x
			ka.z -= shove.y
			kb.x += shove.x
			kb.z += shove.y
			if ka.zoomies_time > 0.0 and kb.stun_time == 0.0:
				hit(kb, "stun")
			if kb.zoomies_time > 0.0 and ka.stun_time == 0.0:
				hit(ka, "stun")

	# Positions: finishers by time, then everyone else by distance covered.
	order = karts.duplicate()
	order.sort_custom(func(a, b) -> bool:
		if (a.finish_time >= 0.0) != (b.finish_time >= 0.0):
			return a.finish_time >= 0.0
		return a.finish_time < b.finish_time if a.finish_time >= 0.0 else a.progress > b.progress)
	for i in order.size():
		order[i].place = i + 1


## Moves every model to match the race.
func draw(dt: float) -> void:
	for k in karts:
		k.draw(dt)
	for bag in bags:
		bag.look.visible = bag.respawn == 0.0
		bag.look.rotation.y += dt * 2.0
	for o in objects:
		o.look.position = Vector3(o.x, track.ground_y(o.x, o.z, o.index), o.z)
		if o.type == "yarn":
			o.look.rotation.y += dt * 8.0  # rolling
	for i in track.hazards.size():
		var h: Dictionary = track.hazards[i]
		var look: Node3D = track.hazard_looks[i]
		if h.is_zone:
			look.material_override.albedo_color.a = 0.75 if track.zone_on(h, time) else 0.12  # a faint patch warns where a blinking zone is
		else:
			var at: Vector2 = track.mover_at(h, time)
			var to := Vector3(at.x, track.ground_y(at.x, at.y), at.y)
			if to.distance_to(look.position) > 0.01:
				look.rotation.y = atan2(to.x - look.position.x, to.z - look.position.z)  # face the way it moves
			look.position = to
