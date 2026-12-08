@tool
extends Path3D
## A race track. The road follows this node's curve: drag the curve's points in the editor
## (in all three directions: height makes hills) and the road, kerbs and walls rebuild at once.
## Tight turns are banked automatically. Scenery is whatever nodes you put under this one.
##
## The game reads `samples`: the track cut into evenly spaced points, each a Dictionary with
##   x, z   - position on the ground plane (m)
##   y      - height of the centre line (m)
##   tx, tz - unit direction of travel
##   nx, nz - unit direction to the left
##   grade  - gradient along the road (rise per metre forward)
##   slope  - banking (drop per metre to the left, so positive = left side low)
##   bank   - how banked it is, as a share of BANK_MAX (0-1)

const C = preload("res://scripts/config.gd")
const Models = preload("res://scripts/models.gd")

## Road width (m).
@export var width := 28.0:
	set(v): width = v; _queue()
@export var road_color := Color("6b5b95"):
	set(v): road_color = v; _queue()
## Colour of the run-off strip between road and wall, and of the slopes beside raised road.
@export var shoulder_color := Color("a8d5be"):
	set(v): shoulder_color = v; _queue()
## Colour of the floor.
@export var ground_color := Color("bfe3d0"):
	set(v): ground_color = v; _queue()
## Colour of the sky and distance haze; the game applies it when the track loads.
@export var sky_color := Color("ffe9c9")
## How far the floor reaches beyond the track on every side (m).
@export var ground_margin := 300.0:
	set(v): ground_margin = v; _queue()

## Colour of the bottom of the gap after each jump.
@export var gap_color := Color("4fc3f7"):
	set(v): gap_color = v; _queue()
@export var tunnel_color := Color("c9995c"):
	set(v): tunnel_color = v; _queue()

var samples: Array[Dictionary] = []  ## see the top of this file
var jumps: Array[int] = []  ## the sample each jump's ramp starts at (from the Jump markers)
var pads: Array[Dictionary] = []  ## Treat Strips as { index, offset }: first sample, and metres left of the centre line
var tunnels: Array[Dictionary] = []  ## tunnels as { index, length } in samples
var bags: Array[int] = []  ## the sample each row of Treat Bags sits at
## Hazards, from the Mover and Zone markers. Each is a Dictionary holding the marker's settings (see feature.gd)
## plus: is_zone, index (the sample it starts at) and lateral (metres left of the centre line).
var hazards: Array[Dictionary] = []
var hazard_looks: Array[Node3D] = []  ## what draws each hazard: a mover's model, or a zone's patch on the road
var _hole: Array[bool] = []  ## per sample: true in the gap after a jump, where there is no road
var _cut := false  ## while true, _ribbon leaves the gaps out
var _queued := false  ## a rebuild is already waiting for the end of this frame


func _ready() -> void:
	if curve and not curve.changed.is_connected(_queue):
		curve.changed.connect(_queue)
	build()


## Asks for one rebuild at the end of the frame, however many things changed during it.
func _queue() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	build.call_deferred()


## Cuts the curve into samples and rebuilds the road meshes.
func build() -> void:
	_queued = false
	samples.clear()
	var old := get_node_or_null("_Built")
	if old:
		remove_child(old)
		old.queue_free()
	if curve == null or curve.point_count < 3:
		return
	var length := curve.get_baked_length()
	var count := int(round(length / C.SAMPLE_SPACING))
	if count < 8:
		return
	var pts: Array[Vector3] = []
	for i in count:
		pts.append(curve.sample_baked(length * i / count, true))
	for i in count:
		var a := pts[i]
		var b := pts[(i + 1) % count]
		var d := Vector2(b.x - a.x, b.z - a.z).normalized()
		samples.append({ "x": a.x, "z": a.z, "y": a.y, "tx": d.x, "tz": d.y, "nx": d.y, "nz": -d.x, "grade": 0.0, "slope": 0.0, "bank": 0.0 })
	_features()
	_bank()
	_mesh()


## Reads the feature markers under this track, and makes the road climb to each jump.
func _features() -> void:
	jumps.clear()
	pads.clear()
	tunnels.clear()
	bags.clear()
	hazards.clear()
	var n := samples.size()
	for marker in find_children("*", "Marker3D", true, false):
		if not "kind" in marker:
			continue
		var at: Vector3 = to_local(marker.global_position) if marker.is_inside_tree() else marker.position
		var loc := locate(at.x, at.z)
		match marker.kind:
			0: jumps.append(loc[0])
			1: pads.append({ "index": loc[0], "offset": clampf(loc[1], -width / 2.0 + C.PAD_WIDTH / 2.0, width / 2.0 - C.PAD_WIDTH / 2.0) })
			2: tunnels.append({ "index": loc[0], "length": marker.length })
			3: bags.append(loc[0])
			4, 5: hazards.append({
				"is_zone": marker.kind == 5, "index": loc[0], "lateral": loc[1], "length": marker.length, "effect": marker.effect, "model": marker.model, "size": marker.size,
				"along": marker.along, "sweep": marker.sweep, "rate": marker.rate, "color": marker.color, "period": marker.period, "on": marker.on,
				"grip": marker.grip, "speed": marker.speed, "push": marker.push })
	var gap_end := C.RAMP_SAMPLES + C.WATER_SAMPLES  # samples from the foot of the ramp to the far side of the gap
	_hole.resize(n)
	for i in n:
		var rise := 0.0
		_hole[i] = false
		for j in jumps:
			var d := posmod(i - j, n)  # samples past the ramp's foot
			var before := n - d  # samples short of it
			var u := 0.0
			if before <= C.JUMP_APPROACH:
				u = 1.0 - float(before) / C.JUMP_APPROACH
			elif d <= gap_end:
				u = 1.0
			else:
				u = maxf(0.0, 1.0 - float(d - gap_end) / C.JUMP_DESCENT)
			rise = maxf(rise, C.JUMP_RISE * u * u * (3.0 - 2.0 * u))
			if d >= C.RAMP_SAMPLES and d < gap_end:
				_hole[i] = true
		samples[i].y += rise


## Whether sample i lies within `length` samples after sample `start`.
func in_zone(i: int, start: int, length: int) -> bool:
	return posmod(i - start, samples.size()) < length


## Works out the banking of every sample from how tight the turn is there, eased in and out.
func _bank() -> void:
	var n := samples.size()
	var turn: Array[float] = []  # how fast the heading turns at each sample (rad per metre; positive = left)
	for i in n:
		var a := samples[i]
		var b := samples[(i + 1) % n]
		turn.append(atan2(b.tx * a.tz - b.tz * a.tx, a.tx * b.tx + a.tz * b.tz) / C.SAMPLE_SPACING)
	var wanted: Array[float] = []  # banking wanted, as a signed share of BANK_MAX
	for i in n:
		var average := _smooth(turn, i)
		wanted.append(signf(average) * clampf((absf(average) - C.BANK_FROM) / (C.BANK_FULL - C.BANK_FROM), 0.0, 1.0))
	var wall := width / 2.0 + C.OFFROAD_MARGIN
	for i in n:
		var share := _smooth(wanted, i)  # averaged again, so the road twists gradually
		samples[i].slope = tan(C.BANK_MAX * share)
		samples[i].bank = absf(share)
		samples[i].y += wall * absf(samples[i].slope)  # lifted so the inside wall stays at the base height
	for i in n:
		samples[i].grade = (samples[(i + 1) % n].y - samples[i].y) / C.SAMPLE_SPACING


## The average of values over the samples around i.
func _smooth(values: Array[float], i: int) -> float:
	var n := values.size()
	var total := 0.0
	for j in range(-C.BANK_WINDOW, C.BANK_WINDOW + 1):
		total += values[posmod(i + j, n)]
	return total / (2 * C.BANK_WINDOW + 1)


## A point beside sample s: `lateral` metres left of the centre line, `up` metres above the road surface there.
func point(s: Dictionary, lateral: float, up := 0.0) -> Vector3:
	return Vector3(s.x + s.nx * lateral, s.y - lateral * s.slope + up, s.z + s.nz * lateral)


## Adds a strip that runs along the track between two edges, each given as [lateral, height above the road].
## An edge with a third entry `true` has its height measured from the floor instead.
##   start, count - the stretch of samples it covers (count -1 = the whole lap)
##   dash         - 0 for a solid strip, or draw this many samples then skip as many
func _ribbon(st: SurfaceTool, a: Array, b: Array, color: Color, start := 0, count := -1, dash := 0) -> void:
	var n := samples.size()
	if count < 0:
		count = n
	st.set_color(color)
	for i in count:
		if dash > 0 and (i / dash) % 2 == 1:
			continue
		if _cut and _hole[posmod(start + i, n)]:
			continue
		var s0 := samples[posmod(start + i, n)]
		var s1 := samples[posmod(start + i + 1, n)]
		var p := [_edge(s0, a), _edge(s0, b), _edge(s1, a), _edge(s1, b)]
		for k in [0, 1, 2, 1, 3, 2]:
			st.add_vertex(p[k])


func _edge(s: Dictionary, e: Array) -> Vector3:
	var v := point(s, e[0], e[1])
	if e.size() > 2:
		v.y = e[1]
	return v


## Builds the road, kerbs, run-off, walls, start line and floor into a child node that is not saved with the scene.
func _mesh() -> void:
	var half := width / 2.0
	var wall := half + C.OFFROAD_MARGIN
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cut = true
	_ribbon(st, [-half, 0.02], [half, 0.02], road_color)
	_ribbon(st, [-0.25, 0.04], [0.25, 0.04], Color.WHITE, 0, -1, 2)  # dashed centre line
	for side in [-1.0, 1.0]:
		_ribbon(st, [side * half, 0.012], [side * wall, 0.012], shoulder_color)  # run-off
		_ribbon(st, [side * half, 0.04], [side * (half - 1.0), 0.04], Color.WHITE)  # kerb
		_ribbon(st, [side * half, 0.05], [side * (half - 1.0), 0.05], Color("ff6f61"), 0, -1, 1)  # kerb stripes
		_ribbon(st, [side * wall, 0.0], [side * wall, 1.2], Color("fff4e0"))  # wall
		_ribbon(st, [side * (wall - 0.05), 0.35], [side * (wall - 0.05), 0.85], Color("ff9d3c"), 0, -1, 2)  # wall stripes
		_ribbon(st, [side * wall, 1.2], [side * (wall + 0.5), 1.2], Color("3a2a1a"))  # wall top
		_ribbon(st, [side * wall, 0.0], [side * (wall + C.BERM_WIDTH), -0.02, true], shoulder_color)  # slope down to the floor
	_cut = false
	var n := samples.size()
	var extras: Array[Node3D] = []  # hoops, added beside the mesh below
	for j in jumps:
		# Ramp: one sloped panel from wall to wall. Then the gap: a pit with a coloured floor, and a hoop over it.
		var foot := samples[j]
		var lip := samples[(j + C.RAMP_SAMPLES) % n]
		st.set_color(Color("ff9d3c"))
		var quad := [point(foot, -wall, 0.06), point(foot, wall, 0.06), point(lip, -wall, C.RAMP_HEIGHT), point(lip, wall, C.RAMP_HEIGHT)]
		for k in [0, 1, 2, 1, 3, 2]:
			st.add_vertex(quad[k])
		var gap := j + C.RAMP_SAMPLES
		var dark := road_color.darkened(0.3)
		_ribbon(st, [-wall, 0.3 - C.JUMP_RISE], [wall, 0.3 - C.JUMP_RISE], gap_color, gap, C.WATER_SAMPLES)
		for side in [-1.0, 1.0]:
			_ribbon(st, [side * wall, 0.0], [side * wall, -C.JUMP_RISE], dark, gap, C.WATER_SAMPLES)
		for end in [gap, gap + C.WATER_SAMPLES]:  # the cut faces of the road at each end of the gap
			var e := samples[end % n]
			st.set_color(dark)
			var face := [point(e, -wall, 0.0), point(e, wall, 0.0), point(e, -wall, -C.JUMP_RISE), point(e, wall, -C.JUMP_RISE)]
			for k in [0, 1, 2, 1, 3, 2]:
				st.add_vertex(face[k])
		var mid := samples[(gap + C.WATER_SAMPLES / 2) % n]
		var hoop := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = C.HOOP_RADIUS - 1.3
		ring.outer_radius = C.HOOP_RADIUS + 1.3
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color("ffd23f")
		ring.material = gold
		hoop.mesh = ring
		hoop.position = Vector3(mid.x, mid.y + 4.0, mid.z)
		hoop.rotation = Vector3(PI / 2.0, atan2(mid.tx, mid.tz), 0.0)  # stood up, facing along the road
		extras.append(hoop)
	for p in pads:
		_ribbon(st, [p.offset - C.PAD_WIDTH / 2.0, 0.05], [p.offset + C.PAD_WIDTH / 2.0, 0.05], Color("ffd23f"), p.index, C.PAD_SAMPLES)
		_ribbon(st, [p.offset - C.PAD_WIDTH / 4.0, 0.056], [p.offset + C.PAD_WIDTH / 4.0, 0.056], Color("ff9d3c"), p.index, C.PAD_SAMPLES, 1)
	for t in tunnels:
		# A round arch of flat panels from one wall over to the other, with darker ribs inside and a pale frame at each mouth.
		var steps := 10
		for k in steps:
			var a := _arch(PI * k / steps, wall)
			var b := _arch(PI * (k + 1) / steps, wall)
			_ribbon(st, a, b, tunnel_color, t.index, t.length)
			_ribbon(st, [a[0] * 0.995, a[1] - 0.05], [b[0] * 0.995, b[1] - 0.05], tunnel_color.darkened(0.3), t.index, t.length, 2)
			for end in [t.index, t.index + t.length - 1]:
				_ribbon(st, [a[0] * 1.07, a[1] * 1.07], [b[0] * 1.07, b[1] * 1.07], Color("fff4e0"), end, 1)
	# Start / finish: a checkered line two squares deep.
	var squares := int(round(width / (C.SAMPLE_SPACING / 2.0)))
	for c in squares:
		var x0 := -half + width * c / squares
		var x1 := -half + width * (c + 1) / squares
		for row in 2:
			_ribbon(st, [x0, 0.045], [x1, 0.045], Color("2b2b2b") if (c + row) % 2 else Color.WHITE, samples.size() - 1 + row, 1)
	# The floor: one big rectangle under everything.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for s in samples:
		lo = lo.min(Vector2(s.x, s.z))
		hi = hi.max(Vector2(s.x, s.z))
	lo -= Vector2.ONE * ground_margin
	hi += Vector2.ONE * ground_margin
	st.set_color(ground_color)
	var corners := [Vector3(lo.x, -0.05, lo.y), Vector3(hi.x, -0.05, lo.y), Vector3(lo.x, -0.05, hi.y), Vector3(hi.x, -0.05, hi.y)]
	for k in [0, 1, 2, 1, 3, 2]:
		st.add_vertex(corners[k])

	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	var built := MeshInstance3D.new()
	built.name = "_Built"
	built.mesh = st.commit()
	built.material_override = look
	add_child(built)  # no owner is set, so the editor does not save it into the scene file
	for extra in extras:
		built.add_child(extra)
	# Hazards: a mover's model (the race moves it), or a zone's patch on the road (the race fades it when off) with its model at the roadside.
	hazard_looks.clear()
	for h in hazards:
		if not h.is_zone:
			var body := Models.fitted("prop-" + h.model, h.size)
			var at := mover_at(h, 0.0)
			body.position = Vector3(at.x, ground_y(at.x, at.y), at.y)
			built.add_child(body)
			hazard_looks.append(body)
			continue
		var paint := SurfaceTool.new()
		paint.begin(Mesh.PRIMITIVE_TRIANGLES)
		_ribbon(paint, [-half, 0.055], [half, 0.055], Color.WHITE, h.index, h.length)
		var patch := MeshInstance3D.new()
		patch.mesh = paint.commit()
		var tint := StandardMaterial3D.new()
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.cull_mode = BaseMaterial3D.CULL_DISABLED
		tint.albedo_color = Color(h.color, 0.75)
		patch.material_override = tint
		built.add_child(patch)
		hazard_looks.append(patch)
		if h.model != "":
			var sides := [-signf(h.push)] if h.push != 0.0 else [-1.0, 1.0]  # a wind zone's machine stands on the side the wind comes from
			for side in sides:
				var s := samples[(h.index + h.length / 2) % n]
				var post := Models.fitted("prop-" + h.model, h.size)
				post.position = point(s, side * (half + C.OFFROAD_MARGIN / 2.0))
				post.rotation.y = atan2(-side * s.nx, -side * s.nz)  # facing the road
				built.add_child(post)


## Where a mover hazard is at a given race time, as Vector2(x, z). It depends only on the time,
## so every machine in a multiplayer race agrees without sending anything.
func mover_at(h: Dictionary, time: float) -> Vector2:
	var n := samples.size()
	var along := fposmod(h.index + h.along * time, n)
	var a := samples[int(along)]
	var b := samples[(int(along) + 1) % n]
	var f := along - floorf(along)
	var lateral: float = h.lateral + h.sweep * sin(h.rate * time + h.index)  # the index puts each mover at a different point of its swing
	return Vector2(lerpf(a.x, b.x, f) + a.nx * lateral, lerpf(a.z, b.z, f) + a.nz * lateral)


## Whether a zone hazard is switched on at a given race time.
func zone_on(h: Dictionary, time: float) -> bool:
	return h.period <= 0.0 or fposmod(time + h.index, h.period) < h.on


## A point on a tunnel's arch: [lateral, height above the road] at `turn` radians round from the right-hand wall.
func _arch(turn: float, wall: float) -> Array:
	return [-wall * cos(turn), 1.2 + (C.TUNNEL_HEIGHT - 1.2) * sin(turn)]


## Finds where a point is relative to the track: [index of the nearest sample, metres left of the centre line].
## hint is the sample found last time (only nearby samples are checked), or -1 to search the whole lap.
func locate(x: float, z: float, hint := -1) -> Array:
	var n := samples.size()
	var from := 0 if hint < 0 else hint - C.LOCATE_WINDOW
	var count := n if hint < 0 else 2 * C.LOCATE_WINDOW + 1
	var best := 0
	var best_dist := INF
	for j in count:
		var i := posmod(from + j, n)
		var s := samples[i]
		var dist: float = (x - s.x) * (x - s.x) + (z - s.z) * (z - s.z)
		if dist < best_dist:
			best_dist = dist
			best = i
	var b := samples[best]
	return [best, (x - b.x) * b.nx + (z - b.z) * b.nz]


## Height of the road surface under a point (m).
func ground_y(x: float, z: float, hint := -1) -> float:
	var loc := locate(x, z, hint)
	var s := samples[loc[0]]
	var along: float = (x - s.x) * s.tx + (z - s.z) * s.tz
	var reach := width / 2.0 + C.OFFROAD_MARGIN
	return s.y + along * s.grade - clampf(loc[1], -reach, reach) * s.slope
