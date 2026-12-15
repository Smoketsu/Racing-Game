@tool
extends RefCounted
## Course markings share one surface. Moving lights are independent of collision.
const C = preload("res://scripts/config.gd")
const Models = preload("res://scripts/models.gd")
const INK := Color("242139")
const MILK := Color("fff1d8")


static func pavement(track, roads: Array) -> ArrayMesh:
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	for road in roads:
		var half: float = road.width * 0.5
		var n: int = road.samples.size()
		for i in range(n - 1 if road.open else n):
			if not road.skip.is_empty() and road.skip[i]:
				continue
			for k in [0, 1, 2, 1, 3, 2]:
				var j: int = i + (k >> 1)
				var side := 1.0 if k % 2 else -1.0
				var shade := 0.0
				if not road.open:
					for t in track.tunnels:
						var distance := posmod(j - t.index + 4, n) - 4
						shade = maxf(shade, clampf(minf(distance + 4, t.length + 4 - distance) * .25, 0.0, 1.0))
				elif track.room_id == "kitchen" and road.lift == 0.0:
					var span := 5 if is_same(road.samples,track.branches[0].samples) else 13
					shade = clampf((span+3-absf(j-n/2))*.33,0.0,1.0)
				paint.set_uv(Vector2(side, j * C.SAMPLE_SPACING))
				paint.set_uv2(Vector2(half, shade))
				paint.add_vertex(track.point(road.samples[j % n], side * half, 0.034 if road.open else 0.02))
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
