extends Control
## Compact speed and timing display. The progress bar follows the active manoeuvre.
const C = preload("res://scripts/config.gd")
const INK := Color("211c35ed")
const ICE := Color("68ffe1")
const SUN := Color("ffbe45")
var speed := 0
var message := ""
var tint := SUN
var amount := 0.0
var _notice := ""
var _time := 0.0
var _grip := 0.0


func flash(words: String) -> void:
	_notice = words
	_time = 1.0


func reset() -> void:
	_time = 0.0
	visible = false


func update_drive(k, dt: float, touch: bool) -> void:
	visible = true
	_time = maxf(0.0, _time-dt)
	speed = roundi(absf(k.speed)*3.6)
	amount = k.speed / C.MAX_SPEED
	tint = SUN
	message = ""
	_grip = 0.0
	if k.trick != 0 and k.trick_time < C.TRICK_SECONDS:
		amount = k.trick_time / C.TRICK_SECONDS
		tint = ICE
		message = "BACKFLIP" if k.trick==3 else ("FLIP" if k.trick==2 else ("SPIN R" if k.trick>0 else "SPIN L"))
	elif k.can_trick():
		message = "TAP TRICK" if touch else "TAP SPACE"
		tint = ICE
		amount = 1.0
	elif k.ramped and (k.vy < 0.0 or k.trick != 0):
		var width: float = k.track.branches[k.branch].width if k.branch >= 0 else k.track.width
		var outside := absf(k.lateral) > width*.5
		message = ("RIGHT >" if k.lateral>0 else "< LEFT") if outside else "LANDING"
		tint = SUN if outside else ICE
		amount = 1.0-clampf(k.y/12.0,0.0,1.0)
	elif k.drift_dir != 0:
		var level: int = k.charge_level(k.drift_time)
		message = ["DRIFT", "BOOST I", "BOOST II", "BOOST III"][level]
		amount = k.drift_time / C.DRIFT_CHARGE_TIMES[-1]
		tint = C.SPARK_COLORS[level]
		if level > 0 and k.precision_exits:
			_grip = k.exit_preview
			if _grip > 0.0:
				message = ["", "GRIP I", "GRIP II", "GRIP III"][level]
	elif k.draft > .035:
		message = "DRAFT"
		tint = ICE
		amount = k.draft / C.DRAFT_SECONDS
	elif _time > 0.0:
		message = _notice
		tint = ICE
		amount = _time
	elif k.boost_time > 0.0:
		message = "BOOST"
		amount = k.boost_time
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := 146.0 if message.is_empty() else 288.0
	draw_colored_polygon(PackedVector2Array([Vector2(0,0), Vector2(w,0), Vector2(w-13,53), Vector2(0,53)]), INK)
	draw_string(font, Vector2(7,32), str(speed), HORIZONTAL_ALIGNMENT_RIGHT, 62, 30, Color.WHITE)
	draw_string(font, Vector2(76,30), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("ffdca4"))
	if message != "":
		draw_string(font, Vector2(139,30), message, HORIZONTAL_ALIGNMENT_CENTER, 132, 19, tint)
	var span := w-28.0
	draw_rect(Rect2(9,40,span,6), Color("544c69"))
	draw_rect(Rect2(9,40,span*clampf(amount,0,1),6), tint)
	if message == "DRIFT" or message.begins_with("BOOST ") or message.begins_with("GRIP "):
		for t in C.DRIFT_CHARGE_TIMES:
			draw_rect(Rect2(7+span*t/C.DRIFT_CHARGE_TIMES[-1],38,3,10), Color.WHITE)
		if _grip > 0.0:
			# The mint tick moves inwards by the fraction of boost being traded.
			var end := span * clampf(amount, 0, 1)
			var cost := end * _grip * C.EXIT_COST
			draw_rect(Rect2(9+end-cost,40,cost,6), ICE)
