extends SceneTree
## Check the actual generated triangles. Driving tests alone cannot see missing scenery.
## godot --headless --path godot -s res://tests/surface_test.gd
const Main = preload("res://scripts/main.gd")
const Kart = preload("res://scripts/kart.gd")
const C = preload("res://scripts/config.gd")
const DRIVE := {"steer":0.0, "drift":false, "brake":false}
var failed := 0
var joins := 0
var segments := 0
var crossings := 0


func _init() -> void:
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		track.build()
		var deck := preload("res://scripts/circuit_art.gd").pavement(track, track._roads())
		var arrays := deck.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var cursor := check_road(track, vertices, 0, track.samples, track.width, true)
		for b in track.branches:
			if b.lift > 0.0:
				var rows: Array = b.samples.slice(C.SKY_PAD_SAMPLES + C.SKY_GAP_SAMPLES, b.samples.size() - C.SKY_EXIT_SAMPLES)
				cursor = check_road(track, vertices, cursor, rows, b.width, false)
			else:
				cursor = check_cut(track, b, arrays, cursor)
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
	print("%d deck sections, %d joins, %d runway crossings, %d failures" % [segments, joins, crossings, failed])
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


# Each clipped section must cover exactly the original road minus the main
# deck. Checking the sum alone could hide a missing section under a duplicate.
func check_cut(t, b: Dictionary, arrays: Array, cursor: int) -> int:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var masks: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var projection: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var loop := PackedVector2Array()
	for side in [-1, 1]:
		for j in range(b.from-10, b.to+11):
			var i: int = j if side < 0 else b.from+b.to-j
			var p: Vector3 = t.point(t.samples[i], side*t.width*.5)
			loop.append(Vector2(p.x,p.z))
	var ends := [false, false]
	var n: int = b.samples.size()
	for i in n-1:
		var quad := PackedVector2Array()
		for k in [0,1,3,2]:
			var p: Vector3 = t.point(b.samples[i+(k>>1)], b.width*.5 if k%2 else -b.width*.5)
			quad.append(Vector2(p.x,p.z))
		var area := polygon_area(quad)
		for overlap in Geometry2D.intersect_polygons(quad, loop):
			area -= polygon_area(overlap)
		while cursor+2 < vertices.size() and projection[cursor*4+3] > 0.0:
			var station := (uv[cursor].y + uv[cursor+1].y + uv[cursor+2].y) / (3.0*C.SAMPLE_SPACING)
			if station < i or station >= i+1:
				break
			var face := PackedVector2Array()
			for k in range(cursor, cursor+3):
				var p := vertices[k]
				face.append(Vector2(p.x,p.z))
				var x := projection[k*4]
				if absf(absf(x)-t.width*.5) < .001:
					var j := projection[k*4+1] / C.SAMPLE_SPACING
					var row := floori(j)
					var edge: float = signf(x) * t.width*.5
					var a: Vector3 = t.point(t.samples[row],edge,.02)
					var z: Vector3 = t.point(t.samples[row+1],edge,.02)
					var idx := row*6 + int(x>0)
					var mask := masks[idx].lerp(masks[idx+2],j-row)
					if p.distance_to(a.lerp(z,j-row)) > .002 or (mask.g if x>0 else mask.r) > .001:
						fail("%s %s mismatched texture or border at %d" % [t.name,b.label,row])
					ends[int(i >= n/2)] = true
			# Measure the actual overlap. Point-in-polygon tests can classify
			# the centre of a very thin triangle on the boundary as inside.
			for overlap in Geometry2D.intersect_polygons(face, loop):
				if polygon_area(overlap) > .001:
					fail("%s %s covers main road at %d" % [t.name, b.label, i])
			area -= polygon_area(face)
			cursor += 3
		if absf(area) > .01:
			fail("%s %s missing or extra pavement at %d (%.4f m²)" % [t.name,b.label,i,area])
		segments += 1
	if ends.has(false):
		fail("%s %s missing join" % [t.name,b.label])
	else:
		joins += 2
	return cursor


func polygon_area(poly: PackedVector2Array) -> float:
	var area := 0.0
	for i in range(1,poly.size()-1):
		area += (poly[i]-poly[0]).cross(poly[i+1]-poly[0])
	return absf(area)*.5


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
