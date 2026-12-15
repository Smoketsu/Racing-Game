extends Control
## A single moving pointer. The colours match the two ways to earn a launch.
const C = preload("res://scripts/config.gd")
const GOLD := Color("ffbd48")
const MINT := Color("65ffe3")
var remaining := 0.0
var grade := -1
var touch := false


func update_start(race, mobile: bool) -> void:
	visible = race.countdown > 0 or (race.time < .9 and race.start_grade > 0)
	if not visible:
		return
	if race.start_grade < 0 or grade < 0:
		remaining = race.countdown
	grade = race.start_grade
	touch = mobile
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var key := "LAUNCH" if touch else "SPACE"
	var words := "Tap %s on 1" % key
	var tint := Color.WHITE
	if grade >= 0:
		words = ["EARLY  /  NORMAL START", "GOOD START", "PERFECT START"][grade]
		tint = [Color("ff9881"), MINT, GOLD][grade]
	elif remaining <= C.START_WINDOW:
		words = "TAP %s" % key
		tint = GOLD if remaining <= C.PERFECT_WINDOW else MINT
	var w := size.x
	draw_colored_polygon(PackedVector2Array([Vector2(0,0),Vector2(w,0),Vector2(w-17,68),Vector2(17,68)]),Color("211c35f5"))
	draw_string(font,Vector2(0,32),words,HORIZONTAL_ALIGNMENT_CENTER,w,25,tint)
	var span := w-60.0
	draw_rect(Rect2(30,45,span,9),Color("61566d"))
	for band in [[C.START_WINDOW,MINT],[C.PERFECT_WINDOW,GOLD]]:
		var length: float = span * band[0]/C.COUNTDOWN_TIME
		draw_rect(Rect2(30+span-length,45,length,9),band[1])
	var x := 30+span*(1-clampf(remaining/C.COUNTDOWN_TIME,0,1))
	draw_rect(Rect2(x-3,39,6,21),Color.WHITE)
