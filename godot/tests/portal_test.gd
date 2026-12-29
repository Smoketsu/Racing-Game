extends SceneTree
## Checks the results' "Next track" button, the best places in the menu, saves, and that the game plays the same
## at every screen refresh rate.
## Run with godot --headless --path godot -s res://tests/portal_test.gd
const MainScene = preload("res://main.tscn")
const Main = preload("res://scripts/main.gd")
const Race = preload("res://scripts/race.gd")
const Portal = preload("res://scripts/portal.gd")
var failures := 0  ## checks that did not hold


func check(ok: bool, message: String) -> void:
	print(("ok   " if ok else "FAIL ") + message)
	if not ok:
		failures += 1


func _init() -> void:
	run.call_deferred()


## Lets a few frames pass.
func frames(count := 4) -> void:
	for i in count:
		await process_frame


## Seconds a computer driver needs for a lap of the kitchen when the screen refreshes `rate` times a second.
func lap_at(rate: float) -> float:
	var track = load("res://tracks/kitchen.tscn").instantiate()
	root.add_child(track)
	track.build()
	var race = Node3D.new()
	race.set_script(Race)
	root.add_child(race)
	race.setup_trial(track, "nardy", "box")
	race.countdown = 0.0
	race.karts[0].is_bot = true
	while race.karts[0].progress < track.samples.size() and race.time < 120.0:
		race.step({}, 1.0 / rate)
	var seconds: float = race.time
	race.free()
	track.free()
	return seconds


func run() -> void:
	var slow := lap_at(60.0)
	for rate in [30.0, 144.0, 165.0]:
		var lap := lap_at(rate)
		check(absf(lap - slow) < slow * 0.03, "a lap takes %.2f s at %d Hz and %.2f s at 60 Hz" % [lap, rate, slow])

	var kept := {}  # this computer's own saves, put back at the end
	for path in [Main.RECORDS, Main.SAVE]:
		kept[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var main = MainScene.instantiate()  # the whole game, as a player gets it
	root.add_child(main)
	await frames()
	main._records.clear()
	main.choice.track = "kitchen"
	main.start_race()
	main.race.countdown = 0.0
	await frames()
	check(main._hint.visible, "a new player sees the keys")
	main.kart.place = 2
	main.kart.finish_time = main.race.time
	await frames()
	check(main._records.get_value("places", "kitchen", 0) == main.kart.place, "the finishing place is remembered")
	var best: int = main.kart.place
	main._save_place(best + 1)
	check(main._records.get_value("places", "kitchen", 0) == best, "a worse place does not replace it")
	check(not main._portal.active, "no portal outside a portal's page")
	var asked := [false]  # whether the race after the advert break was started
	main._portal.ad_break(func() -> void: asked[0] = true)
	check(asked[0] and not paused, "without a portal the next race starts at once")
	main._next.pressed.emit()
	await frames()
	check(main.choice.track == "laundry" and main.race != null and main.kart.finish_time < 0.0, "Next track races the next one")
	main.show_menu()
	check(main._track_buttons.kitchen.text == "Kitchen " + main.PLACES[best - 1], "the menu shows the best place")

	# An advert, as a portal reports it.
	var portal = Portal.new()
	root.add_child(portal)
	portal._after_ad = func() -> void: asked[0] = false
	portal._ad_step("started")
	check(AudioServer.get_bus_volume_db(0) < -70.0, "the game is silent during an advert")
	portal._ad_step("done")
	check(AudioServer.get_bus_volume_db(0) == 0.0 and not paused and not asked[0], "and carries on after it")
	portal.queue_free()
	main.queue_free()
	await frames()
	for path in kept:
		FileAccess.open(path, FileAccess.WRITE).store_string(kept[path])
	print("%d portal failures" % failures)
	quit(failures)
