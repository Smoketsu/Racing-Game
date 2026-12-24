@tool
extends Marker3D
## Something on the road. Put these under a track's "Features" node and drag them along the road;
## each snaps to the nearest point of the track and the road rebuilds.

enum Kind {
	JUMP,  ## a launch strip followed by a ring over a solid landing straight; the road climbs to it by itself
	TREAT_STRIP,  ## a boost pad; where the marker sits across the road is where the strip is
	TUNNEL,  ## an arch over the road, `length` samples long, starting at the marker
	TREAT_BAGS,  ## a row of four item pick-ups across the road
	MOVER,  ## a hazard object on the road: it can sit still, travel round the lap, or swing from side to side
	ZONE,  ## a hazard stretch of road, `length` samples long, that changes how karts in it drive
	SPRING,  ## a red pad that throws a kart up for a trick; where the marker sits across the road is where it is
	FINAL_STRIP,  ## a Treat Strip that only appears, for each racer, on the last lap
}

@export var kind := Kind.JUMP:
	set(v): kind = v; _changed()
## Tunnels and zones: how long it is, in track samples (one sample is 3.8 m).
@export var length := 22:
	set(v): length = v; _changed()

@export_group("Hazard (movers and zones)")
## What it does to a kart: stun (spin out), slow, startle (fright jump and slow), slip (almost no
## grip for a moment), bounce (thrown into the air), or none (zones that only change grip, speed or push).
@export_enum("stun", "slow", "startle", "slip", "bounce", "none") var effect := "stun"
## The model drawn for it: a file name in res://models without "prop-" and ".glb" (for example "vacuum").
@export var model := ""
## How big the model is drawn; for a mover, half of this plus 1 m is how close a kart must be to touch it (m).
@export var size := 5.0
@export_subgroup("Mover")
## How fast it travels round the track, in track samples per second (negative = against the traffic).
@export var along := 0.0
## A mover or Treat Strip swings this far from its marker (m), at Rate radians per second.
@export var sweep := 0.0
@export var rate := 0.0
@export_subgroup("Zone")
@export var color := Color("f8bbd0")
## A blinking zone is on for the first `on` seconds of every `period` seconds. Period 0 = always on.
@export var period := 0.0
@export var on := 0.0
## Grip and top-speed multipliers inside (below 1 = slippery, slow), and sideways shove (m/s, + is left).
@export var grip := 1.0
@export var speed := 1.0
@export var push := 0.0


func _ready() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_changed()


## Asks the track this marker belongs to for a rebuild. (Hazard settings other than Kind and Length
## are picked up at the next rebuild: nudge the marker, or reopen the scene.)
func _changed() -> void:
	var node := get_parent()
	while node and not node.has_method("_queue"):
		node = node.get_parent()
	if node:
		node._queue()
