@tool
extends "res://scripts/room_art.gd"
## Countertop Circuit. Static details share the road mesh. Only the toast moves.
const AQUA := Color("23c9c1")
const CHERRY := Color("fa4068")
const CRUST := Color("b94b27")
const BREAD := Color("ffcb6a")
const CHROME := Color("bfdeed")


func build(track, surface: SurfaceTool, nodes: Array[Node3D]) -> void:
	super.build(track, surface, nodes)
	for b in t.branches:
		if b.lift > 0:
			_dish_rack(b)
	# The start straight passes between tall stacks of breakfast plates.
	for i in [12,22]:
		_at(t.samples[i])
		for side in [-1,1]:
			var x: float = side*(t.width*.5 + C.OFFROAD_MARGIN + 11)
			_box(x,-6,0,21,12,21,ink)
			for j in (7 if i==12 else 4):
				_plate(x, j*2.25, 10, AQUA if (j+side)%2 else CHERRY)


# Flared crockery with a cream lip, contrasting glaze and a recessed centre.
func _plate(x: float, y: float, r: float, glaze: Color) -> void:
	var profile := [Vector2(.58,0),Vector2(1,.20),Vector2(1,.25),Vector2(.68,.17),Vector2(0,.17)]
	var center := _v(x,y)
	for i in 20:
		var a := TAU*i/20
		var b := TAU*(i+1)/20
		var u := (across*cos(a) + ahead*sin(a))*r
		var v := (across*cos(b) + ahead*sin(b))*r
		for j in 4:
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j+1]
			var col: Color = [glaze.darkened(.17+.13*sin(a)), CREAM, glaze, CREAM][j]
			Art.quad(st,center+u*p.x+up*p.y*r,center+v*p.x+up*p.y*r,
				center+u*q.x+up*q.y*r,center+v*q.x+up*q.y*r,col)


func _jump(j: int) -> void:
	super._jump(j)
	# Glazed doughnut around the gold hoop, leaving the target unobstructed.
	across.y = 0
	ahead.y = 0
	var glaze := Color("ff6598") if j == t.jumps[0] else AQUA
	var radius: float = t.hoop_radius
	var segments := 72
	for i in segments:
		var a := TAU*i/segments
		var b := TAU*(i+1)/segments
		var u := across*cos(a)+up*sin(a)
		var v := across*cos(b)+up*sin(b)
		var o := origin + up*9
		var p := o+u*(radius+6.0+.6*sin(a*9))
		var q := o+v*(radius+6.0+.6*sin(b*9))
		Art.quad(st,o+u*(radius+1),o+v*(radius+1),p,q,glaze.lightened(.1*sin(a)))
		Art.quad(st,p,q,o+u*(radius+7),o+v*(radius+7),BREAD)
		Art.quad(st,o+u*(radius+7),o+v*(radius+7),o+u*(radius+7)+ahead*3,o+v*(radius+7)+ahead*3,CRUST)
		var center := o+u*(radius+3.6+sin(i*3.7))-ahead*.18
		var axis := (across*cos(i*2.2) + up*sin(i*2.2))*.87
		var normal := (up*cos(i*2.2) - across*sin(i*2.2))*.32
		var candy: Color = [CREAM, GOLD, INK, MINT][i%4]
		Art.quad(st,center-axis-normal,center+axis-normal,center-axis+normal,center+axis+normal,candy)


func _passage(b: Dictionary) -> void:
	super._passage(b)
	var w: float = b.width*.5+b.margin
	var m: int = b.samples.size()/2
	for i in range(m-5,m+5):
		for side in [-1,1]:
			for y in [2,6,10]:
				var x: float = side*(w-.2)
				var y0: float = y + i%2
				_strip(b.samples[i],b.samples[i+1], Vector2(x,y0), Vector2(x,y0+1.6),RED)
				_strip(b.samples[i],b.samples[i+1], Vector2(x-side*.05,y0+.5), Vector2(x-side*.05,y0+1.1),GOLD)
	_at(b.samples[m-5])
	_box(0,18.7,-2.7,23,5,.35,INK)
	_label("POP!",_v(0,18.8,-3),3.7)
	_at(b.samples[t.toaster+3])
	for side in [-1,1]:
		var x: float = side*(w+6)
		_box(x,2,0,12,5,9,RED)
		_box(x,4.6,0,12.4,.7,9.4,CHROME)
		_box(x,5,0,11,.15,5,INK)
		_toast(_v(x,5))


func _toast(pos: Vector3) -> void:
	var road := st
	var base := origin
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	origin = Vector3.ZERO
	_box(0,3,0,9,8,2,CRUST)
	_box(0,3,-1,8,7,.2,BREAD)
	for side in [-1,1]:
		_ring(side*2,7,-1,3.2,3.2,CRUST,0,PI)
		_ring(side*2,7,-1.12,2.65,2.65,BREAD,0,PI)
		_ring(side*1.7,4.3,-1.18,.46,.46,INK)
		_ring(side*2.55,3.55,-1.18,.38,.38,CHERRY)
	_ring(0,3.6,-1.2,1,.29,INK,PI,PI)
	var slice := MeshInstance3D.new()
	slice.mesh = st.commit()
	slice.position = pos
	slice.set_meta("rest",pos.y)
	t.toast_props.append(slice)
	extras.append(slice)
	origin = base
	st = road


func _launch_lane(b: Dictionary) -> void:
	if b.pad < 13 or b.pad+13 >= b.samples.size():
		return
	var w: float = b.width*.5+b.margin
	var wood := Color("a64528")
	for i in range(b.pad-13,b.pad+13):
		var a: Dictionary = b.samples[i]
		var d: Dictionary = b.samples[i+1]
		_at(a)
		_strip(a,d,Vector2(-w-8,18),Vector2(w+8,18),wood.darkened(.38))
		for side in [-1,1]:
			var x: float = side*w
			_strip(a,d,Vector2(x+side*8,0),Vector2(x+side*8,18),wood.darkened(.5))
			for y in [0,9,17]:
				_strip(a,d,Vector2(x,y),Vector2(x+side*8,y),wood)
				_strip(a,d,Vector2(x,y),Vector2(x,y+1),BREAD)
			if (i-b.pad)%4 == 0:
				for j in 5:
					_plate(x+side*4,1+j,3.85,AQUA if j%2 else GOLD)
				_prop("mug",6.6,_v(x+side*4,9.1),-ahead)
			if i in [b.pad-13,b.pad,b.pad+12]:
				_box(x+side,9,0,2,19,2,wood)
				_box(x+side,9,-1.1,.5,18,.4,GOLD)
	_at(b.samples[b.pad-13])
	_box(0,19,0,w*2+17,4,3,wood)
	_box(0,17,-1.6,2*w,.45,.2,CREAM)
	_label("CUPBOARD",_v(0,19,-1.8),2.8)


func _dish_rack(b: Dictionary) -> void:
	for i in range(C.SKY_PAD_SAMPLES+C.SKY_GAP_SAMPLES+3,b.samples.size()-6,4):
		var s: Dictionary = b.samples[i]
		_at(s)
		var x: float = b.side*(b.width*.5+b.margin+C.SHELF_EXTRA*.5)
		_box(x,.7,0,10,1.4,4,CHROME)
		_ring(x,5.3,0,4.8,4.8,CREAM)
		_ring(x,5.3,-.05,4.5,.6,AQUA if i%8 else CHERRY)
		_ring(x,5.3,-.1,3.35,.19,CHROME)
		for side in [-1,1]:
			_box(x+side*3,2,-.65,.4,4,.6,ink)
		if i%12 == 0:
			_prop("faucet",9,_v(x,0,7),-b.side*across)


func _gallery(g: Dictionary) -> void:
	super._gallery(g)
	_at(t.samples[g.index])
	var edge: float = t.width*.5+C.OFFROAD_MARGIN+2
	for side in [-1,1]:
		_box(side*edge,11,0,3.6,23,5,CHROME)
		for j in 3:
			var x: float = side*(14+j*7)
			_ring(x,24,-1.8,2.8,2.8,CHROME)
			_ring(x,24,-2,2.15,2.15,INK)
			_box(x,25,-2.2,.45,2,.2,RED)
