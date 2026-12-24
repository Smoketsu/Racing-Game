extends Control
## Driving cues. Never intercept steering or the action button.
const C = preload("res://scripts/config.gd")
const Passing = preload("res://scripts/passing.gd")
const MINT := Color("68ffe1")
const GOLD := Color("ffcc60")
const INK := Color("211c35ef")
var caption := ""
var fill := 0.0
var wind := false
var cue_active := false
var tyre := Vector2.ZERO


func update_guide(k, race, button: Control, touch: bool) -> void:
	caption = ""
	wind = false
	cue_active = false
	tyre = Vector2.ZERO
	if k.finish_time < 0 and k.passing and not k.ramped:
		if race.rolling and race.countdown > 0.0:
			caption = "Rolling start   /   Stay behind the leader"
			fill = 0.0
		elif k.passing.window > 0:
			caption = "STEER OUT TO PASS"
			wind = true
			cue_active = true
			fill = k.passing.window / Passing.WINDOW
		elif k.draft > 0 and (race.rolling or k.draft > .38):
			caption = "Hold the line" if k.passing.instant else "Get ready to pass"
			fill = k.draft / C.DRAFT_SECONDS
	elif k.landing_drifts and k.finish_time < 0 and k.ramped and k.trick != 0:
		var remaining: float = k.air_remaining()
		if k.landing_side != 0:
			caption = "HOLD   /   " + ("LEFT" if k.landing_side < 0 else "RIGHT")
			fill = 1.0
			cue_active = true
		elif k.landing_ready() and not k._drift_down:
			var direction: String = k.track.launch_turn if k.branch==0 and k.track.toaster>=0 else "TURN"
			caption = direction + (" + HOLD DRIFT" if touch else " + HOLD SPACE")
			fill = 1.0
			cue_active = true
			if touch:
				tyre = button.get_global_rect().get_center()
		elif k.vy < 0 and remaining < .8:
			caption = "Get ready to drift" + (" " + k.track.launch_turn.to_lower() if k.branch==0 and k.track.toaster>=0 else "")
			if k._drift_down:
				caption = "Release, then hold on mint"
			fill = clampf(1.0-(remaining-k.profile.get("landing_window",C.LANDING_WINDOW))/.6,0,1)
	visible = not caption.is_empty()
	if visible:
		queue_redraw()


func _draw() -> void:
	var mid := size.x*.5
	var tint := MINT if cue_active else GOLD
	var frame := Rect2(mid-262,85,524,58)
	draw_rect(frame, INK)
	draw_string(ThemeDB.fallback_font,frame.position+Vector2(0,34),caption,HORIZONTAL_ALIGNMENT_CENTER,524,24,tint)
	draw_rect(Rect2(mid-244,130,488,6),Color("59506e"))
	draw_rect(Rect2(mid-244,130,488*fill,6),tint)
	if wind:
		for side in [-1,1]:
			var start := Vector2(mid + side*118,size.y*.52)
			var end := start + Vector2(side*(110+65*(1.0-fill)),size.y*.29)
			draw_colored_polygon(PackedVector2Array([start,end+Vector2(-side*13,0),end]),Color("8affe5bc"))
			var tip := start + Vector2(side*74,0)
			draw_polyline(PackedVector2Array([tip+Vector2(-side*23,-21),tip,tip+Vector2(-side*23,21)]),MINT,9,true)
	if tyre != Vector2.ZERO:
		draw_arc(tyre,80,0,TAU,52,MINT,9,true)
		for side in [-1,1]:
			for i in 4:
				var at := tyre + Vector2(9*side,22+7*i)
				draw_line(at,at+Vector2(side*10,3),INK,4,true)
