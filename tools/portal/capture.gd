extends SceneTree
## Films a computer-driven race for the store page. Copy into the game's folder, then run, for example:
##   godot --path godot --fixed-fps 60 --resolution 1920x1080 -s res://capture.gd -- track=kitchen from=300 to=600 every=2 out=/tmp/a view=hero
## Options: track, cat, kart; from and to (game frames, 60 a second); every (frames between pictures); out (start of the
## picture names); view: "chase" (as played), "clean" (as played, without the on-screen readouts) or
## "hero" (in front of the kart, looking back); side, high, near, wide (the hero camera's place in metres and its angle);
## shift, lift (metres the hero view moves right and up, which moves the kart left and down)

var opt := {"track": "kitchen", "cat": "nardy", "kart": "box", "from": "60", "to": "60", "every": "1", "out": "/tmp/shot",
	"view": "chase", "side": "2.2", "high": "1.7", "near": "6", "wide": "50", "shift": "0", "lift": "0"}  # the options above and their usual values


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=")  # name and value
		if pair.size() == 2:
			opt[pair[0]] = pair[1]
	run.call_deferred()


func run() -> void:
	RenderingServer.render_loop_enabled = false  # nothing is drawn until it is needed; relies on --fixed-fps
	seed(7)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for key in ["track", "cat", "kart"]:
		main.choice[key] = opt[key]
	main._auto = true
	main.start_race()
	main.race.countdown = 0.0
	main._records.set_value("places", "none", 1)  # hides the beginner's key list; never saved
	var hero := Camera3D.new()
	root.add_child(hero)
	hero.far = 3000.0
	hero.fov = float(opt.wide)
	hero.near = float(opt.near) - 2.4  # sparks in front of the kart would be big blobs
	hero.h_offset = float(opt.shift)
	hero.v_offset = float(opt.lift)
	for frame in range(1, int(opt.to) + 1):
		var since: int = (frame - int(opt.from)) % int(opt.every)  # frames since the last picture was due
		RenderingServer.render_loop_enabled = frame >= int(opt.from) - 4 and (since <= 0 or int(opt.every) - since <= 4)
		await process_frame
		if opt.view != "chase":
			main._hud.get_parent().visible = false
		if opt.view == "hero":
			var k = main.kart
			var ahead := Vector3(sin(k.heading), 0.0, cos(k.heading))  # the way the kart points
			var left := Vector3(ahead.z, 0.0, -ahead.x)
			var place: Vector3 = k.position + ahead * k.speed / 60.0  # where the kart will be once this frame is drawn
			hero.position = place + ahead * float(opt.near) + left * float(opt.side) + Vector3.UP * float(opt.high)
			hero.look_at(place + Vector3.UP * 1.5)
			hero.current = true
		if frame >= int(opt.from) and (frame - int(opt.from)) % int(opt.every) == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s-%04d.png" % [opt.out, frame])
	quit()
