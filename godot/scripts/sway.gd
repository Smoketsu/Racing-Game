extends Node3D
## Gives a piece of scenery some life: attach this script to it and set any of the three motions.

## It floats up and down by this many metres.
@export var bob := 0.0
## It turns steadily at this rate (rad/s).
@export var spin := 0.0
## It rocks from side to side by this many radians.
@export var sway := 0.0

var _base: Vector3  ## where it was placed
var _turn: Vector3  ## how it was turned
var _phase := randf() * 10.0  ## so pieces do not all move together


func _ready() -> void:
	_base = position
	_turn = rotation


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0 + _phase
	position.y = _base.y + sin(t * 1.6) * bob
	rotation.y = _turn.y + t * spin
	rotation.z = _turn.z + sin(t * 1.3) * sway
