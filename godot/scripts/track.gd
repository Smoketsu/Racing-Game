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
const Art = preload("res://scripts/circuit_art.gd")
const Models = preload("res://scripts/models.gd")
const FLOOR_SHADER = preload("res://scripts/floor.gdshader")

@export var room_id := ""

## Road width (m).
@export var width := 28.0:
	set(v): width = v; _queue()
## Outer jump decoration, independent of the smaller bonus target.
@export var hoop_radius := C.HOOP_RADIUS:
	set(v): hoop_radius = v; _queue()
@export var accent_color := Color("ff6144"):
	set(v): accent_color = v; _queue()
@export var lamp_color := Color("ffce62"):
	set(v): lamp_color = v; _queue()
@export var road_color := Color("6b5b95"):
	set(v): road_color = v; _queue()
## Colour of the run-off strip between road and wall, and of the slopes beside raised road.
@export var shoulder_color := Color("a8d5be"):
	set(v): shoulder_color = v; _queue()
## Colour of the floor.
@export var ground_color := Color("bfe3d0"):
	set(v): ground_color = v; _queue()
## The floor's pattern, drawn in Ground Color and Ground Color B, repeating every Ground Tile metres.
@export_enum("plain", "checker", "planks", "stripes", "bricks") var ground_pattern := 0:
	set(v): ground_pattern = v; _queue()
@export var ground_color_b := Color("a8d5be"):
	set(v): ground_color_b = v; _queue()
@export var ground_tile := 40.0:
	set(v): ground_tile = v; _queue()
## Fill the inside of the loop with water (a bathtub). Pool Color is the water.
@export var pool := false:
	set(v): pool = v; _queue()
@export var pool_color := Color("4fc3f7"):
	set(v): pool_color = v; _queue()

@export_group("Basin")
## A hollow in the floor that the main road dives through: a bath, a sink, a hole in the floorboards or a storm
## drain. This is its outline on the floor (x and z of a corner, then its size, m); no size means no basin.
@export var basin := Rect2():
	set(v): basin = v; _queue()
## How far its bottom lies below the floor (m).
@export var basin_depth := 22.0:
	set(v): basin_depth = v; _queue()
## Radius of its corners (m).
@export var basin_corner := 50.0:
	set(v): basin_corner = v; _queue()
@export var basin_color := Color("f4f8fb"):
	set(v): basin_color = v; _queue()
## In a room where the course stands on something high, the colour of its sides (clear = the course is on the room's floor).
@export var plinth_color := Color.TRANSPARENT:
	set(v): plinth_color = v; _queue()
@export_group("")

## Colour of the sky and distance haze; the game applies it when the track loads.
@export var sky_color := Color("ffe9c9")
## How far the floor reaches beyond the track on every side (m).
@export var ground_margin := 300.0:
	set(v): ground_margin = v; _queue()

## Inlay colour along the landing straights (kept under its original scene key).
@export var gap_color := Color("4fc3f7"):
	set(v): gap_color = v; _queue()
@export var tunnel_color := Color("c9995c"):
	set(v): tunnel_color = v; _queue()

var samples: Array[Dictionary] = []  ## see the top of this file
var basin_rim := PackedVector2Array()  ## the basin's outline with its corners rounded; empty without a basin
var toast_props: Array[MeshInstance3D] = []  ## the two toys bouncing in the launcher (toast in the Kitchen)
var toaster := -1  ## sample of the first shortcut where its launcher's spring plate starts, or -1
var launch_turn := "RIGHT"  ## which way that shortcut bends after the plate, for the landing-drift hint
var jumps: Array[int] = []  ## the sample each jump's ramp starts at (from the Jump markers)
var pads: Array[Dictionary] = []  ## Treat Strips with index, base offset, sweep amplitude and rate
var springs: Array[Dictionary] = []  ## spring pads on the main road, as { index, offset }: sample and metres left of centre
var trail: Array[Dictionary] = []  ## Treat Strips that open on the final lap, as { index, offset }
var _trail_looks: Array[MeshInstance3D] = []  ## what draws them
var tunnels: Array[Dictionary] = []  ## tunnels as { index, length } in samples
var bags: Array[int] = []  ## the sample each row of Treat Bags sits at
## Hazards, from the Mover and Zone markers. Each is a Dictionary holding the marker's settings (see feature.gd)
## plus: is_zone, index (the sample it starts at) and lateral (metres left of the centre line).
var hazards: Array[Dictionary] = []
var hazard_looks: Array[Node3D] = []  ## what draws each hazard: a mover's model, or a zone's patch on the road
## Shortcuts, alternate routes and skyways, from the branch.gd paths under this track. Each is a Dictionary:
##   from, to - the main-loop samples where it leaves and rejoins
##   width, margin - road width, and run-off between road edge and wall (m)
##   samples  - its own samples, like the main ones, plus main (the main-loop sample each counts as for
##              progress), and for a skyway high (up in the air there) and air (no road there yet)
##   pad      - the sample its Treat Strip starts at, or -1
##   lift     - above 0 for a skyway: how high it runs (m); side: which side of the main road its pad is on
var branches: Array[Dictionary] = []
@export var shelf_color := Color("b98b5a"):  ## colour of the shelf a skyway runs along
	set(v): shelf_color = v; _queue()
var _rs: Array = []  ## the samples _ribbon draws along: the main loop's, or a branch's
var _open := false  ## whether that road is open-ended (a branch) rather than a loop
var _mask: Array = []  ## per sample of that road: true where _ribbon draws nothing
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
	basin_rim = _outline(0.0) if basin.has_area() else PackedVector2Array()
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
	_branches()
	_join_surfaces()
	toaster = -1
	if not branches.is_empty() and branches[0].samples.size() >= 20:
		toaster = branches[0].samples.size() / 2 + 6
		var plate: Dictionary = branches[0].samples[toaster]
		var exit: Dictionary = branches[0].samples[-1]
		launch_turn = "LEFT" if plate.nx * exit.tx + plate.nz * exit.tz > 0.0 else "RIGHT"
	if DisplayServer.get_name() != "headless" or Engine.is_editor_hint():
		_mesh()


## Reads the feature markers under this track, and makes the road climb to each jump.
func _features() -> void:
	jumps.clear()
	pads.clear()
	springs.clear()
	trail.clear()
	tunnels.clear()
	bags.clear()
	hazards.clear()
	var n := samples.size()
	for marker in find_children("*", "Marker3D", true, false):
		if not "kind" in marker:
			continue
		var at: Vector3 = to_local(marker.global_position) if marker.is_inside_tree() else marker.position
		var loc := _nearest_main(at.x, at.z, -1)
		match marker.kind:
			0: jumps.append(loc[0])
			1: pads.append({ "index": loc[0], "sweep": marker.sweep, "rate": marker.rate, "offset": clampf(loc[1], -width / 2.0 + C.PAD_WIDTH / 2.0, width / 2.0 - C.PAD_WIDTH / 2.0) })
			2: tunnels.append({ "index": loc[0], "length": marker.length })
			3: bags.append(loc[0])
			6: springs.append({ "index": loc[0], "offset": clampf(loc[1], C.TOAST_HALF - width / 2.0, width / 2.0 - C.TOAST_HALF) })
			7: trail.append({ "index": loc[0], "offset": clampf(loc[1], (C.PAD_WIDTH - width) / 2.0, (width - C.PAD_WIDTH) / 2.0) })
			4, 5: hazards.append({
				"is_zone": marker.kind == 5, "index": loc[0], "lateral": loc[1], "length": marker.length, "effect": marker.effect, "model": marker.model, "size": marker.size,
				"along": marker.along, "sweep": marker.sweep, "rate": marker.rate, "color": marker.color, "period": marker.period, "on": marker.on,
				"grip": marker.grip, "speed": marker.speed, "push": marker.push })
	var runway_end := C.RAMP_SAMPLES + C.RUNWAY_SAMPLES
	for i in n:
		var rise := 0.0
		for j in jumps:
			var d := posmod(i - j, n)  # samples past the ramp's foot
			var before := n - d  # samples short of it
			var u := 0.0
			if before <= C.JUMP_APPROACH:
				u = 1.0 - float(before) / C.JUMP_APPROACH
			elif d <= runway_end:
				u = 1.0
			else:
				u = maxf(0.0, 1.0 - float(d - runway_end) / C.JUMP_DESCENT)
			rise = maxf(rise, C.JUMP_RISE * u * u * (3.0 - 2.0 * u))
		samples[i].y += rise
		# Swept kicker and catch slope. The raised lip and the fallback lane
		# are real track geometry shared by graphics, kart contact and shadows.
		samples[i].bowl = 0.0
		for j in jumps:
			var d := posmod(i-j, n)
			if d < C.RAMP_SAMPLES:
				var u := float(d) / C.RAMP_SAMPLES
				samples[i].y += 4.6 * u*u
			elif d <= runway_end:
				var u := float(d-C.RAMP_SAMPLES) / C.RUNWAY_SAMPLES
				var dip: float = 6.0 * pow(sin(PI*u), 2.0)
				samples[i].bowl = dip
				samples[i].y += 4.6 - dip
			elif d < runway_end + 12:
				samples[i].y += 4.6 * (1.0 - smoothstep(0.0, 12.0, float(d-runway_end)))


## What draws this room's set pieces. The Kitchen has its own script; the other rooms share one.
func art() -> RefCounted:
	return preload("res://scripts/kitchen_art.gd").new() if room_id == "kitchen" else preload("res://scripts/showpiece_art.gd").new()


## Race time, including on the host, controls both the painted target and the contact test.
func pad_offset(p: Dictionary, time: float) -> float:
	var reach := (width - C.PAD_WIDTH) * .5
	return clampf(p.offset + p.sweep * sin(p.index + p.rate * time), -reach, reach)


func animate_strips(time: float) -> void:
	for slice in toast_props:
		var phase := fposmod(time, 1.72)
		slice.position.y = slice.get_meta("rest") + maxf(0.0, phase*(1.15-phase))*25.0
	for p in pads:
		if p.sweep and p.has("material"):
			p.material.set_shader_parameter("offset", pad_offset(p, time))


## Opens or hides the final lap's trail of Treat Strips. Only what is drawn: kart.gd decides who may use them.
func show_trail(open: bool) -> void:
	for look in _trail_looks:
		look.visible = open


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
	# Approximate minimum turning radius over the next few car lengths.
	for i in n:
		var curvature := 0.0
		for j in range(-3, 4):
			curvature += turn[posmod(i + j, n)]
		samples[i].curvature = absf(curvature / 7.0)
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
## An edge with a third entry `true` is the foot of the slope beside a raised road: it lies on the floor, further out the
## higher the road is, and its height is measured from the floor.
##   start, count - the stretch of samples it covers (count -1 = the whole lap)
##   dash         - 0 for a solid strip, or draw this many samples then skip as many
func _ribbon(st: SurfaceTool, a: Array, b: Array, color: Color, start := 0, count := -1, dash := 0) -> void:
	var n := _rs.size()
	if count < 0:
		count = n - 1 if _open else n
	st.set_color(color)
	for i in count:
		if dash > 0 and (i / dash) % 2 == 1:
			continue
		var at := mini(start + i, n - 1) if _open else posmod(start + i, n)
		if _mask.size() > 0 and _mask[at]:
			continue
		var s0: Dictionary = _rs[at]
		var s1: Dictionary = _rs[mini(at + 1, n - 1)] if _open else _rs[posmod(at + 1, n)]
		var p := [_edge(s0, a), _edge(s0, b), _edge(s1, a), _edge(s1, b)]
		for k in [0, 1, 2, 1, 3, 2]:
			st.add_vertex(p[k])


func _edge(s: Dictionary, e: Array) -> Vector3:
	var v := point(s, e[0], e[1])
	if e.size() > 2:
		var reach := clampf((v.y - floor_at(v.x, v.z)) * C.BERM_RUN, C.BERM_LEAST, C.BERM_WIDTH)
		v += Vector3(s.nx, 0.0, s.nz) * signf(e[0]) * reach
		v.y = floor_at(v.x, v.z) + e[1]
	return v


## Only the suspended deck has open ends. Its pad and landing use the main road.
func _roads() -> Array[Dictionary]:
	var roads: Array[Dictionary] = [{ "samples": samples, "width": width, "margin": C.OFFROAD_MARGIN,
		"open": false, "skip": [], "foot": samples, "lift": 0.0 }]
	for b in branches:
		var skip: Array[bool] = []
		if b.lift > 0.0:
			for i in b.samples.size():
				skip.append(i < C.SKY_PAD_SAMPLES + C.SKY_GAP_SAMPLES or i >= b.samples.size() - C.SKY_EXIT_SAMPLES - 1)
		roads.append({ "branch": b, "samples": b.samples, "width": b.width, "margin": b.margin, "open": true,
			"skip": skip, "foot": b.samples if b.lift == 0.0 else [], "lift": b.lift })
	# Kerbs and shader markings must open on the same side of each split.
	for road in roads:
		road.cuts = {}
		for side in [-1.0, 1.0]:
			road.cuts[side] = _junction_cuts(road, roads, side)
	return roads


func set_rush_inlays(enabled: bool) -> void:
	var asphalt := get_node_or_null("_Built/Asphalt") as MeshInstance3D
	if not asphalt:  # headless multiplayer runs the race without a rendered road
		return
	asphalt.material_override.set_shader_parameter("rush_inlays", enabled)


## Builds the road, kerbs, run-off, walls, start line and floor into a child node that is not saved with the scene.
func _mesh() -> void:
	var half := width / 2.0
	var wall := half + C.OFFROAD_MARGIN
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roads := _roads()
	for road in roads:
		_rs = road.samples
		_open = road.open
		var edge: float = road.width / 2.0
		var side0: float = edge + road.margin
		_mask = road.skip
		for side in [-1.0, 1.0]:
			var cuts: Dictionary = road.cuts[side]
			if not _open:
				Art.signs(self, st, cuts, side, side0)
			# Keep the full load-bearing surface even when a junction interrupts the trim.
			_mask = road.skip
			var floor_h := -.025 if _open else 0.0
			_ribbon(st, [side * edge, floor_h], [side * side0, floor_h], shoulder_color)
			_ribbon(st, [side * edge, floor_h], [side * edge, .034 if road.lift > 0.0 else .02], shoulder_color)
			_ribbon(st, [side * side0, floor_h], [side * side0, -1.0], Art.INK)
			_mask = cuts.shoulder
			_ribbon(st, [side * edge, .017], [side * (edge+1.7), .017], shoulder_color.darkened(.28))
			_mask = cuts.wall
			_ribbon(st, [side * (side0-.8), .02], [side * side0, .02], Art.INK)
			_mask = cuts.kerb
			_ribbon(st, [side * edge, 0.04], [side * (edge - 1.0), 0.04], Color.WHITE)  # kerb
			_ribbon(st, [side * edge, 0.05], [side * (edge - 1.0), 0.05], accent_color, 0, -1, 1)  # kerb stripes
			_mask = cuts.wall
			_ribbon(st, [side * side0, 0.0], [side * side0, 2.0], Art.INK)  # wall
			_ribbon(st, [side * (side0 - 0.05), 0.55], [side * (side0 - 0.05), 1.58], accent_color, 0, -1, 3)  # wall stripes
			_ribbon(st, [side * side0, 2.0], [side * (side0 + 0.5), 2.0], lamp_color)  # wall top
			if road.lift == 0.0:
				_mask = cuts.berm
				_ribbon(st, [side * side0, 0.0], [side * side0, -0.02, true], shoulder_color)  # slope down to the floor
		_mask = road.skip
	for b in branches:
		_rs = b.samples
		_open = true
		_mask = []
		if b.lift > 0.0:
			var edge: float = b.width / 2.0
			_mask = roads[branches.find(b) + 1].skip
			var near: float = -b.side * (edge + b.margin + 1.5)  # the shelf's two edges: the wide side is the one away from the main road it left
			var far: float = b.side * (edge + b.margin + C.SHELF_EXTRA)
			# Only draw the shelf top OUTSIDE the barriers. A wide quad hidden
			# underneath can twist through the asphalt as banking changes.
			var reach: float = edge + b.margin
			for x in [near, far]:
				_ribbon(st, [signf(x)*reach, -.025], [x, -.06], shelf_color)
			var seams := [minf(near, far), -reach, -edge, edge, reach, maxf(near, far)]
			for i in range(seams.size()-1):
				_ribbon(st, [seams[i], -2.0], [seams[i+1], -2.0], shelf_color.darkened(.25))
			if b.samples.size() > C.SKY_PAD_SAMPLES + C.SKY_GAP_SAMPLES + C.SKY_EXIT_SAMPLES:
				Art.flyover(self, st, b, near, far)
			for lateral in [near, far]:
				_ribbon(st, [lateral, -0.06], [lateral, -2.0], shelf_color.darkened(0.25))
	_rs = samples
	_open = false
	_mask = []
	var n := samples.size()
	var extras: Array[Node3D] = []  # hoops, added beside the mesh below
	for j in jumps:
		# Launch at the top of the kicker. The lower lane remains driveable.
		var runway := j + C.RAMP_SAMPLES
		Art.runway(self, st, runway, half)
		var mid := samples[(runway + C.RUNWAY_SAMPLES / 2) % n]
		var hoop := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.rings = 40
		ring.ring_segments = 8
		ring.inner_radius = hoop_radius - 1.3
		ring.outer_radius = hoop_radius + 1.3
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color("ffc42f")
		gold.emission_enabled = true
		gold.emission = Color("9a4b11")
		ring.material = gold
		hoop.mesh = ring
		hoop.position = Vector3(mid.x, mid.y + 9.0, mid.z)
		hoop.rotation = Vector3(PI / 2.0, atan2(mid.tx, mid.tz), 0.0)  # stood up, facing along the road
		extras.append(hoop)
		var target := MeshInstance3D.new()
		var sweet := TorusMesh.new()
		sweet.inner_radius = C.TARGET_RADIUS - .27
		sweet.outer_radius = C.TARGET_RADIUS + .27
		sweet.rings = 32
		sweet.ring_segments = 6
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color = Color("55ffdf")
		sweet.material = light
		target.mesh = sweet
		target.position = point(mid, 0.0, C.TARGET_HEIGHT)
		target.rotation = hoop.rotation
		extras.append(target)
	for p in springs:
		Art.kicker(self, st, p)
	# The gantry over the start line: two posts and a banner with the game's name on both faces.
	var line := samples[0]
	Art.gate(self, st, line, wall)
	var banner := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(2.0 * wall + 4.0, (2.0 * wall + 4.0) / 8.0, 1.2)
	var gantry := StandardMaterial3D.new()
	gantry.albedo_color = Art.INK
	board.material = gantry
	banner.mesh = board
	banner.position = Vector3(line.x, line.y + C.GANTRY_HEIGHT, line.z)
	banner.rotation.y = atan2(line.tx, line.tz)
	for face in [-1.0, 1.0]:
		var words := Label3D.new()
		words.text = "NARDY RACING"
		words.font_size = 160
		words.outline_size = 24
		words.pixel_size = board.size.y / 308.0
		words.position.z = face * 0.65
		words.rotation.y = 0.0 if face > 0.0 else PI
		banner.add_child(words)
	extras.append(banner)
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pole := CylinderMesh.new()
		pole.top_radius = 1.0
		pole.bottom_radius = 1.2
		pole.height = C.GANTRY_HEIGHT
		pole.material = gantry
		post.mesh = pole
		post.position = point(line, side * (wall + 1.5), C.GANTRY_HEIGHT / 2.0)
		extras.append(post)
	for b in branches:
		if b.lift == 0.0:
			continue
		for i in b.samples.size():  # a leg under the shelf every few samples, unless it would stand on a road
			var s: Dictionary = b.samples[i]
			if not s.get("high", false) or s.get("air", false):
				continue
			if i % 7 != 0:
				continue
			if roads.any(func(r): return r.foot.any(func(o): return Vector2(o.x - s.x, o.z - s.z).length() < r.width / 2.0 + r.margin + 2.0)):
				continue
			var leg := MeshInstance3D.new()
			var post := BoxMesh.new()
			var ground_level := floor_at(s.x, s.z)
			post.size = Vector3(3.0, s.y - 2.0 - ground_level, 3.0)
			var wood := StandardMaterial3D.new()
			wood.albedo_color = shelf_color.darkened(0.25)
			post.material = wood
			leg.mesh = post
			leg.position = Vector3(s.x, (s.y - 2.0 + ground_level) / 2.0, s.z)
			leg.rotation.y = atan2(s.tx, s.tz)
			extras.append(leg)
	_mask = []
	toast_props.clear()
	if toaster >= 0 and room_id != "":
		art().build(self,st,extras)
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
	for road in roads:
		for s in road.samples:
			lo = lo.min(Vector2(s.x, s.z))
			hi = hi.max(Vector2(s.x, s.z))
	lo -= Vector2.ONE * ground_margin
	hi += Vector2.ONE * ground_margin
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut := lo.y if basin_rim.is_empty() else basin.get_center().y  # the floor is laid in two halves that meet here, so the basin is a bay in each and not a hole
	for half_floor in [Rect2(lo, Vector2(hi.x - lo.x, cut - lo.y)), Rect2(lo.x, cut, hi.x - lo.x, hi.y - cut)]:
		if not half_floor.has_area():
			continue
		var tile := PackedVector2Array([half_floor.position, Vector2(half_floor.end.x, half_floor.position.y), half_floor.end, Vector2(half_floor.position.x, half_floor.end.y)])
		for piece in ([tile] if basin_rim.is_empty() else Geometry2D.clip_polygons(tile, basin_rim)):
			for k in Geometry2D.triangulate_polygon(piece):
				ground.add_vertex(Vector3(piece[k].x, -0.05, piece[k].y))
	floor_mesh.mesh = ground.commit()
	_hollow(st, lo, hi)
	var pattern := ShaderMaterial.new()
	pattern.shader = FLOOR_SHADER
	pattern.set_shader_parameter("a", ground_color)
	pattern.set_shader_parameter("b", ground_color_b)
	pattern.set_shader_parameter("tile", ground_tile)
	pattern.set_shader_parameter("kind", ground_pattern)
	floor_mesh.material_override = pattern
	extras.append(floor_mesh)
	if pool:
		# Water filling the inside of the loop, edged by the inner wall.
		var centre := (lo + hi) / 2.0
		var inner := signf(_nearest_main(centre.x, centre.y, -1)[1]) * wall  # the inner wall, as a lateral offset
		var rim := PackedVector2Array()
		for s in samples:
			rim.append(Vector2(s.x + s.nx * inner, s.z + s.nz * inner))
		var tris := Geometry2D.triangulate_polygon(rim)
		st.set_color(pool_color)
		for k in tris:
			st.add_vertex(Vector3(rim[k].x, -0.03, rim[k].y))

	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	var built := MeshInstance3D.new()
	built.name = "_Built"
	built.mesh = st.commit()
	built.material_override = look
	for slice in toast_props:
		slice.material_override = look
	add_child(built)  # no owner is set, so the editor does not save it into the scene file
	Art.deck(self, roads, built)
	preload("res://scripts/house.gd").new().build(self, built, look)
	Art.crowd(self, built)
	for j in jumps:
		Art.strip(self, built, samples, j, C.RAMP_SAMPLES, wall, Color("ff8b31"))
	for p in pads:
		p.material = Art.strip(self, built, samples, p.index, C.PAD_SAMPLES, C.PAD_WIDTH*.5,
			Color("26ebfc") if p.sweep else Color("ff9714"))
		p.material.set_shader_parameter("offset", pad_offset(p, 0.0))
	for p in springs:
		Art.strip(self, built, samples, p.index, C.SPRING_SAMPLES, C.TOAST_HALF, Color("ff5232")).set_shader_parameter("offset", p.offset)
	_trail_looks.clear()
	for p in trail:
		Art.strip(self, built, samples, p.index, C.PAD_SAMPLES, C.PAD_WIDTH*.5, Color("b04dff")).set_shader_parameter("offset", p.offset)
		var treat: MeshInstance3D = built.get_child(-1)
		treat.visible = false
		_trail_looks.append(treat)
	if toaster >= 0:
		Art.strip(self, built, branches[0].samples, toaster, 4, C.TOAST_HALF, Color("ff5232"))
	for b in branches:
		if b.pad >= 0:
			Art.strip(self, built, b.samples, b.pad, C.PAD_SAMPLES, C.PAD_WIDTH*.5, Color("ff9714"))
		if b.lift > 0.0:
			Art.strip(self, built, b.samples, 0, C.SKY_PAD_SAMPLES-1, b.width*.5, Color("ff3997"))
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
		for i in h.length:
			for k in [0, 1, 2, 1, 3, 2]:
				var j: int = i + (k >> 1)
				var x := half if k % 2 else -half
				paint.set_uv(Vector2(x, j * C.SAMPLE_SPACING))
				paint.add_vertex(point(samples[(h.index + j) % n], x, .075))
		var patch := MeshInstance3D.new()
		patch.mesh = paint.commit()
		var tint := ShaderMaterial.new()
		tint.shader = preload("res://scripts/hazard.gdshader")
		tint.set_shader_parameter("paint", h.color)
		tint.set_shader_parameter("wind", h.push)
		tint.set_shader_parameter("burner", h.model == "burner")
		tint.set_shader_parameter("safe_half", C.SAFE_HALF)
		tint.set_shader_parameter("safe_center", clear_lane(h, 0.0))
		tint.set_shader_parameter("strength", .78 if zone_on(h, 0.0) else .07)
		patch.material_override = tint
		built.add_child(patch)
		hazard_looks.append(patch)
		if h.model != "":
			var sides := [-signf(h.push)] if h.push != 0.0 else [-1.0, 1.0]  # a wind zone's machine stands on the side the wind comes from
			for side in sides:
				var s := samples[(h.index + h.length / 2) % n]
				# The shoulder can also be a shortcut entrance or merge. Reserve the
				# full footprint of the decorative model before placing it there.
				var at := point(s, side * (half + C.OFFROAD_MARGIN - h.size * .3))
				if branches.any(func(b): return b.samples.any(func(r):
					return Vector2(r.x-at.x, r.z-at.z).length() < b.width*.5 + b.margin + h.size*.71)):
					continue
				var post := Models.fitted("prop-" + h.model, h.size)
				post.position = at
				post.rotation.y = atan2(-side * s.nx, -side * s.nz)  # facing the road
				built.add_child(post)


## Draws the basin's sides and bottom, and the sides of whatever the course stands on. lo, hi: corners of the floor.
func _hollow(st: SurfaceTool, lo: Vector2, hi: Vector2) -> void:
	if basin_rim.size():
		var foot := _outline(basin_depth * C.BASIN_LEAN)  # the sides slope in towards the bottom
		for k in basin_rim.size():
			var next := (k + 1) % basin_rim.size()
			var away := (basin_rim[k] - basin.get_center()).normalized()
			var tint := basin_color.darkened(.1 + .09 * away.dot(Vector2(.5, .8)))
			Art.quad(st, Vector3(basin_rim[k].x, -.05, basin_rim[k].y), Vector3(basin_rim[next].x, -.05, basin_rim[next].y),
				Vector3(foot[k].x, -basin_depth, foot[k].y), Vector3(foot[next].x, -basin_depth, foot[next].y), tint)
		st.set_color(basin_color.darkened(.05))
		for k in Geometry2D.triangulate_polygon(foot):
			st.add_vertex(Vector3(foot[k].x, -basin_depth, foot[k].y))
	if plinth_color.a > 0.0:
		var drop: float = get_node("Room/WallNorth").position.y  # the room's own floor
		var corners := [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]
		for k in 4:
			var a: Vector2 = corners[k]
			var b: Vector2 = corners[(k + 1) % 4]
			Art.quad(st, Vector3(a.x, -.05, a.y), Vector3(b.x, -.05, b.y), Vector3(a.x, drop, a.y), Vector3(b.x, drop, b.y), plinth_color.darkened(.1 * (k % 2)))


## The clear lane drifts across a zone. Its position uses the same race clock as the active interval.
func clear_lane(h: Dictionary, time: float) -> float:
	return (width * .5 - C.SAFE_HALF - 2.0) * sin(h.index + .48 * time)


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


## The main-loop sample nearest a point: [index, metres left of the centre line].
## hint is the sample found last time (only nearby samples are checked), or -1 to search the whole lap.
func _nearest_main(x: float, z: float, hint: int) -> Array:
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
	return [best, (x - b.x) * b.nx + (z - b.z) * b.nz, best_dist]


## Finds where a point is relative to the track. Returns [index, lateral, branch, at]:
##   index   - nearest main-loop sample; on a branch, the main sample that spot counts as
##   lateral - metres left of the centre line of the road it is on
##   branch  - which branch it is on (index into branches), or -1 on the main loop
##   at      - on a branch, the nearest branch sample
## hint is the main-loop sample found last time, or -1 to search everything. `on` is the branch the point
## was on last time: a skyway's elevated part can only be reached from the skyway itself, never from below.
func locate(x: float, z: float, hint := -1, on := -1) -> Array:
	var best := [0, 0.0, -1, 0]
	var best_dist := INF
	if on >= 0 and branches[on].lift > 0.0:
		var rows: Array = branches[on].samples
		for at in rows.size():
			var s: Dictionary = rows[at]
			var dist: float = (x - s.x) * (x - s.x) + (z - s.z) * (z - s.z)
			if dist < best_dist:
				best_dist = dist
				best = [s.main, (x - s.x) * s.nx + (z - s.z) * s.nz, on, at]
		if rows[best[3]].get("high", false):
			return best
		best_dist = INF  # at its pad or its exit: the roads below count too
	var main := _nearest_main(x, z, hint)
	best = [main[0], main[1], -1, 0]
	best_dist = main[2]
	for number in branches.size():
		var b := branches[number]
		if hint >= 0 and (hint < b.from - C.LOCATE_WINDOW or hint > b.to + C.LOCATE_WINDOW):
			continue  # this branch is elsewhere on the lap
		for at in b.samples.size():
			var s: Dictionary = b.samples[at]
			var lateral: float = (x - s.x) * s.nx + (z - s.z) * s.nz
			if b.lift > 0.0:
				if s.get("high", false):
					continue  # only reachable from the skyway itself
				if at >= C.SKY_PAD_SAMPLES and number != on:
					continue  # its exit is where it lands on the main road: only karts coming off it are there
				if at < C.SKY_PAD_SAMPLES and absf(lateral) > b.width / 2.0:
					continue  # only on the pad itself, not beside it
			var dist: float = (x - s.x) * (x - s.x) + (z - s.z) * (z - s.z)
			if dist < best_dist:
				best_dist = dist
				best = [s.main, lateral, number, at]
	return best


## The sample a locate() result refers to: a branch's, or the main loop's.
func sample_of(loc: Array) -> Dictionary:
	return branches[loc[2]].samples[loc[3]] if loc[2] >= 0 else samples[loc[0]]


## Height of the road surface under a point (m). hint and on are as for locate.
func ground_y(x: float, z: float, hint := -1, on := -1) -> float:
	var loc := locate(x, z, hint, on)
	var s := sample_of(loc)
	var along: float = (x - s.x) * s.tx + (z - s.z) * s.tz
	var reach: float = (branches[loc[2]].width / 2.0 + branches[loc[2]].margin) if loc[2] >= 0 else width / 2.0 + C.OFFROAD_MARGIN
	return s.y + along * s.grade - clampf(loc[1], -reach, reach) * s.slope


## Reads the branch.gd paths under this track and cuts each into samples.
func _branches() -> void:
	branches.clear()
	for node in find_children("*", "Path3D", true, false):
		if not "skyway" in node or node.curve == null or node.curve.point_count < 2:
			continue
		var length: float = node.curve.get_baked_length()
		var count := int(round(length / C.SAMPLE_SPACING))
		if count < 8:
			continue
		var pts: Array[Vector3] = []
		for i in count + 1:
			var p: Vector3 = node.curve.sample_baked(length * i / count, true)
			pts.append(to_local(node.to_global(p)) if node.is_inside_tree() else node.transform * p)
		var from: int = _nearest_main(pts[0].x, pts[0].z, -1)[0]
		var to: int = _nearest_main(pts[count].x, pts[count].z, -1)[0]
		if to <= from:
			push_warning("Branch %s must rejoin the main road further round the lap than it leaves it (and not across the start line)." % node.name)
			continue
		var lift: float = C.SKY_HEIGHT if node.skyway else 0.0
		var rows: Array[Dictionary] = []
		for i in count:
			var d := Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).normalized()
			rows.append({ "x": pts[i].x, "z": pts[i].z, "tx": d.x, "tz": d.y, "nx": d.y, "nz": -d.x, "grade": 0.0, "slope": 0.0, "bank": 0.0,
				"y": lerpf(samples[from].y, samples[to].y, float(i) / count),  # evenly from the main road's height where it leaves to where it rejoins
				"main": from + (to - from) * i / count })
		if lift > 0.0:
			for i in range(C.SKY_PAD_SAMPLES, count - C.SKY_EXIT_SAMPLES):
				rows[i].high = true
				rows[i].air = i < C.SKY_PAD_SAMPLES + C.SKY_GAP_SAMPLES
		var first := _nearest_main(pts[0].x, pts[0].z, from)
		branches.append({ "label": str(node.name), "from": from, "to": to, "width": node.width, "margin": C.SKY_MARGIN if lift > 0.0 else C.CUT_MARGIN, "samples": rows,
			"pad": count / 2 if node.treat_strip else -1, "lift": lift, "side": signf(first[1]) })


## Give both routes the very same sloping plane through a split. Matching centre
## heights alone leaves a step across each kerb when the two roads diverge.
func _join_surfaces() -> void:
	for b in branches:
		if b.lift > 0.0:
			continue
		var a := samples[b.from]
		var end := samples[b.to]
		var axis := Vector2(end.x - a.x, end.z - a.z)
		var slope: Vector2 = axis * ((end.y - a.y) / maxf(1.0, axis.length_squared()))
		var origin := Vector2(a.x, a.z)
		var base: float = a.y
		# Keep the lowest outside shoulder above the room floor.
		var first := _reach(b, b.from, -1)
		var last := _reach(b, b.to, 1)
		for r in [samples.slice(maxi(0, first - 4), last + 5), b.samples]:
			for s in r:
				var low := (Vector2(s.x, s.z)-origin).dot(slope) - (width*.5+C.OFFROAD_MARGIN)*absf(Vector2(s.nx,s.nz).dot(slope))
				base = maxf(base, .35 - low)
		for s in b.samples:
			_project(s, origin, base, slope, 1.0)
		for i in range(maxi(0, first-14), mini(samples.size(), last+15)):
			var distance := maxi(first-i, i-last)
			_project(samples[i], origin, base, slope, 1.0 - smoothstep(4.0, 14.0, float(distance)))
	_dive()
	_grades(samples, true)
	# Refit the launch pad and elevated path to any nearby changed banks.
	for b in branches:
		if b.lift > 0.0:
			_fit_sky(b)
		_grades(b.samples, false)


## The basin's outline, drawn in by `inset` metres on every side.
func _outline(inset: float) -> PackedVector2Array:
	var box := basin.grow(-inset)
	var turn := clampf(basin_corner - inset, 1.0, minf(box.size.x, box.size.y) * .5)  # corner radius here
	var rim := PackedVector2Array()
	for corner in 4:
		var middle := Vector2(box.end.x - turn if corner in [0, 3] else box.position.x + turn, box.end.y - turn if corner < 2 else box.position.y + turn)
		for k in C.BASIN_FACETS + 1:
			rim.append(middle + Vector2.from_angle((corner + float(k) / C.BASIN_FACETS) * PI * .5) * turn)
	return rim


## Height of the bare floor at a point: 0, or the bottom of the basin.
func floor_at(x: float, z: float) -> float:
	return -basin_depth if basin_rim.size() and Geometry2D.is_point_in_polygon(Vector2(x, z), basin_rim) else 0.0


## Sinks the main road to the bottom of the basin, with a slope at either end. Each sample's `sink` is how far it went down.
func _dive() -> void:
	if basin_rim.is_empty():
		return
	var start := -1  # first sample of the stretch inside the basin, or -1 while outside
	for i in samples.size() + 1:
		var inside := i < samples.size() and floor_at(samples[i].x, samples[i].z) < 0.0
		if inside and start < 0:
			start = i
		elif not inside and start >= 0:
			var ramp := minf(C.BASIN_RAMP, (i - start) * .5)  # length of each slope, in samples
			for k in range(start, i):
				var s := samples[k]
				var share := smoothstep(0.0, ramp, float(mini(k - start, i - 1 - k)))
				var bottom: float = C.BASIN_ROAD - basin_depth + (width * .5 + C.OFFROAD_MARGIN) * absf(s.slope)
				s.sink = (s.y - bottom) * share
				s.y -= s.sink
			start = -1


## The furthest main-road sample past a junction (step -1 before the start of branch b, 1 beyond its end) whose
## run-off still overlaps the branch. In a bend the main road's inside edge fans back across the shortcut, so
## those rows must share its plane too, or the run-off cuts through the tarmac.
func _reach(b: Dictionary, from: int, step: int) -> int:
	var wall := width * .5 + C.OFFROAD_MARGIN
	var furthest := from
	for k in range(1, C.LOCATE_WINDOW):
		var i := from + k * step
		if i < 0 or i >= samples.size():
			break
		for x in range(-4, 5):
			var p := point(samples[i], wall * x / 4.0)
			if b.samples.any(func(r): return Vector2(r.x - p.x, r.z - p.z).length() < b.width * .5):
				furthest = i
				break
	return furthest


func _fit_sky(b: Dictionary) -> void:
	for r in b.samples:
		var loc := _nearest_main(r.x,r.z,r.main)
		var m := samples[loc[0]]
		var along: float = (r.x-m.x)*m.tx + (r.z-m.z)*m.tz
		r.slope = m.slope
		# Over a basin the upper deck stays level: it is measured from where the road would run without the dive.
		r.y = m.y + along*m.grade - loc[1]*m.slope + (b.lift + m.get("sink",0.0) if r.get("high",false) else 0.0)
	# Avoid following sharp changes in the nearest point where the upper deck cuts a corner.
	for pass_index in 4:
		var ys: Array = b.samples.map(func(r): return r.y)
		for i in range(C.SKY_PAD_SAMPLES+1, b.samples.size()-C.SKY_EXIT_SAMPLES-1):
			b.samples[i].y = (ys[i-1] + 2.0*ys[i] + ys[i+1]) * .25


func _project(s: Dictionary, origin: Vector2, base: float, slope: Vector2, weight: float) -> void:
	var height := base + (Vector2(s.x, s.z)-origin).dot(slope)
	s.y = lerpf(s.y, height, weight)
	s.slope = lerpf(s.slope, -Vector2(s.nx,s.nz).dot(slope), weight)


func _grades(rows: Array, closed: bool) -> void:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var next: Dictionary = rows[(i+1)%rows.size()] if closed else rows[mini(i+1, rows.size()-1)]
		r.grade = (next.y - r.y) / C.SAMPLE_SPACING if next.get("high",false) == r.get("high",false) else 0.0


## Open the markings and barriers where a junction meets another road. Keep the run-off surface.
## Returns { shoulder, kerb, wall, berm }: for each, one true/false per sample of the road (true = leave it out).
func _junction_cuts(road: Dictionary, roads: Array[Dictionary], side: float) -> Dictionary:
	var count: int = road.samples.size()
	var edge: float = road.width / 2.0
	var side0: float = edge + road.margin
	var out := { "shoulder": [], "kerb": [], "wall": [], "berm": [] }
	for i in count:
		var s: Dictionary = road.samples[i]
		var skip: bool = not road.skip.is_empty() and road.skip[i]
		var cut := { "shoulder": skip, "kerb": skip, "wall": skip, "berm": skip }
		if not skip and not s.get("high", false):
			for other in roads:
				if other == road:
					continue
				var reach: float = other.width / 2.0 + other.margin
				# A quick look first: is any of the other road near this sample at all?
				var close := false
				for o in other.foot:
					if absf(o.x - s.x) < side0 + reach + C.BERM_WIDTH and absf(o.z - s.z) < side0 + reach + C.BERM_WIDTH:
						close = true
						break
				if not close:
					continue
				var kerb := Vector2(s.x + s.nx * side * (edge - 0.5), s.z + s.nz * side * (edge - 0.5))
				var mid := Vector2(s.x + s.nx * side * (edge + side0) / 2.0, s.z + s.nz * side * (edge + side0) / 2.0)
				var wall := Vector2(s.x + s.nx * side * side0, s.z + s.nz * side * side0)
				var slope: Array[Vector2] = []  # points down the berm, from the barrier to its foot
				for k in 5:
					slope.append(wall + Vector2(s.nx, s.nz) * side * C.BERM_WIDTH * k / 4.0)
				for o in other.foot:
					var at := Vector2(o.x, o.z)
					if at.distance_to(kerb) < other.width / 2.0 + 2.0:
						cut.kerb = true
					if at.distance_to(wall) < reach - 0.3:
						cut.wall = true
					if at.distance_to(kerb) < other.width / 2.0 + 0.5 or at.distance_to(mid) < other.width / 2.0 + 0.5 or at.distance_to(wall) < other.width / 2.0 + 0.5:
						cut.shoulder = true
					if not cut.berm and slope.any(func(p): return at.distance_to(p) < reach + 1.0):
						cut.berm = true
		for key in out:
			out[key].append(cut[key])
	if road.lift > 0.0:
		return out
	# A strip spans two rows. Clear the entire strip if either end is in the fork.
	var inside: Array = out.kerb.duplicate()
	var under: Array = out.berm.duplicate()  # rows whose slope would run into another road
	for i in range(count - 1 if road.open else count):
		if under[(i + 1) % count]:
			out.berm[i] = true
		if inside[(i + 1) % count]:
			out.kerb[i] = true
			out.shoulder[i] = true
	return out
