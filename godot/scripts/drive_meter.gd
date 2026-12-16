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
var _chain
var _chain_text := ""


func flash(words: String) -> void:
	_notice = words
	_time = 1.0


func reset() -> void:
	_time = 0.0
	_chain = null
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
	_chain = k.chain if k.chain and k.chain.count > 0 else null
	if _chain:
		_chain_text = "GET BOOST"
		if _chain.count > 0:
			if k.drift_dir != 0 and k.charge_level(k.drift_time)>0 and _chain.count<3:
				_chain_text = "RELEASE"
			elif _chain.carrying and _chain.grip < .35:
				_chain_text = "EASE TURN"
			elif _chain.carrying:
				_chain_text = "COAST"
			elif _chain.count == 3:
				_chain_text = "MAX CHAIN"
			else:
				_chain_text = "LINK NEXT"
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

	if _chain:
		# A second row keeps the countdown separate from drift charge.
		var colour: Color = [Color("b5b3c5"),ICE,SUN,Color("dfadff")][_chain.count]
		draw_colored_polygon(PackedVector2Array([Vector2(0,59),Vector2(288,59),Vector2(275,116),Vector2(0,116)]),INK)
		for i in 3:
			var x := 11.0+42.0*i
			var filled: bool = i < _chain.count
			draw_colored_polygon(PackedVector2Array([Vector2(x+7,66),Vector2(x+42,66),Vector2(x+35,94),Vector2(x,94)]),colour if filled else Color("534d70"))
			draw_string(font,Vector2(x+13,87),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,16,20,INK if filled else Color.WHITE)
		draw_string(font,Vector2(142,87),_chain_text,HORIZONTAL_ALIGNMENT_CENTER,128,19,colour)
		draw_rect(Rect2(9,102,258,6),Color("544c69"))
		draw_rect(Rect2(9,102,258*_chain.left/(_chain.window+_chain.grace),6),colour)
