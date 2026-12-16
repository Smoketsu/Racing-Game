extends SceneTree
## Offline Kitchen comparison. Example from godot/:
## godot --headless -s tests/catchup_grid.gd -- 12 full 0 24 20
const Config = preload("res://scripts/config.gd")
const Race = preload("res://scripts/race.gd")
const IDLE := {"steer":0.0,"brake":false,"drift":false}
# The first twelve reproduce the awareness study's current-AI controls.
const SEEDS := [91271,7288,35311,13379,9143,25651,8880,19026,10457,72219,21454,47301,
	27739,56648,19624,92220,77513,46002,28344,49113,31559,86949,5651,77345]


class DistanceRace extends "res://scripts/race.gd":
	var cap := .12
	var reference := 0.0

	func step(mine: Dictionary, dt: float) -> void:
		# Use the same pre-movement leader for every grid slot. Once the
		# winner crosses, no post-finish autopilot can extend the gap.
		reference = -INF
		for k in karts:
			reference = maxf(reference,k.progress)
		reference = minf(reference,C.LAPS*track.samples.size())
		super.step(mine,dt)

	func catchup(k) -> float:
		var metres: float = (reference-k.progress)*C.SAMPLE_SPACING
		return cap*smoothstep(10.0,150.0,metres)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size()!=5 or a[0] not in ["8","12","16"] or a[1] not in ["full","pack"] or int(a[2])<0 or int(a[3])>SEEDS.size() or int(a[2])>=int(a[3]) or int(a[4])<20:
		printerr("Expected 8|12|16 full|pack first end fps")
		quit(2)
		return
	var track = load("res://tracks/kitchen.tscn").instantiate()
	track.build()
	for i in range(int(a[2]),int(a[3])):
		var row := simulate(track,int(a[0]),a[1],i,int(a[4]))
		print("RESULT ",JSON.stringify(row))
		if not row.finished:
			quit(1)
			return
	track.free()
	quit()


func simulate(track, cap: int, pace: String, index: int, fps: int) -> Dictionary:
	seed(SEEDS[index])
	var race = Race.new() if cap==8 else DistanceRace.new()
	if cap!=8:
		race.cap = float(cap)/100
	var id: String = Config.KARTS[index%Config.KARTS.size()]
	race.setup(track,"nardy",id,false)
	race.countdown = 0
	# Same player proxy and seven live Kitchen brains in all three arms.
	var player = race.karts[0]
	player.is_bot = true
	if pace=="pack":
		player.skill *= .91
	var n: int = track.samples.size()
	var dt := 1.0/fps
	var ahead := {}
	var touches := {}
	var row := {"pace":pace,"cap":cap,"fps":fps,"seed":SEEDS[index],"kart":id,"clean":0,"late":0,
		"near":0.0,"contacts":0,"off":0.0,"player_passes":0,"lead_lost":false,"finished":false}
	var observed := 0.0
	var last_lap := 0.0
	var last_near := 0.0
	var first = null
	var first_time := 0.0
	var second_time := 0.0
	while race.time<220 and race.karts.any(func(k):return k.finish_time<0):
		race.step(IDLE,dt)
		var nearby := false
		# Capture the actual time gap at the start of lap three.
		if second_time==0:
			for k in race.order:
				if k.progress>=2*n:
					if first==null:
						first = k
						first_time = race.time
					elif k!=first:
						second_time = race.time
						break
		for i in race.karts.size():
			var k = race.karts[i]
			if k.finish_time>=0:
				continue
			if k.offroad:
				row.off += dt
			for j in i:
				var o = race.karts[j]
				var key: int = i*8+j
				var delta := Vector2(k.x-o.x,k.z-o.z)
				if o.finish_time>=0 or delta.length_squared()>900:
					ahead.erase(key)
					continue
				if absf(k.y-o.y)<=1.5 and delta.length_squared()<9.01 and race._on_shelf(k)==race._on_shelf(o):
					if race.time-touches.get(key,-2.)>.5:
						row.contacts += 1
					touches[key] = race.time
					ahead.erase(key)
					continue
				if k.branch!=o.branch or absf(k.progress-o.progress)>12:
					ahead.erase(key)
					continue
				if j==0 and delta.length_squared()<625:
					nearby = true
				var s: Dictionary = track.samples[k.track_index] if k.branch<0 else track.branches[k.branch].samples[k.branch_at]
				var lead: float = delta.x*s.tx+delta.y*s.tz
				if absf(lead)>Config.KART_LENGTH:
					if ahead.get(key,lead)*lead<0:
						row.clean += 1
						if j==0: row.player_passes += 1
						if minf(k.progress,o.progress)>=2*n: row.late += 1
					ahead[key] = lead
		if race.time>=10 and player.finish_time<0:
			observed += dt
			if nearby: row.near += dt
			if player.progress>=2*n:
				last_lap += dt
				if nearby: last_near += dt
	row.finished = race.karts.all(func(k):return k.finish_time>=0)
	row.close = row.near/observed
	row.last_close = last_near/maxf(last_lap,dt)
	row.start_gap = second_time-first_time
	row.lead_lost = first!=race.order[0]
	row.gap = race.order[1].finish_time-race.order[0].finish_time
	row.spread = race.order[-1].finish_time-race.order[0].finish_time
	row.place = player.place
	row.player_time = player.finish_time
	row.winner = race.order[0].finish_time
	row.player_margin = race.order[1].finish_time-player.finish_time if player.place==1 else race.order[0].finish_time-player.finish_time
	race.free()
	return row
