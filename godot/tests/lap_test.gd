extends SceneTree
## Checks every track scene: a computer driver must complete a lap without touching a wall.
## Run from the repository root with:  godot --headless --path godot -s res://tests/lap_test.gd

const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")
const Main = preload("res://scripts/main.gd")


func _init() -> void:
	var failed := 0
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		root.add_child(track)
		track.build()
		var n: int = track.samples.size()
		var kart = Node3D.new()
		kart.set_script(Kart)
		root.add_child(kart)
		kart.setup(track, "nardy", "box", 0)
		var seconds := 0.0
		var widest := 0.0  # furthest it got from the centre line (m)
		var dt := 1.0 / 60.0
		while seconds < 120.0 and kart.progress < n:
			# Aim at a point further along the centre line; drift when the turn needed is sharp.
			var aim: Dictionary = track.samples[(kart.track_index + 16) % n]
			var diff := wrapf(atan2(aim.x - kart.x, aim.z - kart.z) - kart.heading, -PI, PI)
			var steer := clampf(-diff * 4.0 - kart.lateral / (track.width / 2.0) * 0.0, -1.0, 1.0)
			var drift: bool = signf(steer) == kart.drift_dir if kart.drift_dir != 0 else absf(diff) > 0.15
			kart.step({ "steer": steer, "brake": false, "drift": drift }, dt)
			widest = maxf(widest, absf(kart.lateral))
			seconds += dt
		var limit: float = track.width / 2.0 + C.OFFROAD_MARGIN
		var ok: bool = kart.progress >= n and widest < limit - 0.01
		if not ok:
			failed += 1
		print("%s %s: %d m lap in %.1f s, up to %.1f m from the centre (wall at %.1f), highest point %.1f m" % ["ok  " if ok else "FAIL", id, int(n * C.SAMPLE_SPACING), seconds, widest, limit, track.samples.map(func(s): return s.y).max()])
		kart.free()
		track.free()
	print("%d of %d tracks failed" % [failed, Main.track_ids().size()])
	quit(1 if failed else 0)
