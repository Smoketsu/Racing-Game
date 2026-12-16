extends RefCounted
## Session-only Kitchen comparisons. Use the same timing gates for both
## routes, but only compare runs on the same line in the same kart.
enum Mode { OFF, PRECISION, CLASSIC, SLINGSHOT, INSTANT, LANDING, STANDARD, CHAINS, BASELINE, RUSH, NORMAL }
const TITLES := ["", "Precision", "Classic", "Slingshot", "Instant", "Landing", "Basic", "Chains", "Baseline", "Rush", "Normal"]
const PAIR := [Mode.OFF, Mode.CLASSIC, Mode.PRECISION, Mode.INSTANT, Mode.SLINGSHOT, Mode.STANDARD, Mode.LANDING, Mode.BASELINE, Mode.CHAINS, Mode.NORMAL, Mode.RUSH]
var mode := Mode.OFF
var _best := {}
var _start := -1.0
var _lap := 0
var _shortcut := false
var _kart := ""
var sectors: Array[String] = []


func begin(setting: Mode, kart_id: String) -> void:
	mode = setting
	_kart = kart_id
	_lap = 0
	_start = -1.0
	_shortcut = false
	sectors.clear()


func other() -> Mode:
	return PAIR[mode]


func title(setting: Mode) -> String:
	return TITLES[setting]


func observe(k, time: float) -> String:
	if mode == Mode.OFF or k.finish_time >= 0.0:
		return ""
	var fork: Dictionary = k.track.branches[0]
	var at: float = k.progress - _lap * k.track.samples.size()
	if _start < 0.0 and at >= fork.from - 12:
		_start = time
	if _start < 0.0:
		return ""
	# Ignore a momentary overlap at either mouth of Toast Express.
	if at > fork.from + 12 and at < fork.to - 12 and k.branch == 0:
		_shortcut = true
	if at < fork.to + 8:
		return ""
	var route := "Toast Express" if _shortcut else "Main road"
	var elapsed := time - _start
	var key := _kart + "/" + route
	if not _best.has(key):
		_best[key] = {}
	var records: Dictionary = _best[key]
	records[mode] = minf(elapsed, records.get(mode, INF))
	var result := "%s   %.2f s" % [route, elapsed]
	if records.has(other()):
		result += "   %+.2f vs %s" % [elapsed - records[other()], title(other())]
	sectors.append(result)
	_start = -1.0
	_lap += 1
	_shortcut = false
	return result
