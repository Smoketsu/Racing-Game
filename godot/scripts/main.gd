extends Node3D
## The game: the menu (cat, kart and track), the race with its camera, controls and HUD, and the results.
##
## Command-line extras, after "--" (for testing):
##   --track=<id>   skip the menu and start a race on this track (a file name in res://tracks without .tscn)
##   --at=<0-1>     put the starting grid this far round the lap
##   --shot=<path>  save a screenshot to this file after a moment, then quit (the countdown is skipped)
##   --frames=<n>   take that screenshot on frame n instead of frame 60
##   --finish       end the race at once, to see the results
##   --item=<name>  the player starts holding this item (to see its picture)
##   --every=<n>    with --shot, also save a numbered screenshot every n frames on the way (a filmed lap)
##   --top=<h,x,z>  look straight down from height h above the point x,z (to check a stage's layout)
##   --cam=<x,y,z,tx,ty,tz>  fix the camera at x,y,z looking at tx,ty,tz
##   --auto         the computer drives the player's kart (for screenshots of a race under way)
##   --nettest=create|join --code=<file> --out=<file>   multiplayer self-test: create a room (writing its code to the
##                  file) or join the room in the file, race for a few seconds, write what this machine sees, and quit
##                  Add --kitchen to exercise the Kitchen bot roster instead of Laundry.
##   --server       run as the multiplayer server (use with --headless): see net.gd
##   --address=X    use the friend-room server at X, e.g. ws://192.168.1.20:8090

const C = preload("res://scripts/config.gd")
const Race = preload("res://scripts/race.gd")
const Kart = preload("res://scripts/kart.gd")
const Sound = preload("res://scripts/sound.gd")
const Net = preload("res://scripts/net.gd")
const Minimap = preload("res://scripts/minimap.gd")
const ItemIcon = preload("res://scripts/item_icon.gd")
const Portal = preload("res://scripts/portal.gd")
const UPRIGHT_FROM := 1.5  ## a touch screen at least this many times taller than wide is a phone held upright (tablets are about 1.33)
const PHONE_DETAIL := 195.0  ## on touch screens a model may lose detail smaller than 1 part in this many of the screen's short side
const RECORDS := "user://trial_records.cfg"  ## best Time Trial laps, and the best finishing place on each track
const SAVE := "user://choices.cfg"  ## where the player's menu choices are remembered
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th"]

var track  ## the track on screen (a track.gd node)
var race  ## the race being run (a race.gd node), or null in the menu
var kart  ## the player's kart in the race
var choice := { "cat": "nardy", "kart": "box", "track": "kitchen" }  ## what the player picked in the menu
var net  ## multiplayer (a net.gd node, always named "Net" so both ends agree where it is)
var _icons: Array = []  ## the held item's picture: one by the HUD text and one on the Item button
var _lines: ColorRect  ## the anime speed-line overlay
var _map  ## the minimap (a minimap.gd control), top right during a race
var _rival_card: PanelContainer
var _rival_name: Label
var _rival_style: Label
var _rival
var _route_map  ## course thumbnail in the track picker
var _route_title: Label
var _route_tip: Label
const COURSES := {
	"kitchen": ["Countertop Circuit", "Race the rivals. Watch for passes on the inside!"],
	"living": ["Sofa Slalom", "Bounce out of Sofa Fort, then hop through the Library."],
	"bath": ["Bubble Bend", "Shoot down the Drainpipe and hop past the Towel Rail."],
	"backyard": ["Sprinkler Sprint", "Fetch a boost at the Dog Door, then cut through the Greenhouse."],
	"bedroom": ["Pillow Peaks", "Cut between the bears, then race through the Toy Box."],
	"attic": ["Rafter Run", "Aim for the brass lock. Mind the ghosts in Trunk Run!"],
	"cafe": ["Espresso Esses", "Race under the espresso machine, then past the Cake Counter."],
	"vet": ["Clinic Chicane", "Take Carrier Dash, then hop through the Pharmacy."],
	"laundry": ["Spin Cycle", "Thread the washer drum and duck down Shirt Lane."],
	"petstore": ["Aquarium Dash", "Splash out of Reef Tunnel and into the Hamster Run."],
	"salon": ["Blowout Boulevard", "Pop out of Roller Set, then dash along the Polish Wall."],
	"alley": ["Midnight Alley", "Follow the EXIT sign, then hop through the Fish Market."],
}
var _status: Label  ## the multiplayer line in the menu: room code and players, or an error
var _go: Button  ## the menu's main button: Race!, Start race, or waiting for the host
var _server := C.GAME_SERVER if OS.has_feature("web") else "ws://localhost:%d" % Net.PORT  ## the game server's address; --address= changes it, empty means there is none
var _wifi := OS.has_feature("web")  ## whether this copy can make same-Wi-Fi rooms; browsers can, desktop Godot cannot
var _rooms: Control  ## the "Play with friends" part of the menu
var _rooms_head: Label  ## its heading; on a Wi-Fi host's phone, a reminder to keep the game open
var _create_wifi: Button  ## starts a room for phones on the same Wi-Fi, run by this phone
var _create: Button  ## starts a room on the game server
var _join: Button  ## opens the letter pad
var _leave: Button  ## leaves the room
var _pad: ColorRect  ## the letter pad a friend's room code is typed on; phones do not open their keyboard for a game
var _pad_code: Label  ## the letters typed so far
var _typed := ""  ## those letters
var _preview  ## the kart shown on the start line behind the menu
var _sound
var _portal := Portal.new()  ## the website hosting the game, if it is one we work with (see portal.gd)
var _next: Button  ## the results' button for the next track
var _track_buttons := {}  ## track id -> its button in the menu, which shows the best place
var _listen: Button
var _music_level: Button
var _master: Button
var _listening := false
var _cam: Camera3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _menu: Control  ## the menu panel
var _results: Control  ## the standings panel
var _standings: Label
var _hud: Label  ## lap, time and held item
var _hint: Label  ## the keys, shown on a computer until the first race is finished
var _place: Label  ## the big position readout
var _big: Label  ## countdown numbers, GO! and announcements
var _touch_ui: Control  ## the on-screen slider and buttons, shown on touch screens during a race
var _meter
var _launch_meter
var _lab_guide
var _trial_button: Button
var _trial_actions: HBoxContainer
var _again: Button  ## the results' main button: race again
var _back: Button  ## the results' other button: to the menu
var _pause_button: Button  ## opens the pause menu; shown during a race until the player finishes
var _pause_panel: ColorRect  ## the pause menu: a dimmed screen with Resume, Restart and Menu
var _pause_title: Label  ## its heading, which says whether the race has really stopped
var _pause_restart: Button  ## its Restart button, hidden in friend rooms (only the host starts races)
var _pause_quit: Button  ## its last button: back to the menu, or out of the friend room
var _turn_phone: ColorRect  ## covers the game while a phone is held upright
var _kart_header: Label
var _records := ConfigFile.new()
var _best := 0.0
var _new_best := false
var _anchor_y := 0.0
var _pull_down := false
var _previous_speed := 0.0
var _surge := 0.0
var _start_key := false
var _lean := 0.0
var _pullback := 0.0
var _groove: Panel
var _controls := {"sensitivity": 1, "left": false, "raised": false}
var _touch_options: Array[Button] = []
var _tap_pending := false
var _touch := DisplayServer.is_touchscreen_available() or OS.get_cmdline_user_args().has("--touch")
var _knob: Panel  ## the steering slider's knob
var _buttons := {}  ## touch button name ("brake", "item") -> its Panel
var _steer_touch := -1  ## index of the finger that is steering, or -1
var _steer_anchor := 0.0  ## screen x where that finger went down (px)
var _touch_steer := 0.0  ## steering from that finger, -1 to 1
var _held := {}  ## finger index -> what it is holding: "drift", "brake" or "item"
var _orbit := 0.0  ## angle of the menu camera as it circles the preview kart (rad)
var _roulette := 0.0  ## seconds left of the item name spinning after a pickup
var _shake := 0.0  ## how hard the camera is shaking (0-1); dies away
var _banner := ""  ## announcement shown in big letters, such as FINAL LAP!
var _banner_time := 0.0  ## seconds it stays up
var _was := {}  ## what was true last frame, so sounds and announcements fire once when something changes
var _shot := ""  ## where to save a screenshot, if asked on the command line
var _shot_after := 60  ## which frame it is taken on
var _frames := 0  ## frames drawn so far
var _top := PackedFloat64Array()  ## --top= was given (3 numbers: height, x, z, looking straight down) or --cam= (6 numbers: position, then target)
var _shot_every := 0  ## --every= was given: frames between numbered screenshots (0 = only the last one)
var _start_at := 0.0  ## lap fraction the grid is placed at, from the command line
var _finish_now := false  ## --finish was given
var _auto := false  ## --auto was given
var _start_item := ""  ## --item= was given
var _nettest := ""  ## "create" or "join" during the multiplayer self-test
var _nettest_files := ["", ""]  ## its code file and its output file
var _nettest_step := 0  ## how far through it this machine is


func _ready() -> void:
	add_child(_portal)
	net = Node.new()
	net.name = "Net"
	net.set_script(Net)
	net.main = self
	add_child(net)
	if OS.get_cmdline_user_args().has("--server"):
		net.main = null
		net.host()
		set_process(false)
		set_process_input(false)
		return  # the server draws nothing
	_sound = Node.new()
	_sound.set_script(Sound)
	add_child(_sound)
	_sound.site_muted = _portal.muted()
	_portal.site_muted.connect(func(on: bool) -> void: _sound.site_muted = on)
	_cam = Camera3D.new()
	_cam.far = 3000.0
	add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	add_child(sun)
	_sky = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _sky
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color.WHITE
	_env.ambient_light_energy = 0.61
	sun.light_energy = 0.77
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)

	if _portal.active:
		_wifi = false  # portals want one-tap public rooms, not room codes
	for path in [RECORDS, SAVE]:
		_portal.restore(path)
	_records.load(RECORDS)
	var newcomer := not FileAccess.file_exists(SAVE)  # nobody has played here before
	var saved := ConfigFile.new()
	if saved.load(SAVE) == OK:
		for key in choice:
			choice[key] = saved.get_value("choice", key, choice[key])
		for key in _controls:
			_controls[key] = saved.get_value("controls", key, _controls[key])
		_sound.music_level = saved.get_value("audio", "music", 0)
		_sound.muted = saved.get_value("audio", "muted", false)
	if not track_ids().has(choice.track):
		choice.track = track_ids()[0]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--address="):
			_server = arg.trim_prefix("--address=")
	_build_ui()

	var straight_in := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--track="):
			straight_in = arg.trim_prefix("--track=")
		if arg.begins_with("--at="):
			_start_at = float(arg.trim_prefix("--at="))
		if arg.begins_with("--frames="):
			_shot_after = int(arg.trim_prefix("--frames="))
		if arg.begins_with("--every="):
			_shot_every = int(arg.trim_prefix("--every="))
		if arg.begins_with("--cam="):
			_top = arg.trim_prefix("--cam=").split_floats(",")
		if arg.begins_with("--top="):
			_top = arg.trim_prefix("--top=").split_floats(",")
		if arg.begins_with("--shot="):
			_shot = arg.trim_prefix("--shot=")
		if arg == "--finish":
			_finish_now = true
		if arg == "--auto":
			_auto = true
		if arg.begins_with("--item="):
			_start_item = arg.trim_prefix("--item=")
		if arg.begins_with("--nettest="):
			_nettest = arg.trim_prefix("--nettest=")
		if arg.begins_with("--code="):
			_nettest_files[0] = arg.trim_prefix("--code=")
		if arg.begins_with("--out="):
			_nettest_files[1] = arg.trim_prefix("--out=")
	if straight_in != "":
		choice.track = straight_in
		start_race()
	elif newcomer and _portal.active:
		start_race()  # portals want new players driving at once
		_save_choices()
	else:
		show_menu()


## The ids of every track scene in res://tracks, in name order.
static func track_ids() -> Array[String]:
	var ids: Array[String] = []
	for file in DirAccess.get_files_at("res://tracks"):
		var name := file.trim_suffix(".remap")  # exported games list scenes as <name>.tscn.remap
		if name.ends_with(".tscn") and not ids.has(name.trim_suffix(".tscn")):
			ids.append(name.trim_suffix(".tscn"))
	ids.sort()
	return ids


# ---- Screens ----

## A text label with the game's dark outline.
func _label(size: int, outline: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color("3a2a1a"))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A cream panel with a dark border, the look of every menu box and touch button.
func _box(color := Color("fff4e0"), radius := 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("3a2a1a")
	style.set_border_width_all(4)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(8)
	return style


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_lines = ColorRect.new()
	_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.material = ShaderMaterial.new()
	_lines.material.shader = preload("res://scripts/speed_lines.gdshader")
	layer.add_child(_lines)
	_hud = _label(26, 8)
	_hud.position = Vector2(16, 10)
	layer.add_child(_hud)
	_place = _label(64, 14)
	_place.position = Vector2(16, 40)
	layer.add_child(_place)
	var held := Control.new()  # the held item's picture, beside the position readout
	held.set_script(ItemIcon)
	held.position = Vector2(150, 44)
	held.size = Vector2(72, 72)
	held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(held)
	_icons.append(held)
	_meter = preload("res://scripts/drive_meter.gd").new()
	_meter.position = Vector2(16, 122)
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_meter)
	_big = _label(110, 24)
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_big)
	_hint = _label(26, 8)
	_hint.text = "Arrows or A / D: steer      Space: drift and trick      E: use item"
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -56
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.hide()
	layer.add_child(_hint)
	_launch_meter = preload("res://scripts/launch_meter.gd").new()
	_launch_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_launch_meter.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_launch_meter.size = Vector2(388,68)
	_launch_meter.position = Vector2(-194,106)
	_launch_meter.hide()
	layer.add_child(_launch_meter)
	_trial_actions = HBoxContainer.new()
	_trial_actions.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_trial_actions.position = Vector2(-112,14)
	_trial_actions.add_theme_constant_override("separation",10)
	_trial_actions.hide()
	layer.add_child(_trial_actions)
	for label in ["Retry","Menu"]:
		var action := _button(label,Color("ffca62") if label=="Retry" else Color("fff4e0"))
		action.custom_minimum_size = Vector2(107,54)
		action.add_theme_font_size_override("font_size",22)
		action.pressed.connect(func() -> void:
			if label=="Retry":
				start_race(true)
			else:
				show_menu())
		_trial_actions.add_child(action)
	_lab_guide = preload("res://scripts/lab_guide.gd").new()
	_lab_guide.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lab_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lab_guide.hide()
	_map = Control.new()
	_map.set_script(Minimap)
	_map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_map.position = Vector2(-140, 10)
	_map.size = Vector2(130, 130)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_map)
	_rival_card = PanelContainer.new()
	_rival_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_rival_card.position = Vector2(-241,148)
	_rival_card.custom_minimum_size.x = 226
	_rival_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card_style := _box(Color("282338ed"),14)
	card_style.set_border_width_all(0)
	_rival_card.add_theme_stylebox_override("panel",card_style)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_constant_override("separation",0)
	_rival_name = _label(22,0)
	_rival_style = _label(19,0)
	for label in [_rival_name,_rival_style]:
		text.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rival_card.add_child(text)
	_rival_card.hide()
	layer.add_child(_rival_card)
	# Touch controls: a steering slider bottom left, Brake and Item bottom right. Holding anywhere else on the right half drifts.
	_touch_ui = Control.new()
	_touch_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_touch_ui)
	_groove = Panel.new()
	_groove.add_theme_stylebox_override("panel", _box(Color(1,.96,.88,.38), 38))
	_groove.size = Vector2(2*C.STEER_REACH+80,80)
	_groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_ui.add_child(_groove)
	_knob = Panel.new()
	_knob.add_theme_stylebox_override("panel", _box(Color("ffb347"), 36))
	_knob.size = Vector2(72,72)
	_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_groove.add_child(_knob)
	for spec in [["brake","BRAKE",122.0], ["item","ITEM",128.0], ["drift","DRIFT",162.0]]:
		var b := Panel.new()
		b.add_theme_stylebox_override("panel", _box(Color("ffb347") if spec[0] == "drift" else Color("fff4e0"), int(spec[2] / 2) - 1))  # one less than half, or a seam shows down the middle
		b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		b.size = Vector2.ONE * spec[2]
		b.modulate.a = 0.8
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var word := Label.new()
		word.text = spec[1]
		word.add_theme_font_size_override("font_size", 23)
		word.set_anchors_preset(Control.PRESET_FULL_RECT)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word.add_theme_color_override("font_color", Color("3a2a1a"))
		b.add_child(word)
		_touch_ui.add_child(b)
		_buttons[spec[0]] = b
		if spec[0] == "item":
			var picture := Control.new()
			picture.set_script(ItemIcon)
			picture.set_anchors_preset(Control.PRESET_FULL_RECT)
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(picture)
			_icons.append(picture)

	get_viewport().size_changed.connect(_layout_touch)
	_layout_touch()
	get_viewport().size_changed.connect(_check_upright)

	layer.add_child(_lab_guide)
	_pause_button = _button("II")
	_pause_button.tooltip_text = "Pause (Esc)"
	_pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_button.position = Vector2(-222, 14)  # left of the minimap
	_pause_button.custom_minimum_size = Vector2(66, 60)
	_pause_button.add_theme_font_size_override("font_size", 24)
	_pause_button.shortcut = _escape()
	_pause_button.pressed.connect(_set_paused.bind(true))
	_pause_button.hide()
	layer.add_child(_pause_button)

	# Menu: docked left, so the chosen cat, kart and track show beside it.
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", _box())
	_menu.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_menu.offset_left = 12
	_menu.offset_top = 12
	_menu.offset_bottom = -12
	_menu.theme = Theme.new()
	_menu.theme.default_font_size = 18  # 11 px on the smallest portal window (800 x 450), the least they allow
	_menu.custom_minimum_size.x = 700  # wide enough for each row of choices to fit on one or two lines, so the whole menu fits a phone held sideways
	layer.add_child(_menu)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(column)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu.add_child(scroll)
	var title := Label.new()
	title.text = "Nardy Racing"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color("f08a24"))
	title.add_theme_color_override("font_outline_color", Color("3a2a1a"))
	title.add_theme_constant_override("outline_size", 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	column.add_child(top)
	top.add_child(title)
	_go = _button("Race!", Color("ffb347"))
	_go.add_theme_font_size_override("font_size", 24)
	_go.pressed.connect(func() -> void:
		if net.room.size() == 0:
			start_race()
		elif net.room.you == 0:
			net.srv_start.rpc_id(1, choice.track))  # the host starts the room's race on the chosen track
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_go)
	_trial_button = _button("Time Trial", Color("9ce6da"))
	_trial_button.add_theme_font_size_override("font_size",22)
	_trial_button.pressed.connect(func() -> void: start_race(true))
	top.add_child(_trial_button)
	_choice_row(column, "Cat", "cat", C.CATS, func(id): return id.capitalize())
	_choice_row(column, "Kart  (km/h / acceleration / handling)", "kart", C.KARTS,
		func(id): return "%s  %d/%d/%d" % [C.KART_INFO[id].name, roundi(C.MAX_SPEED*C.speed_factor(C.KART_INFO[id])*3.6), C.KART_INFO[id].accel, C.KART_INFO[id].handling])
	_choice_row(column, "Track", "track", track_ids(), func(id): return id.capitalize())
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color("282338"), 14))
	column.add_child(card)
	var route := HBoxContainer.new()
	route.add_theme_constant_override("separation", 14)
	card.add_child(route)
	_route_map = Minimap.new()
	_route_map.custom_minimum_size = Vector2(104, 94)
	route.add_child(_route_map)
	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route.add_child(info)
	_route_title = _label(21, 0)
	_route_tip = _label(18, 0)
	_route_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_route_title)
	info.add_child(_route_tip)
	var key := _label(18, 0)
	key.text = "Mint shortcut    /    Gold hop    /    Pink skyway    /    Aim for the rings"
	key.add_theme_color_override("font_color", Color("9ce6da"))
	info.add_child(key)
	var audio := HBoxContainer.new()
	audio.add_theme_constant_override("separation", 8)
	column.add_child(audio)
	_master = _button("")
	_master.pressed.connect(func() -> void:
		_sound.muted = not _sound.muted
		_update_music()
		_save_choices())
	audio.add_child(_master)
	_music_level = _button("")
	_music_level.pressed.connect(func() -> void:
		_sound.music_level = (_sound.music_level + 1) % 3
		_update_music()
		_save_choices())
	audio.add_child(_music_level)
	_listen = _button("", Color("9ce6da"))
	_listen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_listen.pressed.connect(func() -> void:
		_listening = not _listening
		_update_music())
	audio.add_child(_listen)

	if _touch:
		var row := HBoxContainer.new()
		column.add_child(row)
		for setting in ["sensitivity", "left", "raised"]:
			var option := _button("")
			option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			option.pressed.connect(func() -> void:
				if setting == "sensitivity":
					_controls[setting] = (_controls[setting]+1) % 3
				else:
					_controls[setting] = not _controls[setting]
				_layout_touch()
				_save_choices())
			row.add_child(option)
			_touch_options.append(option)
		_layout_touch()

	# Friend rooms: one player creates a room, on the same Wi-Fi or on the game server, and the rest join with its code.
	_rooms = VBoxContainer.new()
	_rooms.visible = _wifi or _server != ""
	column.add_child(_rooms)
	_rooms_head = Label.new()
	_rooms_head.add_theme_color_override("font_color", Color("3a2a1a"))
	_rooms.add_child(_rooms_head)
	var friends := HBoxContainer.new()
	friends.add_theme_constant_override("separation", 8)
	_rooms.add_child(friends)
	_create_wifi = _button("Create Wi-Fi room")
	_create_wifi.pressed.connect(func() -> void: _enter_room("", true))
	_create = _button("Create online room" if _wifi else "Create room")
	_create.pressed.connect(func() -> void: _enter_room(""))
	_join = _button("Join room")
	_join.pressed.connect(func() -> void:
		_type("")
		_pad.show())
	_leave = _button("Leave room")
	_leave.hide()
	_leave.pressed.connect(func() -> void:
		net.leave()
		net_room())
	for b in [_create_wifi, _create, _join, _leave]:
		b.custom_minimum_size.y = 52
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		friends.add_child(b)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 22)
	_status.add_theme_color_override("font_color", Color("b23c17"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rooms.add_child(_status)
	net_room()
	# Results: the standings, then Race again or Menu.
	_results = PanelContainer.new()
	_results.add_theme_stylebox_override("panel", _box())
	var middle := CenterContainer.new()  # keeps the panel in the middle of the screen whatever size it grows to
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(middle)
	middle.add_child(_results)
	var list := VBoxContainer.new()
	_results.add_child(list)
	_standings = Label.new()
	_standings.add_theme_color_override("font_color", Color("3a2a1a"))
	_standings.add_theme_font_size_override("font_size", 22)
	list.add_child(_standings)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_child(row)
	_again = _button("Race again", Color("ffb347"))
	_again.pressed.connect(func() -> void:
		if net.room.size() == 0:
			_portal.ad_break(start_race.bind(race.trial))
		else:
			show_menu())  # in a room, the host starts the next race from the menu
	_next = _button("Next track", Color("9ce6da"))
	_next.pressed.connect(func() -> void:
		var ids := track_ids()
		choice.track = ids[(ids.find(choice.track) + 1) % ids.size()]
		_track_buttons[choice.track].button_pressed = true
		_save_choices()
		_portal.ad_break(start_race.bind(race.trial)))
	row.add_child(_next)
	row.add_child(_again)
	_back = _button("Menu")
	_back.pressed.connect(show_menu)
	row.add_child(_back)
	for b in [_next, _again, _back]:
		b.add_theme_font_size_override("font_size", 24)
	_build_pause(layer)
	_build_pad(layer)
	_turn_phone = _cover(layer, Color("282338"))
	var turn := _label(84, 0)  # an upright phone shows the 1280-wide layout at about a third of its size
	turn.text = "Turn your phone sideways"
	var lock := _label(48, 0)
	lock.text = "Nothing happening? Switch off rotation lock."
	for line in [turn, lock]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_turn_phone.get_child(0).get_child(0).add_child(line)
	_check_upright()


## A full-screen cover that blocks the game behind it, with a centred column to fill: get_child(0).get_child(0).
## It keeps working while the game is paused.
func _cover(layer: CanvasLayer, color: Color) -> ColorRect:
	var cover := ColorRect.new()
	cover.color = color
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.process_mode = Node.PROCESS_MODE_ALWAYS
	cover.hide()
	var middle := CenterContainer.new()  # keeps the column in the middle of the screen
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(middle)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	middle.add_child(column)
	layer.add_child(cover)
	return cover


func _build_pause(layer: CanvasLayer) -> void:
	_pause_panel = _cover(layer, Color(.1, .08, .14, .72))
	var column: Node = _pause_panel.get_child(0).get_child(0)
	_pause_title = _label(54, 14)
	_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_pause_title)
	var resume := _button("Resume", Color("ffb347"))
	resume.shortcut = _escape()
	resume.pressed.connect(_set_paused.bind(false))
	_pause_restart = _button("Restart")
	_pause_restart.pressed.connect(func() -> void: start_race(race.trial))
	_pause_quit = _button("Menu")
	_pause_quit.pressed.connect(_quit_race)
	for b in [resume, _pause_restart, _pause_quit]:
		b.custom_minimum_size = Vector2(340, 78)
		b.add_theme_font_size_override("font_size", 30)
		column.add_child(b)


## The letter pad: the code so far, the letters codes are made of, then Delete and Cancel.
func _build_pad(layer: CanvasLayer) -> void:
	_pad = _cover(layer, Color(.1, .08, .14, .92))
	var column: Node = _pad.get_child(0).get_child(0)
	var heading := _label(30, 0)
	heading.text = "Type your friend's room code"
	_pad_code = _label(64, 0)
	for line in [heading, _pad_code]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(line)
	var keys := GridContainer.new()
	keys.columns = 8
	column.add_child(keys)
	for letter in Net.CODE_LETTERS:
		var key := _button(letter)
		key.custom_minimum_size = Vector2(96, 84)
		key.add_theme_font_size_override("font_size", 34)
		key.pressed.connect(func() -> void: _type(_typed + letter))
		keys.add_child(key)
	var row := HBoxContainer.new()
	column.add_child(row)
	var erase := _button("Delete")
	erase.pressed.connect(func() -> void: _type(_typed.left(-1)))
	var cancel := _button("Cancel")
	cancel.pressed.connect(func() -> void: _pad.hide())
	for b in [erase, cancel]:
		b.custom_minimum_size.y = 72
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 28)
		row.add_child(b)


## Sets the typed code and shows it with a dash for each missing letter; the fourth letter joins the room.
func _type(code: String) -> void:
	_typed = code
	_pad_code.text = " ".join((code + "____").left(4).split(""))
	if code.length() == 4:
		_pad.hide()
		_enter_room(code)


## The Escape key, as a button shortcut.
func _escape() -> Shortcut:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	var shortcut := Shortcut.new()
	shortcut.events = [key]
	return shortcut


## Opens or closes the pause menu. A solo race stops (sound included); a friend-room race cannot, so it carries on behind.
func _set_paused(on: bool) -> void:
	var online := _shared()  # whether others are in this race
	get_tree().paused = on and not online
	_pause_panel.visible = on
	_pause_button.visible = race != null and not on
	_pause_title.text = "Race still running" if online else "Paused"
	_pause_restart.visible = not online
	_pause_quit.text = "Leave room" if online else "Menu"
	_portal.set_playing(race != null and not on)
	_reset_touch()  # a finger lifted while paused is never reported


## Whether other people are in the race on screen, so it cannot be stopped or restarted from here.
func _shared() -> bool:
	return race != null and (not race.authority or net.is_server)


func _quit_race() -> void:
	if _shared():
		net.leave()  # the kart is handed to a bot, so the others can still finish; if this phone is the host, the room closes
		net_room()
	show_menu()


## Matches model detail to the screen, asks for the phone to be turned while it is held upright, and pauses a solo race under way.
func _check_upright() -> void:
	if _touch:
		# Phones pack in so many pixels that far models would otherwise keep detail nobody can see.
		var pixels := get_window().size  # the real screen, unlike the 1280-wide layout below
		get_viewport().mesh_lod_threshold = maxf(1.0, mini(pixels.x, pixels.y) / PHONE_DETAIL)
	var size := get_viewport().get_visible_rect().size
	_turn_phone.visible = _touch and size.y >= size.x * UPRIGHT_FROM
	if _turn_phone.visible and race and not _shared() and kart.finish_time < 0.0:
		_set_paused(true)


func _button(text: String, color := Color("ffffff")) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE  # so the arrow keys and Space keep driving
	b.add_theme_color_override("font_color", Color("3a2a1a"))
	b.add_theme_color_override("font_hover_color", Color("3a2a1a"))
	b.add_theme_color_override("font_pressed_color", Color("3a2a1a"))
	b.add_theme_stylebox_override("normal", _box(color, 12))
	b.add_theme_stylebox_override("hover", _box(color.darkened(0.06), 12))
	b.add_theme_stylebox_override("pressed", _box(Color("ffb347"), 12))
	return b


func _update_music() -> void:
	_sound.select_music(choice.track)
	_master.text = "Sound off" if _sound.muted else "Sound on"
	_music_level.text = ["Music full", "Music low", "Music off"][_sound.music_level]
	_listen.disabled = _sound.muted or _sound.music_level == 2
	_listening = _listening and not _listen.disabled
	_listen.text = ("Stop  ·  " if _listening else "Preview  ·  ") + _sound.song_title()
	if _listening:
		_sound.start_music()
	else:
		_sound.stop_music()


func _save_choices() -> void:
	var saved := ConfigFile.new()
	for k in choice:
		saved.set_value("choice", k, choice[k])
	saved.set_value("audio", "music", _sound.music_level)
	saved.set_value("audio", "muted", _sound.muted)
	for key in _controls:
		saved.set_value("controls", key, _controls[key])
	saved.save(SAVE)
	_portal.store(SAVE)


func _save_records() -> void:
	_records.save(RECORDS)
	_portal.store(RECORDS)


## One row of the menu: a heading and a button per option; pressing one records it in `choice` and updates the preview.
func _choice_row(parent: Control, heading: String, key: String, ids: Array, describe: Callable) -> void:
	var head := Label.new()
	head.text = heading
	if key=="kart":
		_kart_header = head
	head.add_theme_color_override("font_color", Color("3a2a1a"))
	parent.add_child(head)
	var flow := HFlowContainer.new()
	parent.add_child(flow)
	var group := ButtonGroup.new()
	for id in ids:
		var b := _button(describe.call(id))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = id == choice[key]
		b.pressed.connect(func() -> void:
			choice[key] = id
			if net.room.size() > 0 and key != "track":
				net.srv_enter.rpc_id(1, "", choice.cat, choice.kart)  # tell the room
			_save_choices()
			show_menu())
		flow.add_child(b)
		if key == "track":
			_track_buttons[id] = b


## The multiplayer self-test (see --nettest above), advanced a step at a time from _process.
func _net_selftest() -> void:
	match _nettest_step:
		0:
			if _nettest == "create":
				choice.cat = "nardy"
				_enter_room("")
				_nettest_step = 1
			elif FileAccess.file_exists(_nettest_files[0]):
				choice.cat = "oreo"
				_enter_room(FileAccess.get_file_as_string(_nettest_files[0]).strip_edges())
				_nettest_step = 2
		1:
			if net.room.size() > 0:
				FileAccess.open(_nettest_files[0], FileAccess.WRITE).store_string(net.room.code)
				_nettest_step = 2
		2:
			if _nettest == "create" and net.room.size() > 0 and net.room.players.size() == 2 and race == null:
				net.srv_start.rpc_id(1, "kitchen" if "--kitchen" in OS.get_cmdline_user_args() else "laundry")
			if race and race.time > 6.0:
				var lines := ["players %s seat %d authority %s" % [net.room.players, race.me, race.authority]]
				for k in race.karts:
					lines.append("%s %d %d place %d bot %s" % [k.cat_id, roundi(k.x / 10.0), roundi(k.z / 10.0), k.place, k.is_bot])
				FileAccess.open(_nettest_files[1], FileAccess.WRITE).store_string("\n".join(lines))
				# Let the server hand the departing seat to a bot before
				# closing the other socket in this two-client self-test.
				set_process(false)
				if _nettest == "join":
					await get_tree().create_timer(.75).timeout
				net.leave()
				_clear_race()
				for player in _sound.get_children():
					if player is AudioStreamPlayer:
						player.stop()
				await get_tree().create_timer(.4).timeout
				get_tree().quit()


# ---- Multiplayer (called by net.gd) ----

## Creates a room (code "") or joins one.
##   on_wifi - create it on this phone, for others on the same Wi-Fi; when joining, the code's first letter tells
func _enter_room(code: String, on_wifi := false) -> void:
	on_wifi = on_wifi or code.to_upper().begins_with(Net.Wifi.LETTER)
	if on_wifi and not _wifi:
		net_error("Wi-Fi rooms only work in the web version of the game.")
		return
	if not on_wifi and _server == "":
		net_error("No room with that code.")
		return
	_status.text = "Connecting..." if on_wifi else "Connecting. The first room of the day can take a minute to open."
	for b in [_go, _trial_button, _create_wifi, _create, _join]:
		b.disabled = true
	if on_wifi:
		net.wifi.enter(code.to_upper(), choice.cat, choice.kart)
	else:
		net.enter(_server, code, choice.cat, choice.kart)


## The room changed (or was left): show who is in it and what the main button does.
func net_room() -> void:
	var alone: bool = net.room.is_empty()
	_trial_button.visible = alone
	_create_wifi.visible = alone and _wifi
	_create.visible = alone and _server != ""
	_join.visible = alone
	for b in [_trial_button, _create_wifi, _create, _join]:
		b.disabled = false
	_leave.visible = not alone
	_rooms_head.text = "This phone runs the race, so keep the game open" if net.is_server else "Play with friends"
	if net.room.size() == 0:
		_status.text = ""
		_go.text = "Race!"
		_go.disabled = false
		return
	_status.text = "Room code  %s    •    %d of %d here: %s" % [net.room.code, net.room.players.size(), C.MAX_PLAYERS, ", ".join(net.room.players)]
	_go.text = "Race in progress" if net.room.racing else ("Start race" if net.room.you == 0 else "Waiting for the host")
	_go.disabled = net.room.you != 0 or net.room.racing


func net_error(text: String) -> void:
	if _shared():
		show_menu()
	net_room()
	_status.text = text


## The room's race has started. On the host's phone of a Wi-Fi room this is the race the others follow.
func net_start(track_id: String, drivers: Array, seat: int) -> void:
	choice.track = track_id
	_clear_race()
	_show_track()
	race = Node3D.new()
	race.set_script(Race)
	add_child(race)
	race.setup_drivers(track, drivers, seat)
	race.authority = net.is_server
	kart = race.karts[seat]
	_sound.select_engine(kart.profile.get("engine",""))
	_map.race = race
	_cam.position = Vector3(kart.x, 30.0, kart.z)
	_menu.visible = false
	_results.visible = false
	_pause_button.show()
	_touch_ui.visible = _touch


## Loads the chosen track if it is not the one on screen.
func _show_track() -> void:
	if track and track.scene_file_path == "res://tracks/%s.tscn" % choice.track:
		return
	if track:
		track.queue_free()
	track = load("res://tracks/%s.tscn" % choice.track).instantiate()
	add_child(track)  # its _ready builds the road
	_env.fog_enabled = true
	_env.fog_density = .00112
	_env.fog_light_color = track.sky_color
	_env.fog_sky_affect = .14
	_sky.sky_horizon_color = track.sky_color
	_sky.ground_horizon_color = track.sky_color
	_sky.ground_bottom_color = track.sky_color
	_sky.sky_top_color = track.sky_color.lerp(Color.WHITE, 0.55)


func _clear_race(keep_preview := false) -> void:
	if race:
		race.queue_free()
		race = null
	if _preview:
		_preview.queue_free()
		_preview = null
	_sound.set_engine(-1.0)
	_sound.select_engine("")
	_sound.speed_sound(null,0.0)
	_sound.set_screech(0.0)
	if not keep_preview:
		_listening = false
		_sound.stop_music()
		_sound.select_music(choice.track)
	_map.race = null
	_rival = null
	_rival_card.hide()
	for icon in _icons:
		icon.item = ""
	for param in ["strength", "rush", "flash", "flow"]:
		_lines.material.set_shader_parameter(param, 0.0)
	if track:
		track.set_rush_inlays(false)
		track.show_trail(false)
	_was.clear()
	_shake = 0.0
	_banner_time = 0.0
	_set_paused(false)
	_pause_button.hide()
	_meter.reset()
	_launch_meter.hide()
	_trial_actions.hide()
	_lab_guide.hide()
	_buttons.item.visible = true
	_previous_speed = 0.0
	_surge = 0.0
	_start_key = false
	_new_best = false
	_pullback = 0.0
	_lean = 0.0


## The menu, with the chosen cat and kart idling on the start line of the chosen track.
func show_menu() -> void:
	_clear_race(_listening)
	for id in _track_buttons:
		var place: int = _records.get_value("places", id, 0)  # best finish there, or 0 for none
		_track_buttons[id].text = id.capitalize() + (" " + PLACES[place - 1] if place > 0 else "")
	_update_music()
	_show_track()
	var detail: Array = COURSES.get(choice.track, [choice.track.capitalize(), "Look for the pink skyway launch pad."])
	_kart_header.text = "Kart  (km/h / acceleration / handling)    •    " + C.KART_INFO[choice.kart].style
	_route_map.preview = track
	_route_map.queue_redraw()
	_route_title.text = "%s   •   %.2f km   •   %d laps" % [detail[0], track.samples.size() * C.SAMPLE_SPACING / 1000.0, C.LAPS]
	_route_title.add_theme_color_override("font_color", track.lamp_color.lightened(.25))
	_route_tip.text = detail[1] if _touch else detail[1].replace("Tap Trick", "Tap Space")
	_preview = Node3D.new()
	_preview.set_script(Kart)
	add_child(_preview)
	_preview.setup(track, choice.cat, choice.kart, 0)
	_menu.visible = true
	_results.visible = false
	_touch_ui.visible = false
	_hud.text = ""
	_place.text = ""
	_big.text = ""
	_hint.hide()


## Remembers the finishing place on this track (1 is first) if it is the best yet.
func _save_place(place: int) -> void:
	if place == 1:
		_portal.cheer()
	var before: int = _records.get_value("places", choice.track, 0)
	if before == 0 or place < before:
		_records.set_value("places", choice.track, place)
		_save_records()


static func lap_stamp(seconds: float) -> String:
	var ms := roundi(seconds*1000)
	return "%d:%02d.%03d" % [ms/60000,(ms/1000)%60,ms%1000]


func _save_split() -> void:
	var elapsed: float = race.splits[-1]
	if _best <= 0 or elapsed < _best:
		_best = elapsed
		_new_best = true
		_records.set_value(choice.track,choice.kart,_best)
		_save_records()
		_meter.flash("NEW BEST")
	else:
		_meter.flash("+%.2f s" % (elapsed-_best))


func start_race(trial := false) -> void:
	_clear_race()
	_show_track()
	race = Node3D.new()
	race.set_script(Race)
	add_child(race)
	if trial:
		race.setup_trial(track,choice.cat,choice.kart)
	else:
		race.setup(track, choice.cat, choice.kart, true, _start_at)
	if race.trial:
		_buttons.item.hide()
		_best = _records.get_value(choice.track,choice.kart,0.0)
		_trial_actions.show()
	kart = race.karts[0]
	_sound.select_engine(kart.profile.get("engine",""))
	_map.race = race
	_cam.position = Vector3(kart.x, 30.0, kart.z)
	_menu.visible = false
	_results.visible = false
	_pause_button.show()
	_touch_ui.visible = _touch
	kart.is_bot = _auto
	kart.item = _start_item
	kart.item_timer = 999.0
	if _finish_now:
		race.countdown = 0.0
		for k in race.karts:
			k.progress = C.LAPS * track.samples.size() - 6.0 - race.karts.find(k)


# ---- Every frame ----

func _process(delta: float) -> void:
	var dt := minf(delta, C.MAX_FRAME_TIME)
	if race:
		_race_frame(dt)
	else:
		# Menu: the camera circles the preview kart, whose wheels turn and whose cat bobs.
		_orbit += dt * 0.25
		var s: Dictionary = track.samples[0]
		var centre := Vector3(s.x, s.y, s.z)
		var view_angle := atan2(float(s.tx), float(s.tz)) + 0.17 + _orbit
		_cam.position = centre + Vector3(sin(view_angle) * 7.4, 3.75, cos(view_angle) * 7.4)
		_cam.look_at(centre + Vector3.UP * 1.6)
		_cam.fov = C.CAM_FOV
		_cam.h_offset = -3.4 if get_viewport().get_visible_rect().size.x >= 900.0 else 0.0  # into the space beside the menu
		_preview.speed = 6.0
		_preview.draw(dt)
	_frames += 1
	if _nettest != "":
		_net_selftest()
	if _shot != "" and _frames == 2 and race:
		race.countdown = 0.0  # screenshots skip the countdown
	if _shot != "" and _shot_every > 0 and _frames % _shot_every == 0:
		get_viewport().get_texture().get_image().save_png("%s-%03d.png" % [_shot.get_basename(), _frames / _shot_every])
	if _shot != "" and _frames == _shot_after:
		get_viewport().get_texture().get_image().save_png(_shot)
		get_tree().quit()


## Fires `then` with (before, now) when a watched value changes from one frame to the next.
func _when(name: String, now, then: Callable) -> void:
	if _was.has(name) and _was[name] != now:
		then.call(_was[name], now)
	_was[name] = now


## Keep a nearby cat in focus through a pass. Ignore karts on other decks.
func _show_rival() -> void:
	if race.trial or race.time < 1 or kart.finish_time >= 0:
		_rival_card.hide()
		return
	var closest = null
	var best := 34.0
	var gap := 0.0
	for other in race.karts:
		if not other.brain or other.branch != kart.branch or other.finish_time >= 0:
			continue
		var delta := Vector2(other.x-kart.x,other.z-kart.z)
		var dist := delta.length() - (5.0 if other == _rival else 0.0)
		if dist < best:
			closest = other
			best = dist
			gap = delta.dot(Vector2(sin(kart.travel),cos(kart.travel)))
	_rival = closest
	_rival_card.visible = closest != null
	if closest:
		var where := "alongside" if absf(gap)<C.KART_LENGTH else ("ahead" if gap>0 else "behind")
		var caption: String = closest.cat_id.capitalize()+"   •   "+where
		if caption == _rival_name.text:
			return
		_rival_name.text = caption
		_rival_name.add_theme_color_override("font_color",Color("87f5dc") if where=="behind" else Color("ffca62"))
		_rival_style.text = closest.brain.style


func _race_frame(dt: float) -> void:
	var n: int = track.samples.size()
	var keys := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var space := Input.is_physical_key_pressed(KEY_SPACE)
	var pressed := _tap_pending or (space and not _start_key)
	_start_key = space
	# Keep fine steering around centre at speed. Full thumb travel still
	# reaches full lock, including when changing direction during a slide.
	var precision := smoothstep(25.0,68.0,absf(kart.speed))
	var thumb := _touch_steer * (1.0 - .18*precision*(1.0-absf(_touch_steer)))
	race.step({
		"launch": pressed,
		"backflip": _pull_down or Input.is_physical_key_pressed(KEY_DOWN),
		"steer": keys if keys != 0.0 else thumb,
		"brake": Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) or _held.values().has("brake"),
		"drift": space or _held.values().has("drift"),
		"trick": pressed,
		"item": Input.is_physical_key_pressed(KEY_E) or Input.is_physical_key_pressed(KEY_SHIFT) or _held.values().has("item"),
	}, dt)
	_tap_pending = false
	race.draw(dt)
	_show_rival()
	var counting: bool = race.countdown > 0.0
	var home: bool = kart.finish_time >= 0.0  # the player has crossed the line
	var finished: bool = home or race.over
	var since: float = race.time - kart.finish_time if home else (C.RESULTS_DELAY + 1.0 if race.over else 0.0)  # seconds since the player crossed the line; no celebration to wait for if the race ended first

	# Camera: behind the direction of travel, so slides show the kart's side; wider view at speed.
	# After the finish it swings round to the front of the kart and circles it.
	_cam.h_offset = 0.0
	var forward := Vector3(sin(kart.travel), 0.0, cos(kart.travel))
	var floor_y: float = kart.position.y - maxf(kart.y, 0.0) * (1.0 - C.CAM_AIR_FOLLOW)  # the road under the kart, plus part of its height in a jump
	var base := Vector3(kart.x, floor_y, kart.z)
	var air := smoothstep(0.0, 9.0, kart.y)
	var pace := minf(absf(kart.speed) / C.MAX_SPEED, 1.0)
	var boosting: bool = kart.boost_time > 0.0
	var accel := (absf(kart.speed)-_previous_speed) / maxf(dt,.001)
	_previous_speed = absf(kart.speed)
	_surge = lerpf(_surge, smoothstep(12.0,49.0,accel), 1.0-exp(-9*dt))
	var desired := (.56*pace + 1.18*float(boosting) + .66*_surge + 1.65*air) if not finished else 0.0
	var fx = kart.feedback
	var rush: float = fx.pull if fx and not finished else 0.0
	var flow: float = fx.flow if fx and not finished and not counting else 0.0
	if fx and not finished:
		# Keep the kart large as the lens opens. A short tug marks each link.
		desired = 1.65*air - 1.35*flow + .52*fx.kick + .35*rush
	_pullback = lerpf(_pullback, desired, 1.0-exp(-5.5*dt))
	var distance := C.CAM_DISTANCE + _pullback
	var want: Vector3 = base - forward * distance + Vector3.UP * (C.CAM_HEIGHT + air*1.15)
	if fx:
		# Drop towards the tiles on straights. Restore clearance in corners,
		# on steep ramps, in flight and while following the starting rival.
		var clear := (1.0-air)*(1.0-smoothstep(.05,.23,absf(kart.grade)))
		clear *= (1.0-.82*absf(fx.lean))*smoothstep(1.8,3.3,race.time)
		want.y -= .95*flow*clear + .23*fx.hit_floor
	if finished:
		var turn: float = kart.heading + PI + since * 0.5
		want = base + Vector3(sin(turn), 0.0, cos(turn)) * C.CAM_DISTANCE + Vector3.UP * C.CAM_HEIGHT * 0.8
	# Look down the slope before a descent. Limit lag so boosting does not bury the camera in a crest.
	if not finished:
		var grade := clampf(kart.grade, -.38, .38)
		want.y -= grade * distance * .65
	_cam.position = _cam.position.lerp(want, 1.0 - exp(-C.CAM_FOLLOW * dt))
	if not finished:
		_cam.position = want + (_cam.position-want).limit_length(4.0)
		_cam.position.y = maxf(_cam.position.y, want.y - .65)
		# Keep the chase camera inside the walls of tight passages and high bridges.
		if kart.branch >= 0:
			var bridge: Dictionary = track.branches[kart.branch]
			var row: Dictionary = bridge.samples[maxi(0, kart.branch_at - 2)]
			var left := Vector3(row.nx, 0.0, row.nz)
			var offset := (_cam.position - Vector3(row.x, 0.0, row.z)).dot(left)
			var limit: float = bridge.width*.5 + bridge.margin - 1.0
			_cam.position -= left * (offset - clampf(offset, -limit, limit))
	_shake = maxf(0.0, _shake - dt * 3.0)
	_cam.position += Vector3(randf() - 0.5, randf() - 0.5, 0.0) * _shake * C.SHAKE * 2.0
	var look := forward * C.CAM_LOOK_AHEAD
	var side := Vector3(forward.z, 0.0, -forward.x)
	var turn: float = clampf(kart.steer*.58 + kart.drift_dir*.42, -1.0, 1.0)
	look -= side * turn * 1.42
	if fx:
		look += forward*rush*1.4 - side*fx.lean*.94
	look.y += clampf(kart.vy*.032, -.76, .6) - air*.48
	_cam.look_at(base + Vector3.UP * 1.5 + (Vector3.ZERO if finished else look))
	_lean = lerpf(_lean, 0.0 if finished else -turn*.057*(1.0-air), 1.0-exp(-6.4*dt))
	_cam.rotate_object_local(Vector3.BACK, _lean - (fx.lean*.026 if fx and not finished else 0.0))
	if _top.size() == 3:
		_cam.position = Vector3(_top[1], _top[0], _top[2])
		_cam.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	if _top.size() == 6:
		_cam.position = Vector3(_top[0], _top[1], _top[2])
		_cam.look_at(Vector3(_top[3], _top[4], _top[5]))
	# Speed lines fade in near top speed and are strongest while boosting.
	var speedy := .24*smoothstep(C.SPEED_LINES_FROM,1.22,absf(kart.speed)/C.MAX_SPEED) + .33*_surge + .25*float(boosting)
	var pulse: float = fx.pulse if fx and not finished else 0.0
	_lines.material.set_shader_parameter("flow",flow)
	if fx:
		_lines.material.set_shader_parameter("travel_phase", fx.travel_phase)
		speedy += flow*.36 + fx.kick*.15
	_lines.material.set_shader_parameter("rush",rush)
	_lines.material.set_shader_parameter("flash",pulse)
	_lines.material.set_shader_parameter("strength",0.0 if finished else minf(1.0,speedy+.36*rush+.35*pulse))
	for k in race.karts:  # a kart the camera is all but inside is hidden, so it never fills the screen
		var relative: Vector3 = k.position - kart.position
		var behind := relative.dot(forward) < -1.0
		var blocking := behind and absf(relative.dot(_cam.global_basis.x)) < 1.95 and relative.length() < 10.0
		k.visible = k == kart or ((finished or not blocking) and k.position.distance_to(_cam.position) > C.CAM_HIDE_WITHIN)
	var fov := lerpf(C.CAM_FOV, C.CAM_SPEED_FOV, pace)
	if boosting:
		fov = lerpf(fov, C.CAM_BOOST_FOV, .37+.48*pace)
	var lens := fov + 2.0*_surge
	var response := 5.5
	if fx and not finished and not counting:
		# Don't snap back to cruise FOV while still carrying boost speed.
		lens = lerpf(C.CAM_FOV, C.CAM_SPEED_FOV, pace) + 6.0*flow + 5.0*fx.overdrive
		lens += 3.0*rush + 5.0*fx.kick + 1.5*_surge
		response = 12.0 if lens > _cam.fov else 5.0
	_cam.fov = lerpf(_cam.fov, lens, 1.0 - exp(-response*dt))

	# HUD.
	var lap := clampi(int(floor(kart.progress / n)) + 1, 1, C.LAPS)
	_when("place", kart.place, func(_b, _now) -> void:
		_place.scale = Vector2.ONE * 1.6)  # pops when the position changes
	_place.scale = _place.scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * dt))
	_place.text = PLACES[kart.place - 1]
	_place.add_theme_color_override("font_color", [Color("ffd23f"), Color("e0e0e0"), Color("ffab91")][kart.place - 1] if kart.place <= 3 else Color.WHITE)
	_buttons.item.modulate.a = 0.9 if kart.item != "" else 0.35
	# A freshly collected item spins through the names for a moment before it settles (it can already be used).
	_roulette = maxf(0.0, _roulette - dt)
	var names: Array = C.ITEMS.keys()
	var shown: String = "" if kart.item == "" else (names[int(race.time * 14.0) % names.size()] if _roulette > 0.0 else kart.item)
	var sector: String = track.branches[kart.branch].label if kart.branch >= 0 else "%.1fs" % race.time
	_hud.text = "Lap %d/%d · %s" % [lap, C.LAPS, sector]
	_launch_meter.update_start(race,_touch)
	if kart.passing or kart.landing_drifts:
		_lab_guide.update_guide(kart,race,_buttons.drift,_touch)
	_place.add_theme_font_size_override("font_size", 36 if race.trial else 64)
	if race.trial:
		_when("split", race.splits.size(), func(_before, now) -> void:
			if now > 0:
				_save_split())
		_hud.text = "Lap %d/%d  ·  %s" % [lap,C.LAPS,lap_stamp(race.splits[-1] if finished and not race.splits.is_empty() else race.lap_elapsed())]
		_place.text = "Best  " + (lap_stamp(_best) if _best>0 else "–:––.–––")
		_trial_actions.visible = not finished

	_buttons.item.get_child(0).text = "" if shown != "" else "ITEM"
	for icon in _icons:
		icon.item = shown
	_knob.position = Vector2(4.0 + C.STEER_REACH * (1.0 + _touch_steer), 4.0)
	var drive_label := "DRIFT"
	if race.countdown>0:
		drive_label = "LAUNCH"
	elif kart.landing_side != 0:
		drive_label = "HOLD"
	elif kart.landing_ready():
		drive_label = "RELEASE" if kart._drift_down else "DRIFT"
	elif kart.can_trick():
		drive_label = "BACKFLIP" if _pull_down else ("SPIN" if absf(thumb)>.33 else "TRICK")
	elif kart.precision_exits and kart.drift_dir != 0 and kart.charge_level(kart.drift_time)>0:
		drive_label = "GRIP" if kart.exit_preview > 0.0 else "BOOST"
	_buttons.drift.get_child(0).text = drive_label
	var lit: bool = kart.can_trick() or kart.landing_ready() or (race.countdown>0 and race.countdown<=C.START_WINDOW and race.start_grade<0)
	_buttons.drift.modulate = Color(1.0,1.27,1.35) if lit else Color.WHITE
	for action in ["brake", "drift"]:
		_buttons[action].modulate.a = 1.0 if _held.values().has(action) else .77
	if not finished and race.countdown <= 0.0:
		_meter.update_drive(kart, dt, _touch)
	else:
		_meter.hide()
	if race.trial and not finished and not _was.has("trial_tip") and race.time>1.45:
		_was.trial_tip = true
		_banner = "Pull down + Trick to backflip" if _touch else "Down + Space to backflip"
		_banner_time = 1.7
	_banner_time = maxf(0.0, _banner_time - dt)
	# Leave the driver's silhouette and trial controls unobstructed.
	var start_prompt: bool = counting or (race.time < 1.0)
	_big.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_big.offset_top = 179.0 if start_prompt else (76.0 if race.trial else 0.0)
	_big.add_theme_font_size_override("font_size", 94 if start_prompt else (33 if _banner.length()>19 else 54))
	_big.text = str(int(ceil(race.countdown))) if counting else ("GO!" if start_prompt else (_banner if _banner_time > 0.0 else ""))

	if _lab_guide.visible and not counting:
		_big.text = ""

	if finished and (_pause_button.visible or _pause_panel.visible):
		_set_paused(false)
		_pause_button.hide()  # the results have their own buttons
	# Results appear a moment after the finish, once the celebration has been seen.
	_results.visible = finished and since > C.RESULTS_DELAY
	_touch_ui.visible = _touch and not _results.visible
	_portal.set_playing(not finished)
	_hint.visible = not _touch and not finished and not _records.has_section("places")
	if _results.visible:
		var hold: bool = net.is_server and not race.over  # on the host's phone, leaving now would end the race for the others
		_again.disabled = hold
		_next.visible = net.room.is_empty()
		_back.disabled = hold
		_again.text = "Waiting for the others" if hold else "Race again"
		var lines := ["Finish!" if home else "Race over", ""]
		for k in race.order:
			lines.append("%s   %s%s   %s" % [PLACES[k.place - 1], k.cat_id.capitalize(), " (you)" if k == kart else "", "%.1fs" % k.finish_time if k.finish_time >= 0.0 else ("did not finish" if race.over else "...")])
		if fx and not race.trial:
			lines.append("")
			lines.append("%d near misses    •    Best chain %d / 3" % [fx.misses,kart.chain.best])
		if race.trial:
			lines = ["Time Trial   •   "+C.KART_INFO[choice.kart].name]
			for i in race.splits.size():
				lines.append("Lap %d    %s" % [i+1,lap_stamp(race.splits[i])])
			lines.append(("New best    " if _new_best else "Best    ")+lap_stamp(_best))
		_standings.text = "\n".join(lines)

	# Sounds and announcements, each fired once when something changes.
	var rev: float = .12 if race.start_grade <= 0 else .31 * race.start_grade
	var audio_fx = fx if not counting and not finished else null
	_sound.set_engine(rev if counting else absf(kart.speed) / C.MAX_SPEED, _surge, air, audio_fx)
	_when("timing",race.start_grade,func(_b, grade) -> void:
		if grade>0:
			_sound.play("ready" if grade==1 else "perfect"))
	_sound.speed_sound(kart if audio_fx else null,dt)
	_sound.set_screech(0.5 + 0.5 * minf(1.0, kart.drift_time) if kart.drift_dir != 0 and kart.y == 0.0 and not finished else 0.0)
	_when("count", int(ceil(race.countdown)) if counting else 0, func(_b, now) -> void:
		_sound.play("count" if now > 0 else "go"))
	# A late multiplayer snapshot can skip the countdown entirely.
	if not counting and not finished and not _was.has("music"):
		_was.music = true
		_sound.start_music(lap == C.LAPS)
	_when("boost", boosting, func(_b, now) -> void:
		if now and kart.exit_time <= 0.0:
			_sound.play("boost"))
	if kart.precision_exits and not finished:
		_when("tight", kart.tight_exits, func(_b, _now) -> void:
			_sound.play("grip")
			_meter.flash("TIGHT EXIT"))
		_when("long", kart.long_exits, func(_b, _now) -> void:
			_meter.flash("FULL BOOST"))
	_when("stun", kart.stun_time > 0.0, func(_b, now) -> void:
		if now:
			_sound.play("hit")
			_shake = 1.0)
	_when("item", kart.item, func(_b, now) -> void:
		_sound.play("pickup" if now != "" else "use")
		if now != "":
			_roulette = C.ROULETTE_TIME)
	_when("charge", kart.charge_level(kart.drift_time), func(before, now) -> void:
		if now > before:
			_sound.play(["", "blue", "amber", "violet"][now]))
	_when("collision", kart.impact > .14, func(_b, now) -> void:
		if now:
			_shake = maxf(_shake, kart.impact*.8)
			_sound.play("bump"))
	if kart.passing:
		_when("ready", kart.passing.window>0.0, func(_b, now) -> void:
			if now: _sound.play("ready"))
		_when("pass", kart.passing.passes, func(_b,_now) -> void:
			_meter.flash("CLEAN PASS")
			_sound.play("perfect"))
	_when("draft", kart.draft_boosts, func(_b, _now) -> void:
		_meter.flash("SLINGSHOT" if kart.passing and not kart.passing.instant else "SLIPSTREAM")
		_sound.play("draft"))
	if kart.passing:
		_when("assist",kart.passing.assists,func(_b,_now) -> void:
			_meter.flash("SOFT BOOST"))
	_when("stunt", kart.trick, func(_b, now) -> void:
		if now != 0:
			_sound.play("trick"))
	_when("tricks", kart.tricks_landed, func(_b, _now) -> void:
		_meter.flash("TRICK BOOST")
		_sound.play("touchdown"))
	_when("air", kart.y != 0.0, func(_b, now) -> void:
		var toast: bool = track.toaster >= 0 and kart.branch == 0 and kart.ramped
		var pad: bool = kart.branch < 0 and kart.ramped and track.springs.any(func(p): return track.in_zone(kart.track_index, p.index, C.SPRING_SAMPLES + 2))
		_sound.play(("pop" if toast or pad else "jump") if now else "land")
		if not now: _shake = .38)
	_when("sky", kart.branch >= 0 and track.branches[kart.branch].lift > 0.0 and kart.vy > 0.0, func(_b, now) -> void:
		if now: _sound.play("launch"))
	_when("rings", kart.perfect_landings, func(_b, now) -> void:
		if now > 0 and not finished:
			_banner = "PERFECT TRICK!" if _was.get("paid",0) < kart.tricks_landed else "PERFECT LANDING!"
			_banner_time = .88)
	if kart.landing_drifts:
		_when("landing drift",kart.landing_count,func(_b,_now) -> void:
			_banner = "LANDING DRIFT!"
			_banner_time = .85)
	if kart.chain:
		_when("links",kart.chain.links,func(_b,_now) -> void:
			_banner = "TRIPLE BOOST!" if kart.chain.count==3 else "DOUBLE BOOST!"
			_banner_time = .83
			_sound.play("triple" if kart.chain.count==3 else "double"))
	if fx:
		_when("close",fx.misses,func(_b,_now) -> void:
			_meter.flash("NEAR MISS")
			_banner = "NEAR MISS   +0.35 s"
			_banner_time = .85
			_sound.play("skim"))
	_was.paid = kart.tricks_landed
	_when("lap", lap, func(_b, now) -> void:
		if finished:
			return
		var treats: bool = now == C.LAPS and kart.final_treats and not track.trail.is_empty()
		track.show_trail(treats)
		_banner = ("FINAL LAP!" + ("  FOLLOW THE TREATS" if treats else "")) if now == C.LAPS else "LAP %d" % now
		_banner_time = 2.4 if treats else 1.6
		_sound.lap_cue(now == C.LAPS))
	_when("finished", finished, func(_b, now) -> void:
		if now:
			_sound.play("finish")
			_sound.stop_music()
			if home and not race.trial and net.room.is_empty():
				_save_place(kart.place))


func _reset_touch() -> void:
	_held.clear()
	_steer_touch = -1
	_pull_down = false
	_touch_steer = 0.0
	_tap_pending = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_touch()


func _layout_touch() -> void:
	_reset_touch()
	var size := get_viewport().get_visible_rect().size
	var raised := 86.0 if _controls.raised else 0.0
	var reach := {"drift": Vector2(118,120), "brake": Vector2(283,95), "item": Vector2(129,286)}
	for key in reach:
		var center: Vector2 = reach[key]
		if not _controls.left:
			center.x = size.x-center.x
		center.y = size.y-center.y-raised
		_buttons[key].set_anchors_preset(Control.PRESET_TOP_LEFT)
		_buttons[key].position = center-_buttons[key].size*.5
	_groove.position = Vector2(size.x-285 if _controls.left else 65.0, size.y-142-raised)
	if _touch_options.size() == 3:
		_touch_options[0].text = ["Steer gentle", "Steer normal", "Steer quick"][_controls.sensitivity]
		_touch_options[1].text = "Steer right" if _controls.left else "Steer left"
		_touch_options[2].text = "Buttons high" if _controls.raised else "Buttons low"


## Drag from any point on the steering half. The other half is a large drift
## target except for Brake and Item. A tap in the air uses the same thumb.
func _input(event: InputEvent) -> void:
	if _pad.visible and event is InputEventKey and event.pressed:
		var letter := char(event.unicode).to_upper() if event.unicode > 0 else ""  # a computer's keyboard works too
		if letter != "" and Net.CODE_LETTERS.contains(letter):
			_type(_typed + letter)
		elif event.keycode == KEY_BACKSPACE:
			_type(_typed.left(-1))
		elif event.keycode == KEY_ESCAPE and not event.echo:
			_pad.hide()
		return
	if race == null or _results.visible or _pause_panel.visible:
		return
	if event is InputEventKey and event.physical_keycode == KEY_SPACE and event.pressed and not event.echo:
		_tap_pending = true
	if event is InputEventScreenTouch:
		if _pause_button.visible and event.pressed and _pause_button.get_global_rect().grow(6).has_point(event.position):
			return
		if _trial_actions.visible and _trial_actions.get_global_rect().grow(6).has_point(event.position) and event.pressed:
			return
		var size := get_viewport().get_visible_rect().size
		if not event.pressed or event.canceled:
			_held.erase(event.index)
			if event.index == _steer_touch:
				_steer_touch = -1
				_pull_down = false
				_touch_steer = 0.0
		elif (event.position.x < size.x / 2.0) != _controls.left:
			if _steer_touch < 0:
				_steer_touch = event.index
				_steer_anchor = event.position.x
				_anchor_y = event.position.y
		else:
			var what := "drift"
			for name in ["brake", "item"]:
				if _buttons[name].visible and _buttons[name].get_global_rect().grow(8.0).has_point(event.position):
					what = name
			_held[event.index] = what
			if what == "drift":
				_tap_pending = true
	elif event is InputEventScreenDrag and event.index == _steer_touch:
		var gain: float = [.75, 1.0, 1.38][_controls.sensitivity]
		var delta_x: float = event.position.x - _steer_anchor
		var reach := 4.0 + C.STEER_REACH/gain
		# Follow excess travel so countersteering works immediately after
		# a long drag. Use the vertical axis only for the backflip gesture.
		_steer_anchor = clampf(_steer_anchor,event.position.x-reach,event.position.x+reach)
		if not kart.ramped:
			_anchor_y = event.position.y
		_pull_down = event.position.y - _anchor_y > 46.0
		var u := clampf((absf(delta_x)-4.0) * gain / C.STEER_REACH, 0.0, 1.0)
		_touch_steer = signf(delta_x) * u * (.64 + .36*u)
