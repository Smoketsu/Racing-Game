extends RefCounted
## Skill boosts for local drivers and bots. One launch, strip, touchdown or charged
## drift release is one event. Never multiply speed or acceleration.
const WINDOW := 1.05
const BONUS := [0.0, 0.0, .18, .30]
const CAP := 2.15
var window := WINDOW
var grace := 0.0
var item_left := 0.0
var count := 0
var best := 0
var links := 0
var bonus_time := 0.0
var left := 0.0
var carrying := false
var grip := 0.0
var _strip := -1
var _last_crossing := -INF
var _braking := 0.0


## A near miss opens a first link or gives more time
## to earn the next one. It never fires a boost on its own.
func close_pass() -> void:
	if count==0:
		count = 1
		best = maxi(best,1)
		left = window
	left += .35-grace
	grace = .35


func clear() -> void:
	grace = 0.0
	count = 0
	left = 0.0
	carrying = false
	grip = 0.0


func award(k, duration: float) -> void:
	var base := maxf(k.boost_time, duration)
	k.boost_time = base
	if item_left > 0 or k.finish_time >= 0 or k.stun_time > 0 or k.offroad or k.impact > 0 or _braking >= .15:
		clear()
		return
	grace = 0.0
	if count < 3:
		count += 1
		best = maxi(best, count)
		if count > 1:
			links += 1
			var extra := minf(BONUS[count], maxf(0.0, CAP-base))
			k.boost_time += extra
			bonus_time += extra
	left = window
	carrying = false


## Consecutive ticks on a strip still refresh its usual boost. Crossing
## its edge twice or reversing on the strip never grants another link.
func strip(k, id: int, duration: float) -> void:
	if k.speed > 0 and (id != _strip or k.progress-_last_crossing >= k.track.samples.size()*.9):
		_strip = id
		_last_crossing = k.progress
		award(k,duration)
	else:
		k.boost_time = maxf(k.boost_time,duration)


func advance(k, brake: bool, top: float, dt: float) -> void:
	item_left = maxf(0.0,item_left-dt)
	_braking = _braking+dt if brake else 0.0
	if k.offroad or k.impact > 0 or k.stun_time > 0 or _braking >= .15 or k.finish_time >= 0:
		clear()
		return
	if count == 0:
		return
	if k.boost_time > 0:
		left = window+grace
		carrying = false
		return
	# A smooth exit coasts longer. The steering itself is unchanged.
	var slip := absf(wrapf(k.heading-k.travel,-PI,PI))
	var scrub := maxf(smoothstep(.18,.85,absf(k.steer)),smoothstep(.06,.30,slip))
	grip = 1.0-scrub
	carrying = not brake and k.y==0 and k.vy==0 and k.speed_mult>=.95 and k.speed>top
	left -= dt*(1.0 + (.65*scrub if carrying else 0.0))
	if left <= .00001:
		clear()


func drag() -> float:
	return 1.0-.58*grip if carrying else 1.0
