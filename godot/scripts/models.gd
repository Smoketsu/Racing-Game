extends RefCounted
## Loads the game's 3D models (res://models/<id>.glb) and fits them to a size.

const C = preload("res://scripts/config.gd")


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
	if node is MeshInstance3D:
		var b: AABB = xf * node.get_aabb()
		found[0] = b if found[0] == null else found[0].merge(b)
	for child in node.get_children():
		_bounds(child, xf, found)
