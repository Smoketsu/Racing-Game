@tool
extends RefCounted
## Course markings share one surface. Moving lights are independent of collision.
const C = preload("res://scripts/config.gd")
const Models = preload("res://scripts/models.gd")
const INK := Color("242139")
const MILK := Color("fff1d8")


# Distances along the main edge are in the same UV space as the main deck.
# Only the contiguous interval around this shortcut can form its junctions.
static func _footprint(track, b: Dictionary) -> PackedVector2Array:
	var outline := PackedVector2Array()
	var first := maxi(0, b.from - C.LOCATE_WINDOW)
	var last := mini(track.samples.size()-1, b.to + C.LOCATE_WINDOW)
	for side in [-1, 1]:
		for j in range(first, last+1):
			var i := j if side < 0 else first+last-j
			var p: Vector3 = track.point(track.samples[i], side * track.width * .5)
			outline.append(Vector2(p.x, p.z))
	return outline


static func _shade(track, road: Dictionary, j: int) -> float:
	var n: int = road.samples.size()
	var shade := 0.0
	if not road.open:
		for t in track.tunnels:
			var distance := posmod(j - t.index + 4, n) - 4
			shade = maxf(shade, clampf(minf(distance + 4, t.length + 4 - distance) * .25, 0.0, 1.0))
	elif road.lift == 0.0:
		var span := 5 if is_same(road.samples,track.branches[0].samples) else 13
		shade = clampf((span+3-absf(j-n/2))*.33,0.0,1.0)
	return shade


# Fade the two sides independently. The outside kerb stays legible at a fork.
static func _trim(road: Dictionary, j: int) -> Color:
	if road.lift > 0.0:
		return Color.WHITE
	var mask := Color.WHITE
	for side in [-1.0, 1.0]:
		var cuts: Array = road.cuts[side].kerb
		var amount := 1.0
		for offset in range(-3, 3):
			var i := j + offset
			if road.open and (i < 0 or i >= cuts.size()):
				continue
			if cuts[posmod(i, cuts.size())]:
				amount = minf(amount, clampf((absf(offset+.5)-.5)*.5, 0.0, 1.0))
		if side < 0:
			mask.r = amount
		else:
			mask.g = amount
	return mask


# Project each new boundary vertex onto a main-road edge segment, not the
# nearest centre sample. This preserves tile phase even at a diagonal cut.
static func _project_join(track, main: Dictionary, vertex: Vector3, hint: int) -> Dictionary:
	var p := Vector2(vertex.x, vertex.z)
	var loc: Array = track._nearest_main(p.x, p.y, hint)
	var side := signf(loc[1])
	var half: float = main.width * .5
	var best := INF
	var station := 0.0
	var edge := Vector3.ZERO
	for i in range(maxi(0, loc[0]-4), mini(main.samples.size()-1, loc[0]+4)):
		var a: Vector3 = track.point(main.samples[i], side*half)
		var b: Vector3 = track.point(main.samples[i+1], side*half)
		var start := Vector2(a.x, a.z)
		var line := Vector2(b.x, b.z) - start
		var f := clampf((p-start).dot(line)/maxf(.00001, line.length_squared()), 0.0, 1.0)
		var distance := p.distance_to(start+line*f)
		if distance < best:
			best = distance
			station = i + f
			edge = a.lerp(b, f)
	# Weld even when the last corner of the shortcut touches a changing bank.
	if best < .001:
		vertex = edge + Vector3.UP * .02
		best = 0.0
	var row := floori(station)
	var shadow := lerpf(_shade(track, main, row), _shade(track, main, row+1), station-row)
	return { "vertex": vertex, "uv": Color(side*(half+best), station*C.SAMPLE_SPACING, shadow, half) }


# The main road owns the intersection. Cut only the ground shortcut's top
# triangles, keeping all shoulders, collision and elevated decks independent.
static func _cut_triangle(paint: SurfaceTool, track, main: Dictionary, road: Dictionary,
		outline: PackedVector2Array, trims: Array[Color], i: int, corners: Array) -> void:
	var triangle := PackedVector2Array()
	var flat := PackedVector3Array()
	var heights := Vector3.ZERO
	var sides := Vector3.ZERO
	var steps := Vector3.ZERO
	var half: float = road.width * .5
	for k in 3:
		sides[k] = 1.0 if corners[k] % 2 else -1.0
		var step: int = corners[k] >> 1
		steps[k] = step
		var p: Vector3 = track.point(road.samples[i+step], sides[k]*half, .02)
		triangle.append(Vector2(p.x, p.z))
		flat.append(Vector3(p.x, 0, p.z))
		heights[k] = p.y
	for polygon in Geometry2D.clip_polygons(triangle, outline):
		for index in Geometry2D.triangulate_polygon(polygon):
			var q := Vector3(polygon[index].x, 0, polygon[index].y)
			var weights := Geometry3D.get_triangle_barycentric_coords(q, flat[0], flat[1], flat[2])
			q.y = weights.dot(heights)
			var join := _project_join(track, main, q, road.samples[i].main)
			var f := weights.dot(steps)
			var shade := lerpf(_shade(track,road,i), _shade(track,road,i+1), f)
			paint.set_custom(0, join.uv)
			paint.set_uv(Vector2(weights.dot(sides), (i+f)*C.SAMPLE_SPACING))
			paint.set_uv2(Vector2(half, shade))
			paint.set_color(trims[i].lerp(trims[i+1], f))
			paint.add_vertex(join.vertex)


static func pavement(track, roads: Array) -> ArrayMesh:
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	paint.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for road in roads:
		var half: float = road.width * 0.5
		var n: int = road.samples.size()
		var ground: bool = road.open and road.lift == 0.0
		var outline := _footprint(track, road.branch) if ground else PackedVector2Array()
		var trims: Array[Color] = []
		for j in n:
			trims.append(_trim(road, j))
		paint.set_custom(0, Color(0,0,0,0))
		for i in range(n - 1 if road.open else n):
			if not road.skip.is_empty() and road.skip[i]:
				continue
			if ground:
				for corners in [[0,1,2],[1,3,2]]:
					_cut_triangle(paint, track, roads[0], road, outline, trims, i, corners)
				continue
			for k in [0, 1, 2, 1, 3, 2]:
				var j: int = i + (k >> 1)
				var side := 1.0 if k % 2 else -1.0
				paint.set_uv(Vector2(side, j * C.SAMPLE_SPACING))
				paint.set_uv2(Vector2(half, _shade(track, road, j)))
				paint.set_color(trims[j % n])
				paint.add_vertex(track.point(road.samples[j % n], side * half, .034 if road.open else .02))
	return paint.commit()


static func deck(track, roads: Array, parent: Node3D) -> void:
	var look := ShaderMaterial.new()
	look.shader = preload("res://scripts/tarmac.gdshader")
	var rooms := ["kitchen","living","bath","bedroom","cafe","backyard","attic","laundry","petstore","vet","salon","alley"]
	look.set_shader_parameter("room", rooms.find(track.room_id))
	look.set_shader_parameter("paint", track.road_color)
	look.set_shader_parameter("accent", track.accent_color)
	look.set_shader_parameter("lamps", track.lamp_color)
	var asphalt := MeshInstance3D.new()
	asphalt.name = "Asphalt"
	asphalt.mesh = pavement(track, roads)
	asphalt.material_override = look
	parent.add_child(asphalt)


static func strip(track, parent: Node3D, rows: Array, start: int, span: int, half: float, color: Color) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var extent := half if rows.size() != track.samples.size() else maxf(half, float(track.width) / 2.0)
	for i in span:
		for k in [0, 1, 2, 1, 3, 2]:
			var j: int = i + (k >> 1)
			var x := extent if k % 2 else -extent
			st.set_uv(Vector2(x, float(j) / span))
			st.add_vertex(track.point(rows[(start + j) % rows.size()], x, .104))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/strip.gdshader")
	mat.set_shader_parameter("half_width", half)
	mat.set_shader_parameter("paint", color)
	var panel := MeshInstance3D.new()
	panel.mesh = st.commit()
	panel.material_override = mat
	parent.add_child(panel)
	return mat


static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	st.set_color(tint)
	for vertex in [a, b, c, b, d, c]:
		st.add_vertex(vertex)


static func board(st: SurfaceTool, pos: Vector3, axis: Vector3, w: float, h: float, tint: Color) -> void:
	var u := axis * w * .5
	var v := Vector3.UP * h * .5
	quad(st, pos-u-v, pos+u-v, pos-u+v, pos+u+v, tint)


## Bend arrows point into the corner. Long pennants mark jump approaches.
static func signs(track, st: SurfaceTool, cuts: Dictionary, side: float, wall: float) -> void:
	var rows: Array = track.samples
	for i in range(0, rows.size(), 4):
		var s: Dictionary = rows[i]
		if cuts.wall[i] or track.tunnels.any(func(t): return track.in_zone(i, t.index, t.length)):
			continue
		var f := Vector3(s.tx, 0, s.tz)
		var left := Vector3(s.nx, 0, s.nz)
		var at: Vector3 = track.point(s, side * wall, 0)
		var next: Dictionary = rows[(i+10) % rows.size()]
		var bend := left.dot(Vector3(next.tx, 0, next.tz))
		if bend * side < -.29:
			var u := (left + f * side * .43).normalized()
			var origin := at + Vector3.UP * 3.2
			board(st, origin, u, 5.8, 4.0, INK)
			var arrow := origin - f * .072
			for end in [-1,1]:
				var tip := arrow - u * side * 1.53
				var wing: Vector3 = arrow + u * side * .42 + Vector3.UP * end * 1.46
				var thick := u * side * 1.19
				quad(st, tip, tip + thick, wing, wing + thick, track.lamp_color)
		elif i % 16 == 0 or track.jumps.any(func(j): return posmod(j-i,rows.size()) < 16):
			var u := (left + f * side * .45).normalized() * side
			board(st, at + Vector3.UP * 5.5, u, .32, 11, INK)
			var mast := at + Vector3.UP * 11
			quad(st, mast, mast+u*3, mast-Vector3.UP*7, mast+u*3-Vector3.UP*5, track.accent_color)
			board(st, mast+u*1.5-Vector3.UP*.74-f*.05, u, 3, .59, MILK)


static func gate(track, st: SurfaceTool, s: Dictionary, wall: float) -> void:
	var left := Vector3(s.nx, 0, s.nz)
	var f := Vector3(s.tx, 0, s.tz)
	var center: Vector3 = track.point(s, 0.0, C.GANTRY_HEIGHT)
	for side in [-1,1]:
		for col in 4:
			for row in 3:
				var p: Vector3 = center + left * side * (wall-1.95-col*1.9) + Vector3.UP*(row-1)*1.9
				board(st, p - f*.72, left, 1.91, 1.91, INK if (col+row)%2 else MILK)
		for y in [-1,1]:
			board(st, center+Vector3.UP*y*(wall+2)*.125-f*.74, left, 2*wall+4, .65, track.accent_color)
		# The silhouette has two triangular ears.
		var ear: Vector3 = center + left * side * 14
		for size in [6.0, 4.1]:
			var top: Vector3 = ear + left * side * 3 + Vector3.UP * (3+size) - f * (0.1 if size < 6 else 0.0)
			quad(st, ear-left*size, ear+left*size, top, top, INK if size > 5 else track.accent_color)
		for i in 5:
			var bulb: Vector3 = center + left * side * (3+i*3.8) - Vector3.UP * 4.87
			board(st, bulb, left, 2.7, 1.65, INK)
			board(st, bulb-f*.1, left, 2.18, .85, track.lamp_color)


## The two lines of inset lights frame the ring and mark the landing direction.
static func runway(track, st: SurfaceTool, start: int, half: float) -> void:
	var rows: Array = track.samples
	for i in C.RUNWAY_SAMPLES:
		var a: Dictionary = rows[(start + i) % rows.size()]
		var b: Dictionary = rows[(start + i + 1) % rows.size()]
		for side in [-1,1]:
			var x: float = side * (half - 2.7)
			var outer: float = x + side * .65
			quad(st, track.point(a,x,.067), track.point(a,outer,.067),
				track.point(b,x,.067), track.point(b,outer,.067), MILK if i%2 else track.gap_color)
			if i % 3 == 0:
				var u: float = x - side * 1.2
				var v: float = u - side * 2.2
				quad(st, track.point(a,u,.08), track.point(a,u+side*.8,.08),
					track.point(b,v,.08), track.point(b,v+side*.8,.08), Color("64f9d1"))


## Fitted room props sit outside the guard rails, on plinths up to the road grade.
static func dress(track, parent: Node3D, roads: Array) -> void:
	if track.shelf_props.is_empty():
		return
	var n: int = track.samples.size()
	var wall: float = track.width * .5 + C.OFFROAD_MARGIN
	var slots: Array[Vector3] = []
	for i in range(9,n,22):
		if track.tunnels.any(func(g): return i >= g.index-12 and i <= g.index+g.length+9):
			continue
		if track.branches.any(func(b): return i >= b.from-12 and i <= b.from+8):
			continue
		var s: Dictionary = track.samples[i]
		var side := 1.0 if i % 44 == 9 else -1.0
		var p: Vector3 = track.point(s, side*(wall+18))
		if roads.any(func(r): return r.samples.any(func(o):
			return absf(o.x-p.x)<52 and absf(o.z-p.z)<52 and Vector2(o.x-p.x,o.z-p.z).length() < r.width*.5+r.margin+16)):
			continue
		if slots.any(func(o): return o.distance_to(p) < 39.0):
			continue
		slots.append(p)
		var id: String = track.shelf_props[(i/22)%track.shelf_props.size()]
		var size := 21.0 if i % 3 else 28.0
		var prop := Models.fitted("prop-"+id, size)
		prop.position = p
		prop.rotation.y = atan2(-s.nx*side, -s.nz*side)
		parent.add_child(prop)
		var stand := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.radial_segments = 12
		shape.top_radius = size*.58
		shape.bottom_radius = size*.64
		shape.height = maxf(.25,p.y+.2)
		var glaze := StandardMaterial3D.new()
		glaze.albedo_color = track.shoulder_color.darkened(.23)
		shape.material = glaze
		stand.mesh = shape
		stand.position = p-Vector3.UP*shape.height*.5
		parent.add_child(stand)

## Low striped fins that rise along both sides of a spring pad, so it reads as a ramp from a distance.
static func kicker(track, st: SurfaceTool, pad: Dictionary) -> void:
	for i in C.SPRING_SAMPLES:
		var a: Dictionary = track.samples[(pad.index+i) % track.samples.size()]
		var b: Dictionary = track.samples[(pad.index+i+1) % track.samples.size()]
		var low := .15+.8*float(i)/C.SPRING_SAMPLES  # fin height at this end of the segment (m)
		var high := .15+.8*float(i+1)/C.SPRING_SAMPLES  # and at the other
		for side in [-1,1]:
			var x: float = pad.offset+side*C.TOAST_HALF
			var top: float = x+side*1.1
			var tint: Color = MILK if i%2 else Color("ff5232")
			quad(st,track.point(a,x,.11),track.point(b,x,.11),track.point(a,top,low),track.point(b,top,high),tint)
			quad(st,track.point(a,top,low),track.point(b,top,high),track.point(a,top+side*.3,.0),track.point(b,top+side*.3,.0),INK)


const FANS := [Color("ff9d3b"),Color("fff1d8"),Color("4b4560"),Color("b9bccb"),Color("c77b46"),Color("ffb3c7")]  ## coats in the crowd

## Cheering cats behind the barriers at the start and beside both landings. One draw call for all of them.
static func crowd(track, parent: Node3D) -> void:
	var n: int = track.samples.size()
	var spots: Array[Transform3D] = []  # where each cat stands, facing the road
	var stretches := [[n-12,20]]  # [first sample, number of samples] of each stand
	for j in track.jumps:
		stretches.append([j+C.RAMP_SAMPLES+3,14])
	for stretch in stretches:
		for i in stretch[1]:
			var s: Dictionary = track.samples[(stretch[0]+i)%n]
			for side in [-1.0,1.0]:
				for row in 2:
					# Nobody stands where a shortcut or skyway runs.
					var p: Vector3 = track.point(s, side*(track.width*.5+C.OFFROAD_MARGIN+1.6+row*1.9), .4+row*1.5)
					if track.branches.any(func(b): return b.samples.any(func(r): return Vector2(r.x-p.x,r.z-p.z).length() < b.width*.5+b.margin+2.0)):
						continue
					p += Vector3(s.tx,0,s.tz)*(row*1.9-.6)
					var size := .85+.3*absf(sin(i*7.3+row*2.1+side))
					spots.append(Transform3D(Basis(Vector3.UP,atan2(-side*s.nx,-side*s.nz)).scaled(Vector3.ONE*size),p))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color.WHITE
	var ink := Color(.08,.06,.12)
	# Body and head are tapered boxes; both ears, the eyes and two raised paws sit on them.
	_block(st,Vector3(0,1.0,0),Vector3(1.5,2.0,1.1),.72,white)
	_block(st,Vector3(0,2.65,.05),Vector3(1.55,1.25,1.25),.86,white)
	for x in [-1,1]:
		quad(st,Vector3(x*.16,3.2,.1),Vector3(x*.74,3.2,.1),Vector3(x*.6,3.95,.1),Vector3(x*.6,3.95,.1),white)
		quad(st,Vector3(x*.2,2.62,.69),Vector3(x*.46,2.62,.69),Vector3(x*.2,2.95,.67),Vector3(x*.46,2.95,.67),ink)
		_block(st,Vector3(x*.98,2.3,.1),Vector3(.4,1.5,.4),1.0,white)
	var fans := MultiMesh.new()
	fans.transform_format = MultiMesh.TRANSFORM_3D
	fans.use_colors = true
	fans.mesh = st.commit()
	fans.instance_count = spots.size()
	for i in spots.size():
		fans.set_instance_transform(i,spots[i])
		fans.set_instance_color(i,FANS[(i*7+i/5)%FANS.size()])
	var look := ShaderMaterial.new()
	look.shader = preload("res://scripts/crowd.gdshader")
	var node := MultiMeshInstance3D.new()
	node.name = "Crowd"
	node.multimesh = fans
	node.material_override = look
	parent.add_child(node)


## A box whose top is `taper` times the size of its base.
static func _block(st: SurfaceTool, at: Vector3, size: Vector3, taper: float, tint: Color) -> void:
	var h := size*.5
	var ring := [Vector2(-1,1),Vector2(1,1),Vector2(1,-1),Vector2(-1,-1)]  # corners, seen from above
	for i in 4:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i+1)%4]
		var shade := tint.darkened([0.0,.16,.3,.16][i])
		shade.a = tint.a
		quad(st,at+Vector3(a.x*h.x,-h.y,a.y*h.z),at+Vector3(b.x*h.x,-h.y,b.y*h.z),
			at+Vector3(a.x*h.x*taper,h.y,a.y*h.z*taper),at+Vector3(b.x*h.x*taper,h.y,b.y*h.z*taper),shade)
	quad(st,at+Vector3(-h.x,h.y,h.z)*Vector3(taper,1,taper),at+Vector3(h.x,h.y,h.z)*Vector3(taper,1,taper),
		at+Vector3(-h.x,h.y,-h.z)*Vector3(taper,1,taper),at+Vector3(h.x,h.y,-h.z)*Vector3(taper,1,taper),tint)


## Close the ends of each overhead bridge and line its fascia with pink running lights.
static func flyover(track, st: SurfaceTool, b: Dictionary, near: float, far: float) -> void:
	var first := C.SKY_PAD_SAMPLES + C.SKY_GAP_SAMPLES
	var last: int = b.samples.size() - C.SKY_EXIT_SAMPLES - 1
	var pink := Color("ff479f")
	for i in [first, last]:
		var s: Dictionary = b.samples[i]
		for band in [[.03,-.45,pink],[-.45,-1.65,INK],[-1.65,-2.0,MILK]]:
			quad(st, track.point(s,near,band[0]),track.point(s,far,band[0]),
				track.point(s,near,band[1]),track.point(s,far,band[1]),band[2])
	for x in [near,far]:
		var offset: float = x + signf(x)*.04
		for i in range(first,last):
			var a: Dictionary = b.samples[i]
			var d: Dictionary = b.samples[i+1]
			quad(st, track.point(a,offset,-.24), track.point(a,offset,-.69),
				track.point(d,offset,-.24), track.point(d,offset,-.69), MILK if i%5 == 0 else pink)

	# Portal beams support the elevated deck from *outside* the lower road.
	# Their slope follows the lower bank, leaving room for the chase camera.
	var reach: float = track.width*.5 + C.OFFROAD_MARGIN + 2.2
	for i in range(first+2, last, 14):
		var upper: Dictionary = b.samples[i]
		var loc: Array = track._nearest_main(upper.x, upper.z, upper.main)
		var lower: Dictionary = track.samples[loc[0]]
		var height: float = upper.y - 2.0 - lower.y + loc[1]*lower.slope
		if height < 8.3 or absf(loc[1]) > reach-2.0:
			continue
		var forward := Vector3(lower.tx, 0, lower.tz)
		var left := Vector3(lower.nx, 0, lower.nz)
		var a: Vector3 = track.point(lower, -reach, height)
		var d: Vector3 = track.point(lower, reach, height)
		_beam(st, a, d, forward, 2.6, 1.12, INK)
		_beam(st, a-Vector3.UP*.31, d-Vector3.UP*.31, forward, 2.68, .25, pink)
		for top in [a,d]:
			var post: Vector3 = top - Vector3.UP * maxf(top.y, .5)
			_beam(st, top+left*1.2, top-left*1.2, forward, 2.4, top.y-post.y, INK)
			_beam(st, top+left*1.26-Vector3.UP*2.6, top-left*1.26-Vector3.UP*2.6, forward, 2.52, .74, pink)


static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, forward: Vector3, depth: float, height: float, tint: Color) -> void:
	var offset := forward * depth * .5
	var down := Vector3.DOWN * height
	var corners := [a-offset, b-offset, b+offset, a+offset]
	for i in 4:
		var p: Vector3 = corners[i]
		var q: Vector3 = corners[(i+1)%4]
		quad(st, p, q, p+down, q+down, tint if i%2 == 0 else tint.lightened(.17))
	quad(st, a-offset+down, b-offset+down, a+offset+down, b+offset+down, tint)
	quad(st, a-offset, b-offset, a+offset, b+offset, tint)
