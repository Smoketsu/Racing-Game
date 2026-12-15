@tool
extends RefCounted
## Landmarks are built in track coordinates. The opening follows the bank and
## curve of the actual road, even if a designer moves it in the editor.
const C = preload("res://scripts/config.gd")
const Models = preload("res://scripts/models.gd")
const Art = preload("res://scripts/circuit_art.gd")
const INK := Color("241d39")
const CREAM := Color("fff3cf")
const MINT := Color("54ffdf")
const GOLD := Color("ffbd37")
const RED := Color("ef464b")
# The three silhouettes used on the main road, split island and jump respectively.
const THEMES := {
	"kitchen": ["kettle","toaster","burner"],
	"living": ["tv","couch","yarnbasket"],
	"bath": ["faucet","soap","rubberduck"],
	"bedroom": ["teddy","pillow","slipper"],
	"cafe": ["espresso","coffeecup","cupcake"],
	"backyard": ["wateringcan","doghouse","flowerpot"],
	"attic": ["rockinghorse","oldtrunk","boxstack"],
	"laundry": ["washer","detergent","sock"],
	"petstore": ["fishbowl","aquarium","kibblebag"],
	"vet": ["pillbottle","carrier","syringe"],
	"salon": ["hairbrush","shampoo","hairdryer"],
	"alley": ["streetlamp","dumpster","trashcan"]
}
var t
var st: SurfaceTool
var extras: Array[Node3D]
var origin: Vector3
var across: Vector3
var ahead: Vector3
var up := Vector3.UP
var ink: Color
var accent: Color
var theme: Array


func build(track, surface: SurfaceTool, nodes: Array[Node3D]) -> void:
	if not THEMES.has(track.room_id):
		return
	t = track
	st = surface
	extras = nodes
	ink = t.road_color.darkened(.47)
	accent = t.accent_color
	theme = THEMES[t.room_id]
	for tunnel in t.tunnels:
		_gallery(tunnel)
	for i in t.branches.size():
		var b: Dictionary = t.branches[i]
		_fork(b, i)
		if b.lift > 0.0:
			continue
		_island(b, theme[1] if i == 0 else theme[0])
		if i == 0:
			_passage(b)
		else:
			_launch_lane(b)
	for j in t.jumps:
		_jump(j)


func _at(s: Dictionary) -> void:
	origin = Vector3(s.x, s.y, s.z)
	across = Vector3(s.nx, -s.slope, s.nz)
	ahead = Vector3(s.tx, s.grade, s.tz)


func _v(x: float, y: float, z: float = 0.0) -> Vector3:
	return origin + across*x + up*y + ahead*z


func _box(x: float, y: float, z: float, w: float, h: float, depth: float, col: Color) -> void:
	var a := _v(x-w*.5, y-h*.5, z-depth*.5)
	var u := across*w
	var v := up*h
	var d := ahead*depth
	Art.quad(st,a,a+u,a+v,a+v+u,col)
	Art.quad(st,a+d,a+d+u,a+d+v,a+d+v+u,col.darkened(.14))
	Art.quad(st,a+v,a+v+u,a+v+d,a+v+u+d,col.lightened(.17))
	Art.quad(st,a,a+u,a+d,a+u+d,col.darkened(.38))
	for p in [a,a+u]:
		Art.quad(st,p,p+v,p+d,p+v+d,col.darkened(.22))


func _ring(x: float, y: float, z: float, radius: float, rim: float, col: Color, start := 0.0, arc := TAU) -> void:
	var n := maxi(10,ceili(arc*5))
	var o := _v(x,y,z)
	for j in n:
		var a := start + arc*float(j)/n
		var b := start + arc*float(j+1)/n
		var u := across*cos(a)+up*sin(a)
		var v := across*cos(b)+up*sin(b)
		Art.quad(st,o+u*radius,o+v*radius,o+u*(radius-rim),o+v*(radius-rim),col)


func _prop(id: String, size: float, pos: Vector3, facing: Vector3) -> void:
	var node := Models.fitted("prop-"+id, size)
	node.position = pos
	node.rotation.y = atan2(facing.x, facing.z)
	extras.append(node)


func _label(words: String, pos: Vector3, height: float) -> void:
	var label := Label3D.new()
	label.text = words.to_upper()
	label.position = pos
	label.rotation.y = atan2(-ahead.x,-ahead.z)
	label.font_size = 80
	label.outline_size = 18
	label.outline_modulate = INK
	label.modulate = CREAM
	label.pixel_size = height/80.0
	extras.append(label)


# Inked ramp edges frame a suspended target. A low safety lane dips below it.
func _jump(j: int) -> void:
	var half: float = t.width*.5
	for k in range(-3,C.RAMP_SAMPLES):
		var s: Dictionary = t.samples[j+k]
		var next: Dictionary = t.samples[j+k+1]
		for side in [-1,1]:
			var x: float = side*(half+C.OFFROAD_MARGIN)
			var a: Vector3 = t.point(s,x,.15)
			var b: Vector3 = t.point(next,x,.15)
			Art.quad(st,a,b,a+up*1.3,b+up*1.3,GOLD if k%2 else INK)
			if k%2 == 0:
				_at(s)
				_box(x,2.1,0,.58,4.2,.58,INK)
				_box(x,4.35,0,1.1,1.1,1.1,GOLD)
	_at(t.samples[j+C.RAMP_SAMPLES+C.RUNWAY_SAMPLES/2])
	for side in [-1,1]:
		var x: float = side*(half+C.OFFROAD_MARGIN+5)
		_box(x,.25,0,10,.55,10,ink)
		_prop(theme[2],9.5,_v(x,.52),-ahead)


func _fork(b: Dictionary, i: int) -> void:
	var aim: Dictionary = b.samples[mini(9,b.samples.size()-1)]
	var near: Dictionary = t.samples[b.from+8]
	var side := signf((aim.x-near.x)*near.nx + (aim.z-near.z)*near.nz)
	if b.lift > 0.0:
		side = b.side
	if side == 0.0:
		side = 1.0
	var tint: Color = [MINT,GOLD,Color("ff479f")][i%3]
	var edge: float = t.width*.5
	# Advance warning: direction board and three painted chevrons into the fork.
	_at(t.samples[b.from-4])
	var x := side*(edge-1.0)
	var post := side*(edge+C.OFFROAD_MARGIN+1.0)
	_box(post,6,0,1.4,12,1.4,INK)
	_box((post+x)*.5,11.5,0,absf(post-x),1.4,1.2,INK)
	_box(x,11.5,0,24,6.8,1.3,INK)
	_box(x,8.5,-.74,24,.6,.17,tint)
	_label(b.label,_v(x,11.7,-.83),2.55)
	for k in [9,6,3]:
		var row: Dictionary = t.samples[b.from-k]
		_at(row)
		var center := _v(side*(edge-6+(9-k)*.72),.16)
		var f := (ahead+across*side*.56).normalized()
		var u := (across-ahead*side*.56).normalized()
		for h in [-1,1]:
			var tip := center+f*1.8
			var wing: Vector3 = center-f*.3+u*h*2.1
			Art.quad(st,tip,tip-f*1.24,wing,wing-f*1.24,tint)


# Put a full-size room object in the wedge *between* the racing lines.
func _island(b: Dictionary, id: String) -> void:
	var s: Dictionary = b.samples[b.samples.size()/2]
	var main: Dictionary = t.samples[t._nearest_main(s.x,s.z,-1)[0]]
	var center: Vector3 = t.point(s,0).lerp(t.point(main,0),.42)
	var free := INF
	for road in [t.samples,b.samples]:
		var wall: float = t.width*.5 + C.OFFROAD_MARGIN if road.size() == t.samples.size() else b.width*.5+b.margin
		for r in road:
			free = minf(free,Vector2(r.x-center.x,r.z-center.z).length()-wall)
	if free < 6:
		return
	_at(s)
	origin = center
	var w := minf(38.0, free*1.32)
	_box(0,-center.y*.5,0,w,center.y,w,ink)
	_box(0,.14,0,w+.4,.45,w+.4,accent)
	_prop(id,w,center+up*.4,-ahead)


func _launch_lane(b: Dictionary) -> void:
	if b.pad < 0:
		return
	# Alternating markers frame the optional hop. The landing is wider than the pad.
	for k in [-9,-3,5,11]:
		_at(b.samples[b.pad+k])
		var side := -1 if k in [-9,5] else 1
		var x: float = side*(b.width*.5+b.margin+3.0)
		_prop(theme[2],5.5,_v(x,0.0),-ahead)
		_box(x,.18,0,5.7,.36,5.7,GOLD)


# Build a short cut THROUGH a room object. The interior is lofted along the
# shortcut so the scenery cannot occlude the road on a bend.
func _passage(b: Dictionary) -> void:
	var m: int = b.samples.size()/2
	var w: float = b.width*.5 + b.margin
	var base := accent.darkened(.28)
	var top := 13.0
	var tube: bool = t.room_id in ["bath","laundry","salon"]
	var wood := Color("9e5339")
	var metal := Color("afc9df")
	for i in range(m-5,m+5):
		var a: Dictionary = b.samples[i]
		var d: Dictionary = b.samples[i+1]
		var panel := ink if i%2 else base.darkened(.46)
		if tube:
			for k in 20:
				var p := PI*k/20
				var q := PI*(k+1)/20
				var c := metal.darkened(.23 if (i+k)%2 else .39)
				if k in [4,15]:
					c = MINT
				if t.room_id == "salon":
					c = accent if k%2 else Color("ffc4e2")
				if t.room_id == "bath":
					c = Color("1299bf") if i%3 else Color("68efee")
				_strip(a,d,Vector2(w*cos(p),1+w*sin(p)),Vector2(w*cos(q),1+w*sin(q)),c)
		else:
			_strip(a,d,Vector2(-w,top),Vector2(w,top),CREAM if i%4==0 else panel)
			for side in [-1,1]:
				_strip(a,d,Vector2(side*w,0),Vector2(side*w,top),panel)
				_strip(a,d,Vector2(side*(w-.08),4),Vector2(side*(w-.08),5),MINT)
	_at(b.samples[m-5])
	# A thick frame around the mouth, with the silhouette of each appliance.
	if not tube:
		for side in [-1,1]:
			_box(side*(w+3),6,0,6,16,3,base)
			_box(side*(w+.45),6,-1.7,.9,13,.5,CREAM)
		_box(0,15,0,2*w+12,5,3,base)
		_box(0,12.7,-1.7,2*w+2,.6,.5,CREAM)
	match t.room_id:
		"kitchen":
			_box(0,20,6,2*w+12,8,16,RED)
			_box(0,24.35,6,2*w+13,1.4,17,metal)
			_box(0,25,6,2*w,1,8,INK)
			for x in [-7,7]:
				_box(x,28,6,13,9,3,wood)
				_box(x,28,4.4,11,7,.4,Color("ffcb69"))
				_ring(x,32,6,6.5,6.5,wood,0,PI)
				_ring(x,32,4.3,5.5,5.5,Color("ffcb69"),0,PI)
			_ring(w+3,7,-1.9,2.6,2.6,metal)
			_ring(w+3,7,-2,1.8,1.8,INK)
			_box(-w-6,10,0,5,2,4,INK)
			_box(0,19,-2.15,2*w-3,1,1,GOLD)
		"living":
			for side in [-1,1]:
				_box(side*(w+5),8,4,9,18,18,Color("874571"))
				_box(side*(w+5),16,4,10,3,19,Color("dc7199"))
			for i in [-1,0,1]:
				_box(i*w*.81,21,4,w*.79,10,12,Color("db7891"))
				_ring(i*w*.81,21,-2.1,1,1,base)
			_prop("yarnbasket",12,_v(-9,26,4),-ahead)
		"backyard","bedroom":
			var roof := RED if t.room_id=="backyard" else Color("aa77ea")
			for h in [-1,1]:
				var peak := _v(0,31,-2.2)
				var end := _v(h*(w+9),15,-2.2)
				Art.quad(st,peak,end,_v(0,16,-2.2),end,wood if t.room_id=="backyard" else accent)
				Art.quad(st,peak,peak+up*2.8,end,end+up*2.8,roof)
				Art.quad(st,peak+up*2.8,end+up*2.8,peak+up*2.8+ahead*24,end+up*2.8+ahead*24,roof)
			if t.room_id=="backyard":
				_box(0,21,-2.5,11,2.8,.8,CREAM)
				for x in [-5,5]:
					for y in [20,22]:
						_ring(x,y,-3,1.8,1.8,CREAM)
			else:
				for side in [-1,1]:
					_prop("teddy",15,_v(side*(w+4),0,-10),-ahead)
				for i in range(-3,4):
					_ring(i*4,21-absf(i)*1.1,-2.6,.83,.83,GOLD)
		"laundry","bath","salon":
			for i in 4:
				_ring(0,1,-.4*i,w+4-i,1.08,[INK,metal,CREAM,accent][i],0,PI)
			if t.room_id=="laundry":
				_box(0,w+9,2,2*w+12,10,7,metal)
				_box(-6,w+9,-1.7,14,5,1,INK)
				_label("SPIN",_v(-6,w+9,-2.3),3)
				_ring(9,w+9,-2,4,4,INK)
				_ring(9,w+9,-2.3,3,3,CREAM)
				for side in [-1,1]:
					_box(side*(w+5),w*.5,2,4,w+9,7,metal)
			elif t.room_id=="bath":
				_prop("rubberduck",19,_v(0,w+4),-ahead)
			else:
				for i in 11:
					var angle := PI*i/10
					_ring((w+4)*cos(angle),1+(w+4)*sin(angle),-1,1.8,1.8,CREAM)
		"cafe":
			_box(0,21,3,2*w+13,10,11,metal)
			for i in [-1,0,1]:
				_ring(i*10,22,-2.8,3.5,3.5,INK)
				_ring(i*10,22,-3,2.85,2.85,CREAM)
				_box(i*10,23,-3.2,.42,2,.3,RED)
				_box(i*10,15,-2.5,6,3,5,INK)
				_box(i*10,13,-2.5,2,1.5,2,metal)
			_prop("coffeecup",14,_v(0,26),-ahead)
		"attic":
			_box(0,20,3,2*w+12,9,9,wood)
			for side in [-1,1]:
				_box(side*(w+2.5),11,-2.1,3,26,1,GOLD)
			_box(0,18,-2.3,2*w+12,1,1,GOLD)
			_box(0,18,-3,7,7,1,GOLD)
			_ring(0,18,-3.6,1.3,1.3,INK)
			_box(0,17,-3.7,1.1,2.5,.2,INK)
		"petstore":
			_box(0,22,1,2*w+12,13,6,Color("0b9cb3"))
			_box(0,29,1,2*w+13,1.6,7,INK)
			for i in [-1,0,1]:
				_fish(i*10,22+i*2,-2.5)
		"vet":
			_box(0,20,1,2*w+12,9,6,metal)
			for x in range(-12,13,3):
				_box(x,19,-2.2,1.4,5,.5,ink)
			_box(0,25,0,15,2,3,INK)
			for side in [-1,1]:
				_box(side*7,26,0,2,6,3,INK)
			_box(0,29,0,16,2,3,INK)
		"alley":
			for y in [16,22,28]:
				_box(0,y,0,2*w+14,1.5,10,INK)
				for x in range(-18,19,3):
					_box(x,y+2,-4.5,.48,4,.48,metal)
				_box(0,y+4,-4.5,2*w+14,.6,.6,metal)
			_box(0,18,-5.3,22,6,.7,INK)
			_label("EXIT",_v(0,18,-5.8),4)


func _fish(x: float,y: float,z: float) -> void:
	_ring(x,y,z,2.4,2.4,GOLD)
	_ring(x+.9,y+.4,z-.09,.45,.45,INK)
	var tip := _v(x-1.4,y,z)
	Art.quad(st,tip,tip,_v(x-4,y+2,z),_v(x-4,y-2,z),RED)


func _strip(a: Dictionary,d: Dictionary,u: Vector2,v: Vector2,col: Color) -> void:
	Art.quad(st,t.point(a,u.x,u.y),t.point(a,v.x,v.y),t.point(d,u.x,u.y),t.point(d,v.x,v.y),col)


# A second set piece crosses the main route. Continuous profiles follow every bend.
func _gallery(g: Dictionary) -> void:
	var w: float = t.width*.5 + C.OFFROAD_MARGIN + .7
	var wood := Color("b2693f")
	var sea := Color("117b9f")
	for i in g.length:
		var a: Dictionary = t.samples[g.index+i]
		var d: Dictionary = t.samples[g.index+i+1]
		var end: bool = i == 0 or i == g.length-1
		_at(a)
		match t.room_id:
			"kitchen","cafe":
				# Baking rack with live bands of heat, or striped café awning.
				var ovens: bool = t.room_id=="kitchen"
				var stripe := (Color("532c42") if ovens else RED) if i%4<2 else (Color("6e3950") if ovens else CREAM)
				_strip(a,d,Vector2(-w,21),Vector2(w,21),stripe)
				for side in [-1,1]:
					if ovens:
						_strip(a,d,Vector2(side*w,0),Vector2(side*w,21),ink)
						for y in [4,9,14,19]:
							_strip(a,d,Vector2(side*(w-.5),y),Vector2(side*(w-.5),y+1),GOLD if i%2 else RED)
					elif i%3==0:
						_box(side*w,10,0,1.4,22,1.4,wood)
						_prop("cupcake",8,_v(side*(w-3),0),-ahead)
				if i%4 == 0:
					_box(0,20,0,w*2,1,1,GOLD if ovens else wood)
				if end:
					_box(0,24,0,2*w+6,9,3,ink)
					_label("BROIL" if ovens else "PATISSERIE",_v(0,24,-1.7),5)
			"living":
				if i%6 == 0:
					_box(0,22,0,w*2+9,8,4,ink)
					_box(0,18,0,w*2,1,4,MINT)
					for side in [-1,1]:
						_box(side*w,10,0,6,23,4,ink)
						for y in [6,12,18]:
							_ring(side*w,y,-2.1,1.8,1.8,accent)
					_label("PLAY  %02d" % (i/6+1),_v(0,22,-2.1),3.8)
			"bath","petstore","laundry":
				var washer: bool = t.room_id=="laundry"
				for k in 18:
					var u := k*PI/18
					var v := (k+1)*PI/18
					var col := sea.lightened(.05*(k%5)) if not washer else Color("56658d").lightened(.08*(k%3))
					if end or i%6==0:
						col = ink if i%2==0 else accent
					if k in [3,14] or (washer and (i+k)%7==0):
						col = CREAM if washer else MINT
					_strip(a,d,Vector2(w*cos(u),1+20*sin(u)),Vector2(w*cos(v),1+20*sin(v)),col)
				if i%4==0:
					var side := -1 if i%8 else 1
					if t.room_id=="petstore":
						_fish(side*(w-9),10,-.5)
					elif not washer:
						_prop("rubberduck",11,_v(side*(w-3),0),-ahead)
					else:
						_prop("sock",9,_v(side*(w-3),0),-ahead)
			"bedroom","attic","alley","backyard":
				var fort: bool = t.room_id=="bedroom"
				var timber := wood if t.room_id!="alley" else INK
				if fort or t.room_id=="attic":
					for side in [-1,1]:
						_strip(a,d,Vector2(side*w,14),Vector2(0,29),accent if fort and i%4<2 else (Color("754988") if fort else wood.darkened(.32)))
				if i%4==0:
					for side in [-1,1]:
						_box(side*w,8,0,3,18,3,timber)
						if fort:
							_prop("pillow",12,_v(side*(w-3),0),-ahead)
						if t.room_id=="backyard":
							_prop("flowerpot",14,_v(side*(w-3),0),-ahead)
						if t.room_id=="alley":
							_prop("trashcan",10,_v(side*(w-3),0),-ahead)
					_box(0,16,0,2*w+5,2,3,timber)
					for k in range(-3,4):
						_ring(k*6,14,-.6,1.05,1.05,GOLD if k%2 else accent)
					if t.room_id=="backyard":
						_box(0,19,0,2*w+2,4,3,Color("53974c"))
			"vet":
				if i%6==0:
					_box(0,22,0,w*2+10,8,8,CREAM)
					_box(0,18,0,w*2,1,8,MINT)
					for side in [-1,1]:
						_box(side*w,10,0,9,24,8,CREAM)
						_box(side*w,11,-4.1,7,2,.3,RED)
						_box(side*w,11,-4.1,2,7,.3,RED)
					_box(0,22,-4.1,26,6,.4,ink)
					_label("SCAN %d" % (1+i/6),_v(0,22,-4.5),3.4)
			"salon":
				if i%6 == 0:
					_box(0,26,0,2*w+10,6,4,accent)
					for k in range(-7,8):
						_box(k*4.6,21,0,2,9,3,accent)
						_ring(k*4.6,16.5,-1.55,1,1,CREAM)
					for side in [-1,1]:
						_box(side*w,12,0,3,25,3,accent)
						_prop("hairdryer",12,_v(side*(w-3),0),-across*side)
	_at(t.samples[g.index])
	for side in [-1,1]:
		_prop(theme[0],24,_v(side*(w+13),0,3),-ahead)
