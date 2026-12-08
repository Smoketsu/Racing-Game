@tool
extends Path3D
## A road that leaves a track's main loop and rejoins it further on. Put these under the track's
## "Branches" node and draw the curve from a point on the main road to a later point on it.
## Only where the curve runs matters; its height is taken from the main road at each end.

## Road width (m). Shortcuts are narrow (14); alternate routes are as wide as the main road.
@export var width := 14.0:
	set(v): width = v; _changed()
## Whether it has a Treat Strip half way along.
@export var treat_strip := false:
	set(v): treat_strip = v; _changed()
## A skyway is a second level: start the curve in the run-off beside the main road, where its spring pad
## will be. Karts are thrown up onto an elevated road and drop back onto the main road at the far end.
@export var skyway := false:
	set(v): skyway = v; _changed()


func _ready() -> void:
	if curve and not curve.changed.is_connected(_changed):
		curve.changed.connect(_changed)


## Asks the track this branch belongs to for a rebuild.
func _changed() -> void:
	var node := get_parent()
	while node and not node.has_method("_queue"):
		node = node.get_parent()
	if node:
		node._queue()
