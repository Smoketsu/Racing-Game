extends SceneTree
## Friend rooms over real local connections: one server and three phones in one process.
## Checks codes, the room limit, cat changes, host-only starts, a full finish, a player who
## never arrives, someone leaving mid-race, and starting a second race. Then a Wi-Fi room, where the
## host's phone runs the race: only the browser can link phones directly, so ordinary connections stand in.
## Run: godot --headless --path godot -s res://tests/rooms_test.gd

const C = preload("res://scripts/config.gd")
const Net = preload("res://scripts/net.gd")
const Race = preload("res://scripts/race.gd")
const PORT := "18090"  ## a port the real server does not use

var failed := 0  ## checks that did not hold
var server: Node  ## the server's net.gd


## Stands in for main.gd on one phone and records what net.gd tells it.
class Phone extends Node:
	var net: Node  ## this phone's net.gd
	var race: Node3D  ## its copy of the race, or null
	var kart  ## its own kart
	var error := ""  ## the last error shown
	var told := 0  ## room updates received

	func net_room() -> void:
		told += 1

	func net_error(text: String) -> void:
		error = text

	func net_start(track_id: String, drivers: Array, seat: int) -> void:
		drop()
		var track: Node3D = load("res://tracks/%s.tscn" % track_id).instantiate()
		add_child(track)
		race = Node3D.new()
		race.set_script(Race)
		add_child(race)
		race.setup_drivers(track, drivers, seat, false)
		race.authority = net.is_server
		kart = race.karts[seat]

	## As main.gd does: the race on screen moves on every frame. Only the Wi-Fi host's matters here.
	func _process(delta: float) -> void:
		if race and net.is_server:
			race.step({ "steer": 0.0, "brake": false, "drift": false, "item": false }, delta)

	func drop() -> void:
		if race:
			race.track.queue_free()
			race.queue_free()
			race = null


func _init() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed += 0 if ok else 1


## Waits until a condition holds, for at most `seconds`; returns whether it did.
func until(condition: Callable, seconds := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not condition.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


## Adds a net.gd with its own connection, as if it were another machine.
func machine(label: String) -> Node:
	var holder := Node.new()
	holder.name = label
	root.add_child(holder)
	set_multiplayer(SceneMultiplayer.new(), holder.get_path())
	var net := Node.new()
	net.name = "Net"
	net.set_script(Net)
	holder.add_child(net)
	return net


func phone(label: String) -> Phone:
	var p := Phone.new()
	p.net = machine(label)
	p.net.main = p
	root.add_child(p)
	return p


func run() -> void:
	OS.set_environment("PORT", PORT)
	OS.set_environment("MAX_ROOMS", "1")
	var url := "ws://localhost:" + PORT
	server = machine("Server")
	server.host()
	var a := phone("A")  # the host
	var b := phone("B")
	var c := phone("C")

	a.net.enter(url, "", "nardy", "box")
	check(await until(func(): return a.net.room.size() > 0), "a room opens")
	var code: String = a.net.room.code
	check(code.length() == 4, "its code has four letters")
	c.net.enter(url, "", "oreo", "box")
	check(await until(func(): return c.error.begins_with("Every room")), "no more rooms than the limit")
	c.error = ""
	c.net.enter(url, "zzzz", "oreo", "box")
	check(await until(func(): return c.error.begins_with("No room")), "a wrong code is refused")
	b.net.enter(url, code.to_lower(), "oreo", "box")
	c.net.enter(url, code, "oreo", "box")
	check(await until(func(): return a.net.room.players.size() == 3), "two friends join")
	c.net.srv_enter.rpc_id(1, "", C.CATS[2], C.KARTS[1])
	check(await until(func(): return a.net.room.players.has(C.CATS[2].capitalize())), "a change of cat reaches the room")
	check(a.net.room.players.size() == 3, "and does not add a player")

	b.net.srv_start.rpc_id(1, "kitchen")
	await create_timer(.5).timeout
	check(b.race == null, "only the host can start")
	a.net.srv_start.rpc_id(1, "kitchen")
	check(await until(func(): return a.race != null and b.race != null and c.race != null), "the race starts for everyone")
	var live = server._rooms[code].race  # the server's race
	check(live.karts[c.race.me].cat_id == C.CATS[2], "with the cat they changed to")
	live.countdown = 0.0
	var goal: float = C.LAPS * live.track.samples.size()  # progress at the finish
	for k in live.karts:
		if k.is_bot or k == live.karts[0]:
			k.progress = goal
	check(await until(func(): return a.kart.finish_time >= 0.0), "the host finishes")
	check(not a.race.over, "the race goes on for the others")
	live.karts[1].progress = goal
	check(await until(func(): return b.kart.finish_time >= 0.0), "a friend finishes")
	live.time += Net.STRAGGLER_TIME  # the third never arrives
	check(await until(func(): return a.race.over and b.race.over and c.race.over), "the race ends without the last player")
	check(a.race.karts.filter(func(k): return k.finish_time >= 0.0).size() == 7 and c.kart.finish_time < 0.0, "seven times and one did not finish")
	check(b.race.order.map(func(k): return k.place) == range(1, 9), "final places run 1 to 8")
	check(await until(func(): return not a.net.room.racing), "the room is ready for another race")

	a.net.srv_start.rpc_id(1, "attic")
	check(await until(func(): return a.net.room.racing and not a.race.over), "a second race starts")
	live = server._rooms[code].race
	live.countdown = 0.0
	b.net.leave()
	b.drop()
	check(await until(func(): return live.karts[1].is_bot), "the computer takes over a leaver's kart")
	check(await until(func(): return a.net.room.players.size() == 2), "and the room hears about it")
	for k in live.karts:
		k.progress = goal * 2.0
	check(await until(func(): return a.race.over and c.race.over), "the second race ends")
	check(a.race.karts.all(func(k): return k.finish_time >= 0.0), "with a time for every kart")
	a.net.leave()
	check(await until(func(): return c.net.room.players.size() == 1 and c.net.room.you == 0), "the next player becomes the host")
	c.net.leave()
	check(await until(func(): return server._rooms.is_empty()), "an empty room closes")

	await wifi_room()
	print("%d failed" % failed)
	quit(failed)


## A room run by a player's own phone.
func wifi_room() -> void:
	var h := phone("H")  # the host
	var g := phone("G")  # a guest
	var late := phone("L")  # a guest who leaves
	var peer := WebSocketMultiplayerPeer.new()  # the host's end of the connections
	peer.create_server(int(PORT) + 1)
	var url := "ws://localhost:%d" % (int(PORT) + 1)
	h.net.host_room(peer, "WABC", "nardy", "box")
	check(h.net.room.get("you") == 0 and h.net.room.code == "WABC", "Wi-Fi: the host has the first seat")
	late.net.enter(url, "", "miso", "box")
	check(await until(func(): return late.error.begins_with("No room")), "Wi-Fi: a guest cannot open a room on the host's phone")
	g.net.enter(url, "wabc", "oreo", "box")
	check(await until(func(): return h.net.room.players.size() == 2), "Wi-Fi: a friend joins")
	late.net.enter(url, "WABC", "miso", "box")
	check(await until(func(): return h.net.room.players.size() == 3), "Wi-Fi: and another")
	h.net.srv_start.rpc_id(1, "kitchen")
	check(h.race != null and h.race.authority and h.race.me == 0, "Wi-Fi: the host's own race decides")
	check(h.race.karts.map(func(k): return k.remote) == [false, true, true, false, false, false, false, false], "Wi-Fi: and simulates everyone but the friends")
	check(await until(func(): return g.race != null and late.race != null), "Wi-Fi: the race starts for the friends")
	h.race.countdown = 0.0
	var began: float = h.race.karts[5].progress  # where a bot started from
	check(await until(func(): return g.race.time > 1.0 and g.race.karts[5].progress > began), "Wi-Fi: the friend sees the bots drive")
	check(absf(g.race.time - h.race.time) < .3, "Wi-Fi: on the same clock")
	var hosts_view = h.race.karts[1]  # the friend's kart on the host's phone
	g.kart.x += 3.0
	check(await until(func(): return absf(hosts_view.x - g.kart.x) < .01), "Wi-Fi: the host sees the friend move")
	h.race.karts[1].item = "catnip"
	check(await until(func(): return g.kart.item == "catnip"), "Wi-Fi: the friend gets an item")
	g.race.item_requested = true
	check(await until(func(): return g.kart.boost_time > 0.0 and g.kart.item == ""), "Wi-Fi: and uses it")
	late.net.leave()
	late.drop()
	check(await until(func(): return h.race.karts[2].is_bot and not h.race.karts[2].remote), "Wi-Fi: the computer takes over a leaver's kart")
	for k in h.race.karts:
		k.progress = C.LAPS * h.race.track.samples.size()
	check(await until(func(): return h.race.over and g.race.over), "Wi-Fi: the race ends for everyone")
	check(is_instance_valid(h.race) and not h.net.room.racing, "Wi-Fi: the host keeps the results, and can start again")
	h.drop()
	h.net.srv_start.rpc_id(1, "attic")
	check(await until(func(): return g.race != null and not g.race.over and g.net.room.racing), "Wi-Fi: a second race starts")
	h.net.leave()
	h.drop()
	check(await until(func(): return g.error != "" and g.net.room.is_empty()), "Wi-Fi: the room closes when the host leaves")
	check(not h.net.is_server and h.net._rooms.is_empty(), "Wi-Fi: and nothing of it stays on the host's phone")
