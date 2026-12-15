extends Control
## The minimap: the track's outline, a dot per kart (the player's larger and ringed in white) and a red dot per moving hazard.

var preview  ## optional course thumbnail, without traffic
var race  ## the race to show (a race.gd node), or null to draw nothing
const FUR := { "nardy": "f08a24", "oreo": "2b2b2b", "patches": "d9a066", "smokey": "8d99a6", "miso": "e8d8c3", "biscuit": "9c6b3f", "mochi": "fafafa", "void": "111111" }  ## each cat's dot colour


func _process(_delta: float) -> void:
	if preview == null:
		queue_redraw()


func _draw() -> void:
	var track = race.track if race else preview
	if not is_instance_valid(track):
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var roads: Array = [track.samples] + track.branches.map(func(b): return b.samples)
	for road in roads:
		for s in road:
			lo = lo.min(Vector2(s.x, s.z))
			hi = hi.max(Vector2(s.x, s.z))
	var pad := 12.0  # empty border inside the map (px)
	var scale_by := minf((size.x - 2.0 * pad) / maxf(1.0,hi.x-lo.x), (size.y - 2.0 * pad) / maxf(1.0,hi.y-lo.y))
	var origin := (size - (hi-lo)*scale_by) * .5
	# North (+Z) is up; X is flipped so left turns look like left turns.
	var to_map := func(x: float, z: float) -> Vector2: return origin + (hi-Vector2(x,z))*scale_by
	for width_and_color in [[10.0, Color("3a2a1a")], [5.0, Color.WHITE]]:
		for i in roads.size():
			var line := PackedVector2Array()
			for s in roads[i]:
				line.append(to_map.call(s.x, s.z))
			if i == 0:
				line.append(line[0])  # the main loop closes
			var tint: Color = width_and_color[1]
			if i > 0 and tint == Color.WHITE:
				var b: Dictionary = track.branches[i-1]
				tint = Color("ff5fa5") if b.lift > 0 else (Color("ffbd37") if b.pad >= 0 else Color("54f3e8"))
			draw_polyline(line, tint, width_and_color[0], true)
	if race == null:
		for j in track.jumps:
			var s: Dictionary = track.samples[j]
			draw_circle(to_map.call(s.x, s.z), 4.0, Color("ffb027"))
		return
	for h in track.hazards:
		if not h.is_zone:
			var at: Vector2 = track.mover_at(h, race.time)
			draw_circle(to_map.call(at.x, at.y), 3.0, Color("ff1744"))
	for i in range(race.karts.size() - 1, -1, -1):
		var k = race.karts[i]
		var dot: Vector2 = to_map.call(k.x, k.z)
		var mine: bool = i == race.me
		draw_circle(dot, 8.0 if mine else 5.5, Color.WHITE if mine else Color("3a2a1a"))
		draw_circle(dot, 6.0 if mine else 4.0, Color(FUR.get(k.cat_id, "ffffff")))
