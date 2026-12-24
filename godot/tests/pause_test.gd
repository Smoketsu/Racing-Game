extends SceneTree
## Checks the pause menu and the "turn your phone" screen.
## Run with godot --headless --path godot -s res://tests/pause_test.gd
const MainScene = preload("res://main.tscn")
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


## Presses and releases Escape.
func escape() -> void:
	for down in [true, false]:
		var key := InputEventKey.new()  # one half of the key press
		key.physical_keycode = KEY_ESCAPE
		key.keycode = KEY_ESCAPE
		key.pressed = down
		root.push_input(key)
	await frames()


func run() -> void:
	var main = MainScene.instantiate()  # the whole game, as a player gets it
	root.add_child(main)
	await frames()
	check(not main._pause_button.visible, "no pause button in the menu")
	main.start_race()
	main.race.countdown = 0.0
	await frames()
	check(main._pause_button.visible, "pause button in a race")

	await escape()
	var held: float = main.race.time  # race clock when paused
	await frames(10)
	check(paused and main._pause_panel.visible and main.race.time == held, "Escape stops a solo race")
	await escape()
	check(not paused and not main._pause_panel.visible and main.race.time > held, "Escape again resumes it")

	main._set_paused(true)
	main._pause_restart.pressed.emit()
	await frames()
	check(not paused and main.race.countdown > 0.0 and not main.race.trial, "Restart begins the race again")

	main._touch = true
	root.content_scale_size = Vector2i(390, 844)  # an upright phone
	root.size = Vector2i(390, 844)
	await frames()
	check(main._turn_phone.visible and paused, "an upright phone covers the game and pauses")
	root.content_scale_size = Vector2i(844, 390)
	root.size = Vector2i(844, 390)
	await frames()
	check(not main._turn_phone.visible and main._pause_panel.visible, "turning it back leaves the pause menu open")
	main._pause_quit.pressed.emit()
	await frames()
	check(main.race == null and not paused and main._menu.visible, "Menu leaves the race")

	main.start_race()
	main.race.authority = false  # as in a friend room, where the server runs the race
	main._set_paused(true)
	check(not paused and not main._pause_restart.visible and main._pause_quit.text == "Leave room", "a friend-room race keeps running")
	main._pause_quit.pressed.emit()
	await frames()
	check(main.race == null and main._menu.visible, "Leave room returns to the menu")

	main.start_race()
	main.race.countdown = 0.0
	main.kart.finish_time = 1.0
	await frames()
	check(not main._pause_button.visible, "no pause button after the finish")

	main.start_race()
	main.net.is_server = true  # as on the host's phone in a Wi-Fi room, which runs everyone's race
	main.race.countdown = 0.0
	main._set_paused(true)
	check(not paused and main._pause_quit.text == "Leave room", "a Wi-Fi host cannot stop everyone's race")
	main._set_paused(false)
	main.kart.finish_time = 0.0
	main.race.time = 5.0
	await frames()
	check(main._results.visible and main._again.disabled and main._back.disabled, "a host who has finished waits for the others")
	main.race.over = true
	await frames()
	check(not main._again.disabled and not main._back.disabled, "and can go on once the race is over")
	main.net.leave()
	main.queue_free()
	await frames()
	print("%d pause failures" % failures)
	quit(failures)
