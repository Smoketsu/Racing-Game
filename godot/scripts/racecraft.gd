extends RefCounted
## Kitchen opponents. Read the grid before anyone moves, then ask the normal
## autopilot for steering, drift and brake inputs. No writes to kart physics.
const C = preload("res://scripts/config.gd")
const STYLES := {
	"nardy": "All-rounder", "oreo": "Aggressive passer", "patches": "Precision drifter",
	"smokey": "Defender", "miso": "Heavyweight", "biscuit": "Shortcut hunter",
	"mochi": "Boost chainer", "void": "Patient drafter"
}
const CLEARANCE := 2.0*C.KART_RADIUS + 1.3
# Experimental flags, zero by default. Only selected solo Kitchen bots receive them.
const TOAST := 1
const CUPBOARD := 2
const MERGE := 4
const ADVANCED := 8
var experiment := 0

func route_enabled(b: Dictionary) -> bool:
	return (b.label == "Toast Express" and (experiment & TOAST) != 0) or (b.label == "Cupboard Cut" and (experiment & CUPBOARD) != 0)

# A branch driver yields to main-road traffic only when arrival windows overlap.
# A main-road kart keeps its line; no artificial speed or physical displacement.
func merge_brake(k, grid: Array) -> bool:
	if (experiment & MERGE) == 0 or k.branch < 0 or k.speed < 28.0 or k.y != 0:
		return false
	var b: Dictionary = k.track.branches[k.branch]
	if not route_enabled(b):
		return false
	var remaining: float = (b.samples.size()-k.branch_at)*C.SAMPLE_SPACING
	var eta := remaining/maxf(k.speed,1.0)
	if eta > 1.25:
		return false
	for other in grid:
		if other == k or other.branch >= 0 or other.finish_time >= 0 or absf(other.y-k.y)>1.5 or other.speed < 10:
			continue
		var d: int = b.to-other.track_index
		if d < -2 or d > 24:
			continue
		# Observe physical lane at the merge, not the unrelated branch lateral.
		var target: Dictionary = k.track.samples[b.to]
		var other_lane: float = (other.x-target.x)*target.nx+(other.z-target.z)*target.nz
		if absf(other_lane)>7.0:
			continue
		var arrival: float = maxf(0.,d*C.SAMPLE_SPACING)/other.speed
		if arrival <= eta+.18 and arrival >= eta-.65:
			return true
	return false

var yielding := false
var cat: String
var style: String
var line := 0.0
var brake := false
var move := ""
var drift_angle := C.BOT_DRIFT_ANGLE
var _next := 0.0
var _hold := 0.0
var _traffic: Array = []


func _init(id: String) -> void:
	cat = id
	style = STYLES.get(id,"All-rounder")
	match cat:
		"patches": drift_angle = .102
		"mochi": drift_angle = .12
		"miso": drift_angle = .21


func takes(lap: int, route: int) -> bool:
	match cat:
		"biscuit": return true
		"miso": return false
		"void": return lap >= 2 or route == 0
		"oreo": return (route+lap)%3 != 0
		"mochi": return route != 1
	return (lap+route+C.CATS.find(cat))%2 == 0


func _scan(k, grid: Array, road: Dictionary) -> void:
	_traffic.clear()
	var n: int = k.track.samples.size()
	for other in grid:
		if other == k or other.finish_time >= 0 or other.branch != k.branch or absf(other.y-k.y)>1.5:
			continue
		if absi(wrapi(other.track_index-k.track_index,-n/2,n/2)) > 12:
			continue
		var gap: float = (other.x-k.x)*road.tx + (other.z-k.z)*road.tz
		if gap < -22 or gap > 36:
			continue
		var s: Dictionary = k.track.samples[other.track_index]
		var slide: float = other.speed*(sin(other.travel)*s.nx+cos(other.travel)*s.nz)
		_traffic.append({"kart":other,"gap":gap,"future":gap+(other.speed-k.speed)*.55,
				"side":other.lateral+clampf(slide*.36,-3,3)})


## Test both the destination and the space swept getting there. A faster
## kart arriving from behind owns its lane even if it's still out of view.
func _open(k, lane: float, leader = null) -> bool:
	for p in _traffic:
		if maxf(p.gap,p.future)<-5 or minf(p.gap,p.future)>15:
			continue
		if p.kart == leader:
			continue
		if absf(lane-p.side)<CLEARANCE or absf(lane-p.kart.lateral)<CLEARANCE:
			return false
		if minf(p.gap,p.future)<5 and (k.lateral-p.side)*(lane-p.side)<0:
			return false
	return true


func _pass_lane(k, rival, bend: float, limit: float) -> float:
	var best := INF
	var cost := INF
	for side in [-1.0,1.0]:
		var lane := clampf(rival.lateral + side*8.0,-limit,limit)
		if absf(lane-rival.lateral)<CLEARANCE or not _open(k,lane,rival):
			continue
		# Avoid crossing behind a kart when there's already space on our side.
		var score: float = absf(lane-k.lateral) + absf(lane)*.23 - side*bend*3.0
		if score < cost:
			cost = score
			best = lane
	return best


func plan(k, grid: Array, time: float) -> void:
	yielding = merge_brake(k,grid)
	if time < _next and (k.passing.window <= 0 or move == "Passing"):
		return
	_next = time + .095
	brake = false
	if k.branch >= 0 or k.offroad or k.stun_time > 0 or k.y > 0 or k.vy != 0:
		_hold = 0
		line = k.lane*.44 if not k.offroad else 0.0
		move = ""
		return
	# Hold the two starting files until there's enough speed to pull out.
	if time < 2.6 and k.passing.window <= 0 and k.speed < 36:
		line = k.lateral
		return
	var path: Array = k.track.samples
	var s: Dictionary = path[k.track_index]
	var near: Dictionary = path[(k.track_index+10)%path.size()]
	var far: Dictionary = path[(k.track_index+21)%path.size()]
	var bend := clampf((near.tx*s.tz-near.tz*s.tx)*2.5+(far.tx*near.tz-far.tz*near.tx),-1,1)
	var limit: float = k.track.width*.5 - 5.0 - 3.5*absf(bend)
	_scan(k,grid,s)
	var front = null
	var gap := INF
	var threat := false
	for p in _traffic:
		if p.gap < -5 and p.gap > -20 and p.future > p.gap:
			threat = true
		if p.gap > 2 and p.gap < gap and absf(p.kart.lateral-k.lateral)<(7.5 if p.gap>12 else 4.7):
			front = p.kart
			gap = p.gap
	if time < _hold and _open(k,line) and (k.passing.window<=0 or move=="Passing"):
		# A stalled or spinning kart can enter the path mid-manoeuvre.
		if front and gap < 4.5 + maxf(0,k.speed-front.speed)*.30 and absf(k.lateral-front.lateral)<3:
			brake = true
		return
	# Let an overlapping rival keep their strip of road all the way past.
	for p in _traffic:
		var separation: float = k.lateral-p.kart.lateral
		if absf(p.gap)<4.0 and absf(separation)<6.0 and absf(separation)>.2:
			var space := clampf(p.kart.lateral+signf(separation)*6.5,-limit,limit)
			if _open(k,space):
				line = space
				_hold = time+.42
				move = "Alongside"
				return
	_hold = 0
	move = ""
	var home: float = k.lane*.55 + bend*2.0
	if cat == "miso":
		home = k.lane*.28
	if cat == "patches":
		home = k.lane*.35 + bend*6.5
	line = home if _open(k,home) else k.lateral
	if k.speed < 16:
		return
	if k.passing.window > 0 and k.passing.target:
		front = k.passing.target
		gap = (front.x-k.x)*s.tx+(front.z-k.z)*s.tz
	if front == null:
		if cat == "smokey" and threat and absf(bend)>.25:
			var inside := signf(bend)*6.0
			if _open(k,inside):
				line = inside
				move = "Defending"
				_hold = time+.85
		return
	var closing: float = k.speed-front.speed
	var charging: bool = k.passing.window<=0 and k.draft_lock<=0 and k.boost_time<=0
	var patience := 1.35 if cat=="void" else (.55 if cat=="oreo" else 1.0)
	var room: float = gap - maxf(0,closing)*(maxf(0,C.DRAFT_SECONDS-k.draft)+.48)
	if charging and room>5.25 and closing<7*patience and front.speed>=20 and not front.offroad and gap<26+6*patience and absf(bend)<.8:
		# Pull into the wake only when there's space to finish the charge.
		var wake := clampf(front.lateral,-limit,limit)
		if absf(k.lateral-wake)<2.0 and absf(bend)<.18:
			wake = k.lateral
		if _open(k,wake,front):
			move = "Drafting"
			line = wake
			return
	if k.passing.window<=0 and absf(k.lateral-front.lateral)>4.7:
		return
	if (closing<=1.5 and k.passing.window<=0 and gap>10) or gap > 25 or (closing < -1 and gap>9 and k.passing.window<=0):
		return
	var lane := _pass_lane(k,front,bend,limit)
	if lane != INF:
		line = lane
		move = "Passing"
		_hold = time + (1.3 if cat=="oreo" else 1.0)
	elif gap < 5.5 + maxf(0,closing)*.55:
		move = "Waiting"
		line = k.lateral
		brake = true
