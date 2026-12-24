extends Node
## Multiplayer friend rooms, the same design as the web version: every phone simulates its own kart
## and reports it; the server simulates the bots and decides items, hazards, places and finishing,
## and sends everyone the whole race several times a second.
##
## Run the server with:  godot --headless --path godot -- --server
## It listens for WebSocket connections on PORT, or on the PORT environment variable if a host sets one.
## The MAX_ROOMS environment variable changes how many rooms may be open.

const C = preload("res://scripts/config.gd")
const Race = preload("res://scripts/race.gd")
const PORT := 8090  ## the port the server listens on
const SNAPSHOT_EVERY := 4  ## the server sends the race to the phones every this many steps (60 / 4 = 15 times a second)
const SEND_RATE := 20.0  ## how many times a second a phone sends its kart's state
const FINISH_GRACE := 20.0  ## seconds the server keeps a race running after the last human finishes, so bots can finish
const STRAGGLER_TIME := 60.0  ## seconds the others get once the first human has finished, so nobody can hold up the room
const RACE_LIMIT := 600.0  ## longest a race can run (s), for when every player has walked away
const STEP_RATE := 60  ## race steps the server runs per second; without this it would use a whole processor core
const CONNECT_TIMEOUT := 90.0  ## seconds a phone waits for the server; a sleeping one takes about a minute to wake
const PING_EVERY := 25.0  ## seconds between messages from a waiting phone, so hosts do not close a quiet connection
const CODE_LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"  ## letters used in 4-letter room codes; no I or O, which look like 1 and 0

var main  ## the game (main.gd), told about rooms, race starts and errors; null on the server
var is_server := false
## Phone side: the room this phone is in: { code, players (cat names), you (your seat), racing }, or empty.
var room := {}
## Server side: room code -> { peers (ids, in seat order), info (id -> { cat, kart }), race, track, steps, done_at }.
var _rooms := {}
var max_rooms := 8  ## server side: most rooms open at once; a running race uses about 5% of a processor core
var _room_of := {}  ## server side: peer id -> room code
var _pending: Callable  ## phone side: what to ask the server once connected
var _send_timer := 0.0  ## phone side: seconds since this phone last sent its kart
var _ping_timer := 0.0  ## phone side: seconds since the last ping


## Starts the server.
func host() -> void:
	is_server = true
	Engine.max_fps = STEP_RATE
	var port := int(OS.get_environment("PORT")) if OS.has_environment("PORT") else PORT  # where to listen
	if OS.has_environment("MAX_ROOMS"):
		max_rooms = int(OS.get_environment("MAX_ROOMS"))
	var peer := WebSocketMultiplayerPeer.new()
	var result := peer.create_server(port)
	if result != OK:
		push_error("Could not listen on port %d" % port)
		get_tree().quit(1)  # so the host notices and restarts it
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_leave)
	print("Nardy Racing server listening on port %d, up to %d rooms" % [port, max_rooms])


## Phone side: creates a room (code "") or joins one, connecting to the server first if needed.
func enter(url: String, code: String, cat: String, kart: String) -> void:
	_pending = func() -> void: srv_enter.rpc_id(1, code.to_upper(), cat, kart)
	if multiplayer.multiplayer_peer is WebSocketMultiplayerPeer and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_pending.call()
		return
	var peer := WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = CONNECT_TIMEOUT
	if peer.create_client(url) != OK:
		main.net_error("That server address does not look right.")
		return
	multiplayer.multiplayer_peer = peer
	if not multiplayer.connected_to_server.is_connected(_connected):
		multiplayer.connected_to_server.connect(_connected)
		multiplayer.connection_failed.connect(func() -> void: _dropped("Could not reach the game server."))
		multiplayer.server_disconnected.connect(func() -> void: _dropped("Lost the connection to the game server."))


func _connected() -> void:
	_pending.call()


func _dropped(message: String) -> void:
	room = {}
	multiplayer.multiplayer_peer = null
	main.net_error(message)


## Phone side: leaves the room and disconnects.
func leave() -> void:
	room = {}
	if multiplayer.multiplayer_peer is WebSocketMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null


# ---- Phone to server ----

@rpc("any_peer", "call_remote", "reliable")
func srv_enter(code: String, cat: String, kart: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_server or not C.CATS.has(cat) or not C.KARTS.has(kart):
		return
	if _room_of.has(id):  # already in: they picked another cat or kart, which counts from the next race
		_rooms[_room_of[id]].info[id] = { "cat": cat, "kart": kart }
		_tell(_room_of[id])
		return
	if code == "":
		if _rooms.size() >= max_rooms:
			cl_error.rpc_id(id, "Every room is in use. Try again in a few minutes.")
			return
		while code == "" or _rooms.has(code):
			code = ""
			for i in 4:
				code += CODE_LETTERS[randi() % CODE_LETTERS.length()]
		_rooms[code] = { "peers": [], "info": {}, "race": null, "track": null, "steps": 0, "done_at": -1.0 }
	elif not _rooms.has(code):
		cl_error.rpc_id(id, "No room with that code.")
		return
	elif _rooms[code].peers.size() >= C.MAX_PLAYERS:
		cl_error.rpc_id(id, "That room is full.")
		return
	_rooms[code].peers.append(id)
	_rooms[code].info[id] = { "cat": cat, "kart": kart }
	_room_of[id] = code
	_tell(code)


## Does nothing: its arrival keeps a waiting phone's connection open.
@rpc("any_peer", "call_remote", "reliable")
func srv_ping() -> void:
	pass


@rpc("any_peer", "call_remote", "reliable")
func srv_start(track_id: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	var code: String = _room_of.get(id, "")
	if code == "" or _rooms[code].peers[0] != id or _rooms[code].race != null:
		return  # only the host starts races, and only one at a time
	if not ResourceLoader.exists("res://tracks/%s.tscn" % track_id) or not track_id.is_valid_identifier():
		return
	var r: Dictionary = _rooms[code]
	var drivers: Array = Race.fill_with_bots(r.peers.map(func(p): return { "cat": r.info[p].cat, "kart": r.info[p].kart, "bot": false, "remote": true, "skill": 1.0 }))
	r.track = load("res://tracks/%s.tscn" % track_id).instantiate()
	add_child(r.track)
	r.race = Node3D.new()
	r.race.set_script(Race)
	add_child(r.race)
	r.race.setup_drivers(r.track, drivers, -1, false)
	r.steps = 0
	r.done_at = -1.0
	for seat in r.peers.size():
		cl_start.rpc_id(r.peers[seat], track_id, drivers, seat)
	_tell(code)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func srv_state(values: Array) -> void:
	var kart = _kart_of(multiplayer.get_remote_sender_id())
	if kart == null or kart.is_bot or values.size() != Race.PHYSICS.size():
		return
	for v in values:
		if not (v is float or v is int) or is_nan(v) or is_inf(v):
			return  # reject anything that is not a plain number
	var track = _rooms[_room_of[multiplayer.get_remote_sender_id()]].track
	var index := int(values[Race.PHYSICS.find("track_index")])
	var branch := int(values[Race.PHYSICS.find("branch")])
	if index < 0 or index >= track.samples.size() or branch < -1 or branch >= track.branches.size():
		return
	var at := int(values[Race.PHYSICS.find("branch_at")])
	if branch >= 0 and (at < 0 or at >= track.branches[branch].samples.size()):
		return
	# shortcut: positions are trusted as sent, so a modified phone could cheat; fine for friend rooms, validate movement if rooms go public.
	var before: int = kart.track_index
	for i in values.size():
		kart.set(Race.PHYSICS[i], values[i])
	# Zone contact depends on lane position as well as lap progress.
	kart.sync_lane()
	var n: int = track.samples.size()
	var moved := index - before  # progress is counted here, from the reports
	if moved > n / 2:
		moved -= n
	if moved < -n / 2:
		moved += n
	kart.progress += moved


@rpc("any_peer", "call_remote", "reliable")
func srv_item() -> void:
	var id := multiplayer.get_remote_sender_id()
	var kart = _kart_of(id)
	if kart and not kart.is_bot and kart.finish_time < 0.0 and _rooms[_room_of[id]].race.countdown <= 0.0:
		_rooms[_room_of[id]].race.use_item(kart)


## Server side: the kart a peer is driving in its room's race, or null.
func _kart_of(id: int):
	var code: String = _room_of.get(id, "")
	if code == "" or _rooms[code].race == null:
		return null
	var seat: int = _rooms[code].peers.find(id)
	return _rooms[code].race.karts[seat] if seat >= 0 and seat < _rooms[code].race.karts.size() else null


## Server side: a phone has gone. Its kart is handed to the computer; an empty room is closed.
func _leave(id: int) -> void:
	var code: String = _room_of.get(id, "")
	if code == "":
		return
	var kart = _kart_of(id)
	if kart:
		_rooms[code].race.assign_bot(kart)
		kart.remote = false
	var r: Dictionary = _rooms[code]
	# Seats are positions in `peers`, so during a race a leaver's place is kept (as 0) to hold everyone else's seat.
	if r.race:
		r.peers[r.peers.find(id)] = 0
	else:
		r.peers.erase(id)
	r.info.erase(id)
	_room_of.erase(id)
	if r.peers.all(func(p): return p == 0):
		_end_race(code)
		_rooms.erase(code)
	else:
		# Let simultaneous disconnects finish before sending room updates.
		_tell.call_deferred(code)


func _end_race(code: String) -> void:
	var r: Dictionary = _rooms[code]
	if r.race:
		r.race.queue_free()
		r.track.queue_free()
		r.race = null
		r.track = null
	r.peers = r.peers.filter(func(p): return p != 0)


## Server side: sends everyone in a room its current state.
func _tell(code: String) -> void:
	if not _rooms.has(code):
		return
	var r: Dictionary = _rooms[code]
	var names: Array = r.peers.filter(func(p): return p != 0).map(func(p): return r.info[p].cat.capitalize())
	for p in r.peers:
		if p != 0:
			cl_room.rpc_id(p, code, names, r.peers.filter(func(q): return q != 0).find(p), r.race != null)


func _process(delta: float) -> void:
	if is_server:
		var idle := { "steer": 0.0, "brake": false, "drift": false, "item": false }
		for code in _rooms.keys():
			var r: Dictionary = _rooms[code]
			if r.race == null:
				continue
			r.race.step(idle, minf(delta, C.MAX_FRAME_TIME))
			r.steps += 1
			for seat in r.peers.size():
				var k = r.race.karts[seat]
				if r.peers[seat] != 0 and k.nudges.size() > 0:
					cl_nudge.rpc_id(r.peers[seat], k.nudges)
				k.nudges = []
			if r.steps % SNAPSHOT_EVERY == 0:
				var snap: Dictionary = r.race.snapshot()
				for p in r.peers:
					if p != 0:
						cl_snapshot.rpc_id(p, snap)
			# The race ends when every kart has finished, or a while after the last human has.
			var humans: Array = r.race.karts.filter(func(k): return not k.is_bot)
			if r.done_at < 0.0 and humans.all(func(k): return k.finish_time >= 0.0):
				r.done_at = r.race.time
			var home: Array = humans.map(func(k): return k.finish_time).filter(func(t): return t >= 0.0)  # finish times of the humans who are in
			if (r.race.karts.all(func(k): return k.finish_time >= 0.0) or r.race.time > RACE_LIMIT
					or (r.done_at >= 0.0 and r.race.time > r.done_at + FINISH_GRACE)
					or (not home.is_empty() and r.race.time > home.min() + STRAGGLER_TIME)):
				var last: Dictionary = r.race.snapshot()  # the final places and times
				for p in r.peers:
					if p != 0:
						cl_finish.rpc_id(p, last)
				_end_race(code)
				_tell(code)
	elif room.size() > 0 and main.race and not main.race.authority:
		# Phone: report this kart a few times a second, and any item request at once.
		_send_timer += delta
		if _send_timer >= 1.0 / SEND_RATE:
			_send_timer = 0.0
			srv_state.rpc_id(1, Race.PHYSICS.map(func(f): return main.kart.get(f)))
		if main.race.item_requested:
			main.race.item_requested = false
			srv_item.rpc_id(1)
	elif room.size() > 0:
		_ping_timer += delta
		if _ping_timer >= PING_EVERY:
			_ping_timer = 0.0
			srv_ping.rpc_id(1)


# ---- Server to phone ----

@rpc("authority", "call_remote", "reliable")
func cl_error(text: String) -> void:
	leave()
	main.net_error(text)


@rpc("authority", "call_remote", "reliable")
func cl_room(code: String, players: Array, you: int, racing: bool) -> void:
	room = { "code": code, "players": players, "you": you, "racing": racing }
	main.net_room()


@rpc("authority", "call_remote", "reliable")
func cl_start(track_id: String, drivers: Array, seat: int) -> void:
	for i in drivers.size():
		drivers[i].remote = i != seat  # on a phone, everyone but you is simulated elsewhere
	main.net_start(track_id, drivers, seat)


@rpc("authority", "call_remote", "unreliable_ordered")
func cl_snapshot(snap: Dictionary) -> void:
	if main.race and not main.race.authority:
		main.race.apply_snapshot(snap)


## The race has ended: the last word on places and times.
@rpc("authority", "call_remote", "reliable")
func cl_finish(snap: Dictionary) -> void:
	if main.race and not main.race.authority:
		main.race.apply_snapshot(snap)
		main.race.over = true


@rpc("authority", "call_remote", "reliable")
func cl_nudge(pairs: Array) -> void:
	if main.race and not main.race.authority:
		for pair in pairs:
			if pair[0] == "clear_draft":
				if main.kart.feedback:
					main.kart.feedback.cancel()
				if main.kart.passing:
					main.kart.passing.clear(main.kart)
				if main.kart.chain:
					main.kart.chain.clear()
			elif pair[0] == "boost_time":
				main.kart.item_boost(pair[1])
			elif pair[0] in ["vy", "impact", "recoil"]:
				main.kart.set(pair[0], pair[1])
