extends SceneTree
## Checks every track scene: a computer driver must complete a lap without touching a wall or falling into a gap,
## and the track must have its two jumps.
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
		kart.setup(track, "nardy", "box", 0, 0.0, false)
		var seconds := 0.0
		var widest := 0.0  # furthest it got from the centre line (m)
		var falls := 0  # times it fell into a gap and was put back
		var dt := 1.0 / 60.0
		while seconds < 120.0 and kart.progress < n:
			var was: bool = kart.rescued
			kart.step(kart.bot_input(), dt)
			if kart.rescued and not was:
				falls += 1
			widest = maxf(widest, absf(kart.lateral))
			seconds += dt
		var limit: float = track.width / 2.0 + C.OFFROAD_MARGIN
		var ok: bool = kart.progress >= n and widest < limit - 0.01 and falls == 0 and track.jumps.size() == 2
		if not ok:
			failed += 1
		print("%s %s: %d m lap in %.1f s, up to %.1f m from the centre (wall at %.1f), %d jumps, %d strips, %d tunnels, fell in %d times" % ["ok  " if ok else "FAIL", id, int(n * C.SAMPLE_SPACING), seconds, widest, limit, track.jumps.size(), track.pads.size(), track.tunnels.size(), falls])
		kart.free()
		track.free()
	print("%d of %d tracks failed" % [failed, Main.track_ids().size()])
	quit(1 if failed else 0)
