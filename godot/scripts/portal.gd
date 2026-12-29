extends Node
## Connects the game to the website that hosts it (CrazyGames). tools/portal/crazygames.html defines
## window.nardyPortal; without it, as on GitHub Pages or the desktop, every function here does nothing.

signal site_muted(on: bool)  ## the site's own sound switch changed; on = silence the game

var active := false  ## whether the game runs on a portal
var _js  ## window.nardyPortal, or null
var _playing := false  ## what the site was last told about gameplay
var _on_mute  ## JavaScript callback for the site's sound switch; kept here so it is not freed
var _on_ad  ## the same for an advert's progress
var _after_ad := Callable()  ## what to do once the advert is over


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("web"):
		return
	_js = JavaScriptBridge.get_interface("nardyPortal")
	active = _js != null
	if active:
		_on_mute = JavaScriptBridge.create_callback(func(args: Array) -> void: site_muted.emit(bool(args[0])))
		_js.onMute = _on_mute
		_on_ad = JavaScriptBridge.create_callback(func(args: Array) -> void: _ad_step(str(args[0])))


## Whether the site wants silence right now.
func muted() -> bool:
	return active and bool(_js.muted())


## Tells the site when play starts and stops. Safe to call every frame: only changes are sent.
func set_playing(on: bool) -> void:
	if active and on != _playing:
		_js.playing(on)
	_playing = on


## Marks a big moment, such as a win.
func cheer() -> void:
	if active:
		_js.cheer()


## Copies a save file (path, under user://) from the player's site account, if it holds one.
func restore(path: String) -> void:
	if not active:
		return
	var text = _js.load(path.get_file())  # the file's contents, or "" if the site has none
	if text is String and text != "":
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(text)


## Copies a save file (path, under user://) to the player's site account.
func store(path: String) -> void:
	if active:
		_js.save(path.get_file(), FileAccess.get_file_as_string(path))


## Offers the site a break for an advert, then runs `then`. The site decides whether one is shown.
func ad_break(then: Callable) -> void:
	if not active:
		then.call()
		return
	if _after_ad.is_valid():
		return  # a second click while the first is being answered
	_after_ad = then
	set_playing(false)
	get_tree().paused = true  # nothing can be clicked until the site answers
	_js.ad(_on_ad)


## step - "started" when an advert begins, "done" when it is over or there was none.
func _ad_step(step: String) -> void:
	if step == "started":
		AudioServer.set_bus_volume_db(0, -80.0)
		return
	get_tree().paused = false
	AudioServer.set_bus_volume_db(0, 0.0)
	var then := _after_ad
	_after_ad = Callable()
	if then.is_valid():
		then.call()
