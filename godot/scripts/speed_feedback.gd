extends RefCounted
## Rush. Only the controlled kart gets extra geometry and audio.
const C = preload("res://scripts/config.gd")
const COLOURS := [Color.WHITE, Color("5affea"), Color("ffae38"), Color("dc8aff")]
const MARGIN := 1.65
enum Surface { AIR, TILE, TOAST, WOOD, METAL, SHOULDER, FABRIC, GRASS }
const DUST := [Color.WHITE,Color("b1edff"),Color("ffbb64"),Color("d79658"),Color("c6f6ff"),Color("d3b187"),Color("e3cff8"),Color("bcdf70")]
const FLOORS := {
	"kitchen": [Surface.TILE, Surface.TOAST, Surface.WOOD, Surface.METAL],
	"living": [Surface.FABRIC, Surface.FABRIC, Surface.METAL, Surface.WOOD],
	"bath": [Surface.TILE, Surface.METAL, Surface.TILE, Surface.TILE],
	"bedroom": [Surface.FABRIC, Surface.FABRIC, Surface.FABRIC, Surface.WOOD],
	"cafe": [Surface.WOOD, Surface.METAL, Surface.TILE, Surface.WOOD],
	"backyard": [Surface.GRASS, Surface.WOOD, Surface.WOOD, Surface.WOOD],
	"attic": [Surface.WOOD, Surface.WOOD, Surface.WOOD, Surface.WOOD],
	"laundry": [Surface.FABRIC, Surface.METAL, Surface.WOOD, Surface.FABRIC],
	"petstore": [Surface.TILE, Surface.TILE, Surface.WOOD, Surface.METAL],
	"vet": [Surface.TILE, Surface.METAL, Surface.WOOD, Surface.METAL],
	"salon": [Surface.WOOD, Surface.METAL, Surface.TILE, Surface.WOOD],
	"alley": [Surface.TILE, Surface.METAL, Surface.METAL, Surface.METAL]
}
var road := Surface.TILE
var voice := 1.0
var misses := 0
var pulse := 0.0
var pull := 0.0
var flow := 0.0
var overdrive := 0.0
var travel_phase := 0.0
var kick := 0.0
var _level := 0
var lean := 0.0
var hit_floor := 0.0
var _watch := {}
var _lock := 0.0
var _branch := -1
var _clock := 0.0
var _jets: Array[MeshInstance3D] = []
var _grit: CPUParticles3D
var _trail: CPUParticles3D


func surface(k) -> Surface:
	if k.y != 0 or k.vy != 0:
		return Surface.AIR
	if k.offroad:
		return Surface.SHOULDER
	var surfaces: Array = FLOORS.get(k.track.room_id, [])
	var route: int = k.branch+1
	return surfaces[route] if route < surfaces.size() else Surface.TILE


func cancel() -> void:
	_watch.clear()
	_lock = .45


## Use the closest point between frames so a 20 fps pass can't skip the
## collision radius. Require an approach, a narrow gap and full clearance.
func _sample(k, id: int, gap: Vector2, forward: Vector2, radius: float) -> bool:
	var ahead := forward.dot(gap)
	if gap.length_squared() > 30.0*30.0:
		_watch.erase(id)
		return false
	var state: Dictionary = _watch.get(id,{})
	if state.is_empty():
		if ahead > radius:
			_watch[id] = {"gap":gap, "min_gap":INF}
		return false
	var segment: Vector2 = gap-state.gap
	var fraction := clampf(-segment.dot(state.gap)/maxf(.00001,segment.length_squared()),0.0,1.0)
	var separation := (gap-segment*(1.0-fraction)).length()-radius
	state.min_gap = minf(state.min_gap,separation)
	state.gap = gap
	if state.min_gap <= 0:
		_watch.erase(id)
		return false
	if ahead >= -maxf(C.KART_LENGTH,radius):
		return false
	_watch.erase(id)
	if state.min_gap > MARGIN:
		return false
	_reward(k)
	return true


func _reward(k) -> void:
	misses += 1
	_lock = 1.2
	_watch.clear()
	pulse = 1.0
	k.chain.close_pass()


## Kitchen has moving safe lanes through two timed burners. Require
## entering at the front, staying inside the gap for every hot tick and
## clearing the far edge. Clipping the heat while shielded still invalidates the run.
func _burner(k, id: int, h: Dictionary, time: float) -> bool:
	var offset := posmod(k.track_index-h.index,k.track.samples.size())
	if offset<h.length:
		if not _watch.has(id):
			if offset>1:
				return false
			_watch[id] = {"min_gap":INF}
		if k.track.zone_on(h,time):
			var distance := C.SAFE_HALF-absf(k.lateral-k.track.clear_lane(h,time))
			_watch[id].min_gap = minf(distance,_watch[id].min_gap)
	elif _watch.has(id):
		var closest: float = _watch[id].min_gap
		_watch.erase(id)
		if offset<=h.length+1 and closest>0 and closest<=.85:
			_reward(k)
			return true
	return false


func update(k, grid: Array, time: float, dt: float) -> void:
	road = surface(k)
	voice = k.profile.get("voice",1.0)
	pulse = maxf(0.0,pulse-dt*1.4)
	_lock = maxf(0.0,_lock-dt)
	if _branch != k.branch:
		_branch = k.branch
		_watch.clear()
	if _lock>0 or k.speed<33 or k.stun_time>0 or k.impact>0 or k.finish_time>=0 or k.chain.item_left>0 or road in [Surface.AIR,Surface.SHOULDER]:
		_watch.clear()
		return
	var forward := Vector2(sin(k.travel),cos(k.travel))
	var pos := Vector2(k.x,k.z)
	for i in grid.size():
		var rival = grid[i]
		if rival==k or rival.branch!=k.branch or rival.y!=0 or rival.vy!=0 or rival.offroad or rival.finish_time>=0 or cos(rival.travel-k.travel)<.75:
			_watch.erase(i)
			continue
		if _sample(k,i,Vector2(rival.x,rival.z)-pos,forward,2*C.KART_RADIUS):
			return
	if k.branch < 0:
		for i in k.track.hazards.size():
			var h: Dictionary = k.track.hazards[i]
			if h.is_zone:
				if _burner(k,-1-i,h,time):
					return
			elif _sample(k,-1-i,k.track.mover_at(h,time)-pos,forward,h.size*.5+1.0):
				return


func attach(k) -> void:
	# Nested, unlit exhaust cones and a short shower of embers. All
	# particles and meshes are allocated once for the local player.
	for side in [-1,1]:
		for inner in [false,true]:
			var mesh := CylinderMesh.new()
			mesh.radial_segments = 8
			mesh.rings = 1
			mesh.top_radius = .02
			mesh.bottom_radius = .15 if inner else .26
			mesh.height = 1.0
			var jet: MeshInstance3D = k._part(mesh,Color.WHITE,k._body)
			jet.rotation.x = -PI*.5
			jet.position = Vector3(side*.91,.75,-1.62)
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not inner:
				mesh.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_jets.append(jet)
	_trail = k._smoke.duplicate()
	_trail.local_coords = true
	_trail.amount = 22
	_trail.lifetime = .24
	_trail.emission_box_extents = Vector3(1.15,.2,.15)
	_trail.position.y = .74
	_trail.direction = Vector3(0,.12,-1)
	_trail.spread = 18
	_trail.scale_amount_min = .10
	_trail.scale_amount_max = .32
	k._body.add_child(_trail)
	_grit = k._smoke.duplicate()
	_grit.amount = 10
	_grit.lifetime = .16
	_grit.scale_amount_min = .14
	_grit.scale_amount_max = .42
	_grit.gravity = Vector3(0,-14,0)
	_grit.initial_velocity_min = 2
	_grit.initial_velocity_max = 5
	_grit.position.y = .1
	k.add_child(_grit)


## Travel distance drives the peripheral streaks. Keep speed above the
## normal limit visible even after a boost ends and the kart is coasting.
func motion(speed: float, level: int, dt: float) -> void:
	var ratio := maxf(0.0, speed / C.MAX_SPEED)
	flow = smoothstep(.42, 1.36, ratio)
	overdrive = smoothstep(1.0, 1.39, ratio)
	travel_phase = fposmod(travel_phase + maxf(0.0, speed)*dt/20.0, 1.0)
	kick *= exp(-6.0*dt)
	if level > _level:
		kick = 1.0
	_level = level


func draw(k, dt: float, landed: bool, descent: float) -> void:
	_clock += dt
	var grounded := road!=Surface.AIR
	var level := maxi(1,k.chain.count) if k.boost_time>0 else 0
	motion(k.speed, level, dt)
	var pace := clampf(k.speed/C.MAX_SPEED,0,1)
	var slip := clampf(wrapf(k.heading-k.travel,-PI,PI)*2.0,-.8,.8)
	var weight := clampf(k.steer*.70-slip*.50,-1,1)*pace if grounded else 0.0
	lean = lerpf(lean,weight,1-exp(-7*dt))
	pull = lerpf(pull,level/3.0,1-exp(-6*dt))
	hit_floor *= exp(-9.0*dt)
	if landed:
		hit_floor = clampf(-descent/27.0,0.0,1.0)
		k._puff.color = DUST[road]
	# Keep all four wheels on the ground while the sprung mass rolls.
	k._body.rotation.z -= k.steer*C.BODY_ROLL
	k._chassis.rotation.z = lean*.126*k.profile.get("roll",1.0)
	k._chassis.position.y = maxf(-.21,k._chassis.position.y-.055*hit_floor)
	k._rider.rotation.z = lerpf(k._rider.rotation.z,-lean*.46,1.0-exp(-5*dt))
	k._flame.visible = false
	var colour: Color = COLOURS[level]
	for i in _jets.size():
		var jet := _jets[i]
		jet.visible = level>0
		if level==0:
			continue
		var inner := i%2==1
		var length := (.84+level*.60+.16*sin(_clock*42.0+floori(i/2.0)*2.3))*(.72 if inner else 1.0)
		length *= k.profile.get("jet_length",1.0)
		var width: float = (1.0+level*.12)*k.profile.get("jet_width",1.0)
		jet.position.z = -1.58-length*.5
		jet.scale = Vector3(width,length,width)
		jet.mesh.material.albedo_color = colour.lightened(.8) if inner else Color(colour,.82)
	_trail.emitting = level>0
	_trail.color = colour
	_trail.initial_velocity_max = 8+level*4
	_trail.initial_velocity_min = 6+level*2
	_grit.emitting = grounded and k.speed>15 and (road!=Surface.TILE or absf(lean)>.55)
	_grit.color = DUST[road]
	if level>0 and k.drift_dir==0:
		k._smoke.color = colour
		k._smoke.scale_amount_max = .58+level*.11
