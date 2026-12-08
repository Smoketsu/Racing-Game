@tool
extends Marker3D
## Something on the road: a jump, a Treat Strip or a tunnel. Put these under a track's "Features"
## node and drag them along the road; each snaps to the nearest point of the track and the road rebuilds.

enum Kind {
	JUMP,  ## a ramp, then a gap in the road with a hoop over it; the road climbs to it by itself
	TREAT_STRIP,  ## a boost pad; where the marker sits across the road is where the strip is
	TUNNEL,  ## an arch over the road, `length` samples long, starting at the marker
}

@export var kind := Kind.JUMP:
	set(v): kind = v; _changed()
## Tunnels only: how long it is, in track samples (one sample is 3.8 m).
@export var length := 22:
	set(v): length = v; _changed()


func _ready() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_changed()


## Asks the track this marker belongs to for a rebuild.
func _changed() -> void:
	var node := get_parent()
	while node and not node.has_method("_queue"):
		node = node.get_parent()
	if node:
		node._queue()
