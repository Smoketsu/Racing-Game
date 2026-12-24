extends SceneTree
## Nothing solid may stand in the space karts drive through: checks every triangle of the finished scenery,
## and every model, on every course. Name courses after "--" to check only those.
## godot --headless --path godot -s res://tests/clearance_test.gd
const Main = preload("res://scripts/main.gd")
const C = preload("res://scripts/config.gd")
const CELL := 8.0  ## size of the squares roads are looked up by (m)
const LOW := 1.0  ## paint, kerbs, pads and the bend of a twisting surface stay below this height (m)
const HIGH := 7.0  ## a kart and its camera need this much headroom (m)
const EASE := 3.0  ## bend arrows and barriers may lean this far in over the run-off (m)
const MODEL_EASE := 9.0  ## imported models may decorate the outer half of the main road's run-off (m)
const SPECKS := 5  ## fewer hits than this is a barrier's end at a junction, not an obstacle
var failed := 0
var track
var grid := {}  ## square of floor -> [[road number, sample number], ...] of the roads crossing it
var roads: Array = []  ## the track's roads, as track._roads() lists them


func _init() -> void:
	_run.call_deferred()  # models only know where they stand once the tree is running


func _run() -> void:
	var ids: PackedStringArray = OS.get_cmdline_user_args()
	for id in (ids if ids.size() else Main.track_ids()):
		track = load("res://tracks/%s.tscn" % id).instantiate()
		root.add_child(track)
		track.build()
		track._mesh()
		_index()
		var hits := {}  # "road, stretch of ten samples" -> [triangles or models found, example]
		var built: MeshInstance3D = track.get_node("_Built")
		var house: MeshInstance3D = built.get_node_or_null("House")  # the furniture, see house.gd
		if house == null:
			failed += 1
			print("FAIL %s has no furnished room" % id)
		var vertices := PackedVector3Array()
		var colours := PackedColorArray()
		for mesh in [built,house]:
			if mesh:
				var arrays: Array = mesh.mesh.surface_get_arrays(0)
				vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
				colours.append_array(arrays[Mesh.ARRAY_COLOR])
		for i in range(0,vertices.size(),3):
			var a := vertices[i]
			var b := vertices[i+1]
			var c := vertices[i+2]
			for p in [(a+b+c)/3.0,(a+b)*.5,(b+c)*.5,(a+c)*.5]:
				_note(hits,p,colours[i].to_html(false))
		# Imported models: judge them by the box around them, near the ground.
		for node in track.find_children("*","MeshInstance3D",true,false):
			if node == built or node == house or node.name == "Asphalt" or node.mesh is TorusMesh or node.mesh is PlaneMesh or _moves(node):
				continue
			var box: AABB = node.mesh.get_aabb()
			var spots: Array[Vector3] = []
			for u in [.15,.5,.85]:
				for v in [.0,.25,.5,.75,1.0]:
					for w in [.15,.5,.85]:
						spots.append(node.global_transform*(box.position+box.size*Vector3(u,v,w)))
			for p in spots:
				_note(hits,p,str(track.get_path_to(node)).left(60),EASE if str(track.get_path_to(node)).begins_with("Scenery") else MODEL_EASE)
		for key in hits:
			if hits[key][0] < SPECKS:
				continue
			failed += 1
			print("FAIL %s %s: %s" % [id,key,hits[key]])
		print("%s  %d triangles checked" % [id,vertices.size()/3])
		track.free()
	print("%d blocked stretches of road" % failed)
	quit(1 if failed else 0)


## Hazards, swaying pieces and thin strips on the tarmac are meant to be there.
func _moves(node: Node) -> bool:
	if node.material_override is ShaderMaterial:
		return true
	var up := node
	while up != track:
		if up in track.hazard_looks:
			return true
		up = up.get_parent()
	return false


func _index() -> void:
	grid.clear()
	roads = track._roads()
	for r in roads.size():
		var reach: float = roads[r].width*.5+roads[r].margin  # centre line to barrier (m)
		var span := ceili(reach/CELL)
		for i in roads[r].samples.size():
			var s: Dictionary = roads[r].samples[i]
			if not roads[r].skip.is_empty() and roads[r].skip[i]:
				continue
			var at := Vector2i(floori(s.x/CELL),floori(s.z/CELL))
			for x in range(-span,span+1):
				for z in range(-span,span+1):
					var key := at+Vector2i(x,z)
					if not grid.has(key):
						grid[key] = []
					grid[key].append([r,i])


## Records p if it is inside any road's driving space.
func _note(hits: Dictionary, p: Vector3, what: String, ease := EASE) -> void:
	var best := {}  # road number -> [nearest sample, distance squared]
	for entry in grid.get(Vector2i(floori(p.x/CELL),floori(p.z/CELL)),[]):
		var s: Dictionary = roads[entry[0]].samples[entry[1]]
		var d: float = (s.x-p.x)*(s.x-p.x)+(s.z-p.z)*(s.z-p.z)
		if not best.has(entry[0]) or d < best[entry[0]][1]:
			best[entry[0]] = [entry[1],d]
	for r in best:
		var i: int = best[r][0]
		var s: Dictionary = roads[r].samples[i]
		var side: float = (p.x-s.x)*s.nx+(p.z-s.z)*s.nz
		var along: float = (p.x-s.x)*s.tx+(p.z-s.z)*s.tz
		if absf(along) > C.SAMPLE_SPACING or absf(side) > roads[r].width*.5+roads[r].margin-ease:
			continue
		var height: float = p.y-(s.y-side*s.slope+along*s.grade)
		if height < LOW or height > HIGH:
			continue
		# The rings stand on the run-off beside each landing straight.
		if r == 0 and absf(side) > track.width*.5 and track.jumps.any(func(j): return track.in_zone(i,j,C.RAMP_SAMPLES+C.RUNWAY_SAMPLES)):
			continue
		var key := "%s %d-%d" % ["main" if r == 0 else roads[r].branch.label,i/10*10,i/10*10+9]
		if not hits.has(key):
			hits[key] = [0,"%s at %.1f m to the side, %.1f m up" % [what,side,height]]
		hits[key][0] += 1
