extends RefCounted
## A single kart's draft. Track the actual rival through charge,
## release and overtake. No charge or pass credit transfers to another kart.
const C = preload("res://scripts/config.gd")
const WINDOW := .65
const SOFT_BOOST := .22
var instant := false
var target
var window := 0.0
var charges := 0
var shots := 0
var assists := 0
var passes := 0
var rear_hits := 0
var _branch := -1
var _offset := 0.0
var _steered := 0.0
var _chasing := false
var _bot_lane := 0.0
var _bot_hold := 0.0


func clear(k) -> void:
	k.draft = 0.0
	target = null
	window = 0.0
	_chasing = false
	_bot_hold = 0.0


func contact(k, other) -> void:
	if target == other and (window > 0.0 or _chasing):
		var delta := Vector2(other.x-k.x, other.z-k.z)
		if delta.dot(Vector2(sin(k.travel),cos(k.travel))) > C.KART_RADIUS:
			rear_hits += 1
	clear(k)


func _fire(k, full: bool) -> void:
	window = 0.0
	k.draft_lock = 2.25
	if full and not instant:
		k.earn_boost(C.DRAFT_BOOST)
	else:
		k.boost_time = C.DRAFT_BOOST if full else SOFT_BOOST
	k.draft_boosts += 1
	_chasing = true
	if not full:
		assists += 1
	elif not instant:
		shots += 1
		_bot_hold = .75


func bot_lane(normal: float) -> float:
	return _bot_lane if window > 0.0 or _bot_hold > 0.0 else normal


func _eligible(k, rival) -> bool:
	return rival != k and rival.branch == k.branch and rival.y == 0.0 and rival.vy == 0.0 \
		and not rival.offroad and rival.finish_time < 0.0 and rival.speed >= 20.0


## Called after all karts move, so the two positions are from the same tick.
func step(k, grid: Array, dt: float) -> void:
	k.draft_lock = maxf(0.0, k.draft_lock-dt)
	_bot_hold = maxf(0.0, _bot_hold-dt)
	if k.y != 0 or k.vy != 0 or k.offroad or k.speed < 23.0 or k.stun_time > 0 or k.impact > 0 or k.finish_time >= 0:
		clear(k)
		return
	if target != null and (k.branch != _branch or not _eligible(k,target)):
		clear(k)
		return
	if _chasing:
		var gap := Vector2(target.x-k.x, target.z-k.z)
		var ahead := gap.dot(Vector2(sin(target.travel),cos(target.travel)))
		if ahead < -C.KART_LENGTH and k.progress > target.progress:
			passes += 1
			_chasing = false
		elif k.draft_lock <= 0:
			clear(k)
		return
	if k.draft_lock > 0.0 or k.boost_time > 0.0:
		if window > 0 or k.boost_time > 0:
			clear(k)
		return
	if window > 0:
		var forward := Vector2(sin(target.travel),cos(target.travel))
		var gap := Vector2(target.x-k.x,target.z-k.z)
		var ahead := forward.dot(gap)
		var lateral := -forward.cross(gap)
		if ahead <= 0.0 or ahead > 30.0 or cos(target.travel-k.travel) < .75:
			clear(k)
			return
		var sideways := sin(target.travel-k.travel)*float(k.speed)
		if absf(k.steer) > .24 and k.steer*sideways > 0.0:
			_steered = signf(k.steer)
		# Require a real lane change. Allow a short lead for tyre slip when
		# there's space ahead, so straightening the wheel doesn't cancel it.
		var lead := clampf((ahead-3.0)/24.0,0.0,.18)
		var clear_lane := (lateral+sideways*lead)*_steered >= maxf(2*C.KART_RADIUS,2.0+ahead*.088)
		if clear_lane and lateral*_steered >= C.KART_RADIUS and (lateral-_offset)*_steered > 1.0:
			_fire(k,true)
			return
		window = maxf(0.0,window-dt)
		if window < .00001:
			_fire(k,false)
		return
	var closest = null
	var nearest := INF
	for rival in grid:
		if not _eligible(k,rival) or cos(rival.travel-k.travel) < .91:
			continue
		var gap := Vector2(rival.x-k.x,rival.z-k.z)
		var forward := Vector2(sin(rival.travel),cos(rival.travel))
		var ahead := forward.dot(gap)
		if gap.length_squared() <= 26.0*26.0 and ahead > 3.15 and ahead < nearest and absf(forward.cross(gap)) < 2.0+ahead*.088:
			closest = rival
			nearest = ahead
	if closest == null:
		k.draft = maxf(0.0,k.draft-dt*2.6)
		if k.draft == 0.0:
			target = null
		return
	if closest != target:
		k.draft = 0.0
		target = closest
		_branch = k.branch
	k.draft += dt
	if k.draft < C.DRAFT_SECONDS:
		return
	k.draft = 0.0
	charges += 1
	if instant:
		_fire(k,true)
		return
	window = WINDOW
	_steered = 0.0
	_offset = -Vector2(sin(target.travel),cos(target.travel)).cross(Vector2(target.x-k.x,target.z-k.z))
	# Bots choose the roomier side and must still earn the same separation.
	var half: float = (k.track.width if k.branch < 0 else k.track.branches[k.branch].width)*.5
	var side := 1.0 if target.lateral < 0 else -1.0
	_bot_lane = clampf(target.lateral + side*8.0, -half+2.0, half-2.0)
