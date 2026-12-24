extends SceneTree
## Friend rooms over real local connections: one server and three phones in one process.
## Checks codes, the room limit, cat changes, host-only starts, a full finish, a player who
## never arrives, someone leaving mid-race, and starting a second race.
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
		race.authority = false
		kart = race.karts[seat]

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

	print("%d failed" % failed)
	quit(failed)
