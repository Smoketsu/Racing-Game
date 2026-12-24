extends RefCounted
## Loads the game's 3D models (res://models/<id>.glb) and fits them to a size.

const C = preload("res://scripts/config.gd")
const DECALS = preload("res://models/decals.png")  ## the sheet of kart badges, painted by tools/racer_paint.py


## Returns the model turned to face +Z, centred, standing on the ground, and scaled so that its
## extent along axis ("x", "y", "z", or "max" for its longest side) is `target` metres.
## A missing model gives a magenta box of that size, so the gap is easy to spot.
static func fitted(id: String, target: float, axis := "max") -> Node3D:
	var holder := Node3D.new()
	var path := "res://models/%s.glb" % id
	if not ResourceLoader.exists(path):
		var stand_in := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * target
		var loud := StandardMaterial3D.new()
		loud.albedo_color = Color.MAGENTA
		box.material = loud
		stand_in.mesh = box
		stand_in.position.y = target / 2.0
		holder.add_child(stand_in)
		return holder
	var inner: Node3D = load(path).instantiate()
	var skin := "res://models/%s.png" % id.replace("cat-", "skin-")  # a cat's painted head; anything else wears the shared decals
	_toon(inner, load(skin) if id.begins_with("cat-") else DECALS)
	if not (id.begins_with("kart-") or id.begins_with("cat-")):
		inner.rotation.y = C.MODEL_YAW.get(id, C.MODEL_FACING)
	var found := [null]  # the model's bounding box once turned, filled in by _bounds
	_bounds(inner, Transform3D.IDENTITY, found)
	var box_3d: AABB = found[0] if found[0] != null else AABB(Vector3.ZERO, Vector3.ONE)
	var extent: float = maxf(box_3d.size.x, maxf(box_3d.size.y, box_3d.size.z)) if axis == "max" else box_3d.size[["x", "y", "z"].find(axis)]
	var centre := box_3d.get_center()
	inner.position = -Vector3(centre.x, box_3d.position.y, centre.z)
	holder.add_child(inner)
	holder.scale = Vector3.ONE * (target / extent)
	return holder


## Grows found[0] to cover every mesh under node, in the space of the model's root.
static func _bounds(node: Node, xf: Transform3D, found: Array) -> void:
	if node is Node3D:
		xf = xf * node.transform
	# Fit the rider to the seat independently of their tail length and pose.
	if node is MeshInstance3D and node.name != &"Tail":
		var b: AABB = xf * node.get_aabb()
		found[0] = b if found[0] == null else found[0].merge(b)
	for child in node.get_children():
		_bounds(child, xf, found)


## Gives every mesh under a node the game's cartoon look: toon shading and a dark outline.
## picture is what models painted by tools/tour_models.py wear on top of their colours.
static func _toon(node: Node, picture: Texture2D = DECALS) -> void:
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			var base = node.mesh.surface_get_material(i)
			if base is BaseMaterial3D:
				var look: BaseMaterial3D = base.duplicate()
				if node.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
					look.vertex_color_use_as_albedo = true
				look.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				look.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				if look.vertex_color_use_as_albedo:
					var painted := ShaderMaterial.new()
					painted.shader = preload("res://scripts/toy.gdshader")
					painted.set_shader_parameter("picture", picture)
					var outline := ShaderMaterial.new()
					outline.shader = preload("res://scripts/toy_rim.gdshader")
					painted.next_pass = outline
					node.lod_bias = 1.5  # racers are what players look at: keep their curves round for longer
					if node.name == &"Tail":
						node.lod_bias = 8.0  # simplified tails smear their stripes, so keep them detailed for longer
						var phase := float(node.get_parent().name.hash() % 100) * .063  # so that tails do not sway in step
						for part in [painted, outline]:
							part.set_shader_parameter("tail", true)
							part.set_shader_parameter("phase", phase)
					node.set_surface_override_material(i, painted)
				else:
					var rim := StandardMaterial3D.new()  # a slightly swollen copy drawn inside-out: shows as a dark rim round the shape
					rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					rim.albedo_color = Color("3a2a1a")
					rim.cull_mode = BaseMaterial3D.CULL_FRONT
					rim.grow = true
					rim.grow_amount = C.OUTLINE
					look.next_pass = rim
					node.set_surface_override_material(i, look)
	for child in node.get_children():
		_toon(child, picture)
