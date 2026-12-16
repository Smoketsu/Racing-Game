extends RefCounted
## One Kitchen grid, three karts. All times live only in this session.
const C = preload("res://scripts/config.gd")
const Kart = preload("res://scripts/kart.gd")
const OPTIONS := {
	"can": ["Drift specialist", "Hold a long drift", "8ce0ff"],
	"scratcher": ["Acrobat", "Land tricks for extra boost", "ffbc74"],
	"litter": ["Boost specialist", "Link boosts back to back", "d3b6ff"]
}
const ROUTES := ["Main road", "Toast Express"]
var id := ""
var best := {}
var split := ""
var _toast := false
var _labels := {}
var _portraits := {}
var _cat := ""


func begin(kart_id: String) -> void:
	id = kart_id
	split = ""
	_toast = false


## Use only the standing start, so flying laps never enter this comparison.
## Keep two records per kart and compare only against the same route.
func observe(k, time: float) -> String:
	if not split.is_empty() or id.is_empty():
		return ""
	if k.branch == 0:
		_toast = true
	if k.progress < k.track.branches[0].to + 8:
		return ""
	var route: String = ROUTES[int(_toast)]
	var record: Dictionary = best.get(route,{})
	var other := ""
	for key in record:
		if key != id and (other.is_empty() or record[key] < record[other]):
			other = key
	record[id] = minf(time,record.get(id,INF))
	best[route] = record
	split = "%s   %.2f s" % [route,time]
	if not other.is_empty():
		split += "   %+.2f vs %s" % [time-record[other],C.KART_INFO[other].name]
	return split


func build(ui, layer: CanvasLayer) -> ColorRect:
	var shade := ColorRect.new()
	shade.color = Color("161128e8")
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	shade.hide()
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",14)
	centre.add_child(column)
	var heading: Label = ui._label(44,0)
	heading.text = "Kitchen   /   Kart Lab"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var intro: Label = ui._label(24,0)
	intro.text = "Race solo from GO to where Toast Express rejoins the track."
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(intro)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	column.add_child(row)
	for key in OPTIONS:
		var spec: Array = OPTIONS[key]
		var button: Button = ui._button("", Color(spec[2]))
		button.custom_minimum_size = Vector2(338,376)
		button.pressed.connect(ui.start_race.bind(true,key))
		row.add_child(button)
		ui._lab_choices[key] = button
		var portrait := TextureRect.new()
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.size = Vector2(300,166)
		portrait.position = Vector2(19,48)
		button.add_child(portrait)
		_portraits[key] = portrait
		_labels[key] = []
		for line in [[C.KART_INFO[key].name,30,12],[spec[0],24,208],[spec[1],21,241],["",21,292],["",21,326]]:
			var label: Label = ui._label(line[1],0)
			label.text = line[0]
			label.position = Vector2(0,line[2])
			label.size.x = 338
			label.add_theme_color_override("font_color", Color("242037"))
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.add_child(label)
			if line[0] == "":
				_labels[key].append(label)
		var rule := ColorRect.new()
		rule.color = Color("29233e48")
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rule.position = Vector2(25,281)
		rule.size = Vector2(288,2)
		button.add_child(rule)
	var note: Label = ui._label(20,0)
	note.text = "Best times this session   •   Continue for three laps or swap karts anytime."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	var back: Button = ui._button("Back to menu")
	back.custom_minimum_size = Vector2(320,64)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size",24)
	back.pressed.connect(shade.hide)
	column.add_child(back)
	return shade


func refresh(cat: String) -> void:
	for key in OPTIONS:
		for i in ROUTES.size():
			var route: String = ROUTES[i]
			var seconds: float = best.get(route,{}).get(key,0.0)
			_labels[key][i].text = route+"     "+("%.2f s" % seconds if seconds>0 else "—")
		if _cat != cat:
			_portrait(_portraits[key],cat,key)
	_cat = cat


## Render a still of the selected cat in each actual kart. No per-frame
## garage rendering and no duplicate artwork to keep in sync.
func _portrait(target: TextureRect, cat: String, key: String) -> void:
	for old in target.get_children():
		old.queue_free()
	var view := SubViewport.new()
	view.size = Vector2i(450,249)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	target.add_child(view)
	var model := Kart.new()
	view.add_child(model)
	model._build(cat,key)
	model._flame.hide()
	model._shield.hide()
	model._dot.hide()
	model._smoke.emitting = false
	model._shadow.position.y = .02
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,38,0)
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.5
	view.add_child(camera)
	camera.position = Vector3(6.0,5.1,7.0)
	camera.look_at(Vector3(0,1.7,0))
	target.texture = view.get_texture()
