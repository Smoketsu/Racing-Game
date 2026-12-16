extends "res://scripts/racecraft.gd"
## Experimental Kitchen driver. Only the headless comparison installs this.
## Bit 1 tests item timing. Bit 2 tests counterpasses and last-lap pressure.
var mode := 0
var _held := ""
var _picked := 0.0
var _evaluate := 0.0
var _rival
var _until := 0.0
var _retry := 0.0
var memories := 0
var answers := 0
var late := 0


func remember(other, time: float) -> void:
	if other == _rival and time < _until:
		return
	_rival = other
	_until = time + (10.0 if cat in ["void","oreo"] else 6.0)
	memories += 1


func plan(k, grid: Array, time: float) -> void:
	var final_lap: bool = k.progress >= (C.LAPS-1)*k.track.samples.size()
	if mode==5:
		# Small follow-up experiment, retaining the usual random delay.
		if k.item in ["catnip","zoomies"] and (k.boost_time>.30 or k.stun_time>0):
			k.item_timer = maxf(k.item_timer,.10)
	elif mode & 1:
		_timing(k,grid,time,final_lap)
	var deciding: bool = time>=_next
	super.plan(k,grid,time)
	if not (mode & 2) or not deciding or time<_retry or time<_hold or brake:
		return
	if k.branch>=0 or k.offroad or k.y!=0 or k.vy!=0 or k.stun_time>0 or k.speed<25 or k.passing.window>0:
		return
	if time>=_until:
		_rival = null
	if not final_lap and not _rival:
		return
	# Only reconsider a clear approach. Respect the existing pass, space
	# reserved for an overlapping kart, and the ramp/shortcut approach.
	var n: int = k.track.samples.size()
	for j in k.track.jumps:
		if posmod(j-k.track_index,n)<23:
			return
	for b in k.track.branches:
		if posmod(b.from-k.track_index,n)<C.BOT_PAD_AHEAD:
			return
	var s: Dictionary = k.track.samples[k.track_index]
	var next: Dictionary = k.track.samples[(k.track_index+14)%n]
	var turn: float = next.tx*s.tz-next.tz*s.tx
	if absf(turn)>.44:
		return
	var target = null
	var gap := 30.0
	for p in _traffic:
		if p.gap<5.0 or p.gap>=gap or p.kart.offroad or absf(p.side-k.lateral)>10:
			continue
		if p.kart==_rival or final_lap:
			target = p.kart
			gap = p.gap
	if not target:
		return
	var closing: float = k.speed-target.speed
	var attack: bool = cat=="oreo" or (cat=="mochi" and k.boost_time>0)
	var room: float = k.track.width*.5-5
	var choice := INF
	# Oreo takes an open flank sooner. Void wants the tow. The other
	# drivers attack a weak exit or close the distance before pulling out.
	if closing>1.0 and (attack or gap<19) and (cat!="void" or closing>6.0):
		choice = _pass_lane(k,target,clampf(turn*3,-1,1),room)
	elif closing>=-2 and gap>10+maxf(0,closing)*1.35 and k.boost_time<=0 and k.draft_lock<=0 and absf(turn)<.22:
		var wake := clampf(target.lateral,-room,room)
		if _open(k,wake,target):
			choice = wake
	if choice==INF or absf(choice-line)<1.0:
		return
	if target==_rival:
		answers += 1
		_rival = null
	if final_lap:
		late += 1
	line = choice
	move = "Passing" if absf(choice-target.lateral)>4 else "Drafting"
	if move=="Passing":
		_hold = time+.85
	_retry = time+1.1


func _timing(k, grid: Array, time: float, final_lap: bool) -> void:
	if k.item!=_held:
		_held = k.item
		_picked = time
		_evaluate = time+.35
	if _held=="":
		return
	# Keep the ordinary item input path. A timer of zero asks the game
	# to use the held item on this tick. No roll or inventory changes.
	k.item_timer = .25
	if time<_evaluate:
		return
	_evaluate = time+.10
	var age := time-_picked
	var remaining: float = (C.LAPS*k.track.samples.size()-k.progress)*C.SAMPLE_SPACING
	var impatient := cat=="oreo" or final_lap
	var deadline := 4.6 if impatient else (7.5 if cat=="void" else 6.2)
	if remaining<80 or age>=deadline:
		k.item_timer = 0
	elif k.stun_time<=0 and k.y<1 and k.vy<=0 and _opportunity(k,grid,age):
		k.item_timer = 0


func _opportunity(k, grid: Array, age: float) -> bool:
	match k.item:
		"zoomies": return k.boost_time<.25 or k.offroad
		"catnip": return k.boost_time<.12 and not k.offroad and absf(k.steer)<.35 and k.drift_dir==0
		"boxfort": return k.shield_time<.3 and (age>1.4 or k.place>=4)
	var forward := Vector2(sin(k.heading),cos(k.heading))
	for o in grid:
		if o==k or o.finish_time>=0 or o.shield_time>0 or o.zoomies_time>0:
			continue
		var offset := Vector2(o.x-k.x,o.z-k.z)
		if k.item=="laser":
			if o.place==k.place-1 and o.laser_time<=0 and (absf(o.steer)>.33 or o.drift_dir!=0):
				return true
			continue
		if k.branch!=o.branch or o.y>1:
			continue
		if k.item=="spray":
			if o.place<k.place and o.slow_time<=0 and offset.length()<C.SPRAY_RANGE:
				return true
			continue
		var ahead := offset.dot(forward)
		var velocity: Vector2 = Vector2(sin(o.travel),cos(o.travel))*o.speed
		if k.item=="yarn" and ahead>3 and ahead<40 and o.stun_time<=0:
			var lead := (ahead-C.DROP_DISTANCE)/maxf(1,C.YARN_SPEED-forward.dot(velocity))
			if lead>=0 and lead<.85 and absf(forward.cross(offset+velocity*lead))<C.HAZARD_RADIUS:
				return true
		if k.item in ["hairball","cucumber"] and ahead < -3 and ahead > -30:
			var delay := (-ahead-C.DROP_DISTANCE)/maxf(1,forward.dot(velocity))
			if delay>=0 and delay<.65 and absf(forward.cross(offset+velocity*delay))<C.HAZARD_RADIUS:
				return true
	return false
