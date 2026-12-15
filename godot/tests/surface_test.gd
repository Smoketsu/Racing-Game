extends SceneTree
## Check the actual generated triangles. Driving tests alone cannot see missing scenery.
## godot --headless --path godot -s res://tests/surface_test.gd
const Main = preload("res://scripts/main.gd")
const Kart = preload("res://scripts/kart.gd")
const C = preload("res://scripts/config.gd")
const DRIVE := {"steer":0.0, "drift":false, "brake":false}
var failed := 0
var segments := 0
var crossings := 0


func _init() -> void:
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		track.build()
		var deck := preload("res://scripts/circuit_art.gd").pavement(track, track._roads())
		var vertices: PackedVector3Array = deck.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var cursor := check_road(track, vertices, 0, track.samples, track.width, true)
		for b in track.branches:
			var rows: Array = b.samples
			if b.lift > 0.0:
				rows = rows.slice(C.SKY_PAD_SAMPLES + C.SKY_GAP_SAMPLES, rows.size() - C.SKY_EXIT_SAMPLES)
			cursor = check_road(track, vertices, cursor, rows, b.width, false)
		if cursor != vertices.size():
			fail(id + " unexpected asphalt triangle count")
		for j in track.jumps:
			for fps in [20, 60]:
				for speed in [2.0, 19.0, 57.0]:
					check_runway(track, j, speed, fps)
		for b in track.branches:
			if b.lift > 0.0:
				check_landing(track, b)
		track.free()
	print("%d deck sections, %d runway crossings, %d failures" % [segments, crossings, failed])
	quit(1 if failed else 0)


func check_road(t, vertices: PackedVector3Array, cursor: int, rows: Array, width: float, loop: bool) -> int:
	for i in range(rows.size() if loop else rows.size()-1):
		for k in [0,1,2,1,3,2]:
			var s: Dictionary = rows[(i + (k >> 1)) % rows.size()]
			var p: Vector3 = t.point(s, width*.5 if k%2 else -width*.5)
			if cursor >= vertices.size() or vertices[cursor].distance_to(p) > .05:
				fail("%s broken pavement at %d" % [t.name,i])
				return vertices.size()
			cursor += 1
		segments += 1
	return cursor


func check_runway(t, j: int, speed: float, fps: int) -> void:
	var k := Kart.new()
	k.setup(t, "nardy", "box", j-1, 0.0, false)
	k.speed = speed
	var launched := false
	for tick in range(8*fps):
		var previous := k.track_index
		k.step(DRIVE, 1.0/fps)
		launched = launched or k.ramped
		if k.track_index < previous or k.y < -.01:
			fail("%s fell or rewound at %d" % [t.name, j])
			break
		if k.track_index > j + C.RAMP_SAMPLES + C.RUNWAY_SAMPLES and k.y == 0.0:
			crossings += 1
			break
		if tick == 8*fps-1:
			fail("%s failed to clear %d" % [t.name, j])
	if speed == 57.0 and not launched:
		fail("%s missed launch at %d" % [t.name,j])
	k.free()


func fail(message: String) -> void:
	failed += 1
	printerr(message)

func check_landing(t, b: Dictionary) -> void:
	for fps in [20, 60]:
		var k := Kart.new()
		k.setup(t, "nardy", "box", b.from, 0.0, false)
		k.x = b.samples[1].x
		k.z = b.samples[1].z
		k.speed = 52.0
		k.heading = atan2(b.samples[1].tx, b.samples[1].tz)
		k.travel = k.heading
		var landed := false
		for tick in 3*fps:
			k.step(k.bot_input(), 1.0/fps)
			if k.branch >= 0 and b.samples[k.branch_at].get("high",false) and k.y == 0.0 and k.vy == 0.0:
				landed = true
				if absf(k.lateral) > b.width*.5 - C.KART_RADIUS:
					fail("%s landed on a guardrail" % t.name)
				break
		if not landed:
			fail("%s missed skyway" % t.name)
		k.free()
