@tool
extends "res://scripts/room_art.gd"
## Signature set pieces for every room except the Kitchen (see kitchen_art.gd), built to the same plan:
## a themed ring around each jump, a named launcher on the first shortcut, a dressed lane around the hop
## shortcut, scenery along the skyway, a named main tunnel and tall stacks beside the start straight.
## Everything is drawn into the shared road mesh, so it costs almost no draw calls. Only the launcher's
## two bouncing toys are separate meshes.

const PINK := Color("ff6fa8")
const AQUA := Color("23c9c1")
const SKY := Color("bfdeed")
const TIMBER := Color("a64528")
const LEAF := Color("53974c")
const NAVY := Color("2b2a63")
const CLAY := Color("c9643a")

const TOP := 18.0  ## height of the hop lane's roof (m)
const DEPTH := 8.0  ## how far its shelves reach back from the barrier (m)
const LANE := 13  ## it covers this many samples either side of the hop strip
const DISC := 5.0  ## radius of the pieces standing along a skyway (m)

## What each room calls its set pieces, and the colours they share.
##   launch - the word over the first shortcut's launcher; sign: height of that board (m), or above the
##            tube's crown for the three rooms whose shortcut is a tube
##   tunnel - the name over the main tunnel's mouth ("" where room_art.gd already names it); mouth: its height (m)
##   wall   - main structure colour; trim: edges and bands
##   pair   - two contrasting glazes: jump rings, stacks and toys alternate between them
const ROOMS := {
	"living": {"launch":"BOING!","sign":15.0,"tunnel":"","mouth":0.0,
		"wall":Color("8a4b35"),"trim":Color("ffcb6a"),"pair":[Color("ff7a9c"),Color("3fc7b8")]},
	"bath": {"launch":"SQUEAK!","sign":2.4,"tunnel":"BATH TIME","mouth":23.4,
		"wall":Color("2f8fb5"),"trim":Color("fff3cf"),"pair":[Color("ff5d6c"),Color("ffc93c")]},
	"backyard": {"launch":"FETCH!","sign":15.0,"tunnel":"GARDEN WALK","mouth":24.5,
		"wall":Color("4b8b4a"),"trim":Color("fff3cf"),"pair":[Color("ffc52e"),Color("ff7fb0")]},
	"bedroom": {"launch":"FLUMP!","sign":15.0,"tunnel":"SLEEPY HOLLOW","mouth":21.6,
		"wall":Color("6b4fb0"),"trim":Color("ffd35c"),"pair":[Color("2f3f86"),Color("9b4fc0")]},
	"attic": {"launch":"BOO!","sign":27.2,"tunnel":"THE RAFTERS","mouth":21.6,
		"wall":Color("7a4a30"),"trim":Color("e2ab4d"),"pair":[Color("8c5535"),Color("4a7c7a")]},
	"cafe": {"launch":"ONE LUMP!","sign":17.9,"tunnel":"","mouth":0.0,
		"wall":Color("8c4a3a"),"trim":Color("fff3cf"),"pair":[Color("ff8fb5"),Color("8fd6b0")]},
	"vet": {"launch":"TAKE TWO!","sign":14.7,"tunnel":"","mouth":0.0,
		"wall":Color("3f8f99"),"trim":Color("fff3cf"),"pair":[Color("ef464b"),Color("39b7c4")]},
	"laundry": {"launch":"ODD SOCKS!","sign":2.4,"tunnel":"RINSE CYCLE","mouth":23.4,
		"wall":Color("56658d"),"trim":Color("ffd35c"),"pair":[Color("5fb7f2"),Color("ff8a6b")]},
	"petstore": {"launch":"SPLOOSH!","sign":14.7,"tunnel":"DEEP END","mouth":23.4,
		"wall":Color("0b7f9c"),"trim":Color("ffcb3d"),"pair":[Color("ff8b3d"),Color("35c9a5")]},
	"salon": {"launch":"POOF!","sign":2.4,"tunnel":"BLOWOUT","mouth":26.0,
		"wall":Color("a83f78"),"trim":Color("ffe0ef"),"pair":[Color("ff5fa2"),Color("8f6bff")]},
	"alley": {"launch":"SCRAM!","sign":25.0,"tunnel":"NIGHT MARKET","mouth":21.0,
		"wall":Color("3a2f55"),"trim":Color("54ffdf"),"pair":[Color("ff4f87"),Color("33e0ff")]},
}
## Rooms whose hop shortcut runs through solid cabinets. The others hang things from open frames.
const CABINETS := ["living","bedroom","cafe","vet","salon"]

var look: Dictionary  ## this room's entry in ROOMS
var wall: Color  ## look.wall
var trim: Color  ## look.trim
var room: String  ## the track's room_id


func build(track, surface: SurfaceTool, nodes: Array[Node3D]) -> void:
	room = track.room_id
	look = ROOMS[room]
	wall = look.wall
	trim = look.trim
	super.build(track, surface, nodes)
	for b in t.branches:
		if b.lift > 0:
			_skyway(b)
	# Tall stacks line the start straight: the near pair is higher than the far one.
	for i in [12,22]:
		_at(t.samples[i])
		for side in [-1,1]:
			var x: float = side*(t.width*.5 + C.OFFROAD_MARGIN + 11)
			_box(x,-6,0,21,12,21,ink)
			_stack(x, 5 if i==12 else 3, side)


# ---- Shapes ----

## A turned solid standing at a point. profile: [radius, height] pairs from bottom to top (m);
## colours: one per band between them; n: sides.
func _lathe(x: float, y: float, z: float, profile: Array, colours: Array, n := 14) -> void:
	var center := _v(x,y,z)
	for i in n:
		var a := TAU*i/n
		var b := TAU*(i+1)/n
		var u := across*cos(a)+ahead*sin(a)
		var v := across*cos(b)+ahead*sin(b)
		for j in profile.size()-1:
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j+1]
			var col: Color = colours[j%colours.size()]
			Art.quad(st,center+u*p.x+up*p.y,center+v*p.x+up*p.y,center+u*q.x+up*q.y,center+v*q.x+up*q.y,
				col.darkened(.11+.11*sin(a)))


## A drum: straight sides and a flat lid.
func _drum(x: float, y: float, z: float, r: float, h: float, side: Color, lid: Color) -> void:
	_lathe(x,y,z,[Vector2(r,0),Vector2(r,h),Vector2(0,h)],[side,lid])


## A ball, squashed to `squash` of its height, banded with the given colours. y is its centre.
func _ball(x: float, y: float, z: float, r: float, colours: Array, squash := 1.0) -> void:
	var profile := []  # the outline from the south pole to the north pole
	var bands := 8 if r > 2.4 else 5  # small balls need less detail
	for j in bands+1:
		var a := PI*(float(j)/bands-.5)
		profile.append(Vector2(r*cos(a),r*squash*sin(a)))
	_lathe(x,y,z,profile,colours,clampi(int(r*4),6,14))


## A filled circle facing the driver.
func _dot(x: float, y: float, z: float, r: float, col: Color) -> void:
	_ring(x,y,z,r,r,col)


func _star(x: float, y: float, z: float, r: float, col: Color) -> void:
	var c := _v(x,y,z)
	for i in 5:
		var a := TAU*i/5+PI*.5
		var pts := []  # left notch, right notch, tip
		for p in [[a-PI/5,.45],[a+PI/5,.45],[a,1.0]]:
			pts.append(c+(across*cos(p[0])+up*sin(p[0]))*r*p[1])
		Art.quad(st,c,pts[0],pts[1],pts[2],col)


func _cross(x: float, y: float, z: float, size: float, col: Color) -> void:
	_box(x,y,z,size,size*.34,.2,col)
	_box(x,y,z,size*.34,size,.2,col)


func _bone(x: float, y: float, z: float, size: float, col: Color) -> void:
	_box(x,y,z,size,size*.24,1.0,col)
	for end in [-1,1]:
		for h in [-1,1]:
			_ball(x+end*size*.5,y+h*size*.13,z,size*.17,[col])


func _paw(x: float, y: float, z: float, r: float, col: Color) -> void:
	_dot(x,y-r*.25,z,r*.62,col)
	for i in 4:
		var a := PI*(.2+.2*i)
		_dot(x+r*cos(a),y+r*sin(a)*.86,z,r*.27,col)


## A name board with a coloured underline.
func _board(words: String, y: float, z: float, height: float) -> void:
	var w := words.length()*height*.68+3.0  # board width that fits the words (m)
	_box(0,y,z,w,height*1.55,.5,INK)
	_box(0,y-height*.86,z-.1,w,height*.2,.5,trim)
	_label(words,_v(0,y+.05,z-.45),height)


# ---- Start straight ----

## A pile of n things from the room; side (-1 or 1) varies the colours between the two sides of the road.
func _stack(x: float, n: int, side: int) -> void:
	var y := 0.0  # top of the pile so far (m)
	for j in n:
		var col: Color = look.pair[posmod(j+side,2)]
		var shift := .9*sin(j*2.4+side)  # each piece sits a little off centre
		match room:
			"living","attic":  # hardbacks, or travelling trunks
				var trunk: bool = room=="attic"
				var h := 4.4 if trunk else 3.2
				_box(x+shift,y+h*.5,0,18-j,h,13,col)
				if trunk:
					for s in [-1,1]:
						_box(x+shift+s*5,y+h*.5,0,1.3,h+.1,13.3,trim)
					_box(x+shift,y+h*.55,-6.8,2.6,1.6,.4,GOLD)
				else:
					_box(x+shift+side*.7,y+h*.5,0,17.4-j,h*.7,13.5,CREAM)
					for s in [-1,1]:
						_box(x+shift+s*5,y+h*.5,-6.9,1.0,h,.2,trim)
				y += h
			"bath":  # paper rolls
				_drum(x+shift,y,0,7.4,4.4,CREAM if (j+side)%2 else Color("8fd3ee"),Color("e6d9bd"))
				_lathe(x+shift,y+4.45,0,[Vector2(2.4,0),Vector2(0,0)],[Color("b98d63")])
				_box(x+shift,y+2.2,-7.3,6,3.4,.4,CREAM.darkened(.08))
				y += 4.5
			"backyard":  # nested clay pots
				_lathe(x+shift*.4,y,0,[Vector2(5.6,0),Vector2(7.6,5),Vector2(8.4,5),Vector2(8.4,6.6),Vector2(6.8,6.6)],
					[CLAY,CLAY.darkened(.2),CLAY.lightened(.12),CLAY.darkened(.3)])
				y += 4.1
				if j == n-1:
					for a in 5:
						_ball(x+5*cos(a*1.26),y+4.5+a%2,5*sin(a*1.26),2.7,[LEAF,col,col],.9)
			"bedroom":  # toy blocks
				_box(x+shift,y+3.6,0,9.6,7.2,9.6,col)
				_box(x+shift,y+3.6,-4.9,7.2,5.2,.3,CREAM)
				if j%3 == 0:
					_star(x+shift,y+3.6,-5.2,2.4,GOLD)
				elif j%3 == 1:
					_ring(x+shift,y+3.6,-5.2,2.2,.8,RED)
				else:
					_cross(x+shift,y+3.6,-5.2,3.8,MINT.darkened(.3))
				y += 7.2
			"cafe":  # macarons
				_lathe(x+shift,y,0,[Vector2(6,0),Vector2(8,1),Vector2(8,2),Vector2(7.2,2),Vector2(7.2,3.2),Vector2(8,3.2),Vector2(8,4.2),Vector2(5.6,5.3),Vector2(0,5.6)],
					[col.darkened(.1),col,CREAM,CREAM,CREAM,col,col.lightened(.1),col.lightened(.16)],18)
				y += 5.2
			"vet","petstore":  # pill tins, or fishy dinners
				_drum(x+shift,y,0,7.2,4.6,col,SKY)
				_lathe(x+shift,y+.1,0,[Vector2(7.4,0),Vector2(7.4,.5)],[SKY])
				_lathe(x+shift,y+4.1,0,[Vector2(7.4,0),Vector2(7.4,.5)],[SKY])
				_box(x+shift,y+2.3,-7.1,8.6,3.4,.5,CREAM)
				if room=="vet":
					_cross(x+shift,y+2.3,-7.5,2.8,RED)
				else:
					_bone(x+shift,y+2.3,-7.8,4.6,ink)
				y += 4.7
			"laundry":  # folded towels
				_box(x+shift,y+1.7,0,17,3.4,13,col)
				_box(x+shift,y+.9,-6.6,17.1,.35,.3,ink)
				_box(x+shift+side*4,y+1.7,0,1.6,3.5,13.2,CREAM)
				y += 3.4
			"salon":  # hair rollers
				_drum(x+shift,y,0,6.2,6.0,col,ink)
				for a in 10:
					for h in [1.2,3.0,4.8]:
						_box(x+shift+6.2*cos(a*TAU/10),y+h,6.2*sin(a*TAU/10),.9,.7,.9,CREAM)
				y += 6.1
			"alley":  # old tyres
				_lathe(x+shift,y,0,[Vector2(3.4,.6),Vector2(6.4,0),Vector2(8,1),Vector2(8,3),Vector2(6.4,4),Vector2(3.4,3.4),Vector2(3.4,.6)],
					[INK,INK.lightened(.14),INK.lightened(.06),INK.lightened(.14),INK.lightened(.2),INK])
				_lathe(x+shift,y+4.04,0,[Vector2(6.2,0),Vector2(5.5,0)],[col])
				y += 4.0


# ---- Jump rings ----

## Frames the gold hoop without covering the target inside it.
func _jump(j: int) -> void:
	super._jump(j)
	across.y = 0
	ahead.y = 0
	var first: bool = j == t.jumps[0]  # the two jumps swap colours
	var main: Color = look.pair[0 if first else 1]
	var other: Color = look.pair[1 if first else 0]
	var r: float = t.hoop_radius
	origin += up*9  # everything below is measured from the hoop's centre
	match room:
		"living":  # a ball of yarn with its needles
			for i in 60:
				var a := TAU*i/60
				var tint := main.darkened([0.0,.14,.26][i%3])
				Art.quad(st,_on(a,r+1),_on(a+.16,r+1),_on(a+.24,r+7),_on(a+.4,r+7),tint)
			_rim(r+7,main.darkened(.42),3)
			for s in [-1,1]:
				var from := _v(s*(r+1),r*.62,1.6)
				var to := _v(s*(r+13),r+9,1.6)
				Art.quad(st,from-up*.8,from+up*.8,to-up*.8,to+up*.8,trim)
				_ball(s*(r+13),r+9,1.6,2.2,[other])
		"bath":  # a striped swim ring in a cloud of bubbles
			for i in 64:
				var a := TAU*i/64
				var col := main if (i/8)%2 else CREAM
				_arc(a,TAU/64,r+1,r+3,col.darkened(.12))
				_arc(a,TAU/64,r+3,r+5.4,col)
				_arc(a,TAU/64,r+5.4,r+7,col.darkened(.2))
			_rim(r+7,main.darkened(.4),3)
			for i in 9:
				var a := PI*(.08+.105*i)
				var big := 1.5+1.4*absf(sin(i*2.7))
				_spot(a,r+9+big,-.4,big,SKY)
				_spot(a,r+9.4+big,-.6,big*.34,Color.WHITE)
		"backyard":  # a flower in full bloom
			for i in 22:
				var a := TAU*i/22
				var tint := main if i%2 else main.lightened(.25)
				Art.quad(st,_on(a-.13,r+2),_on(a+.13,r+2),_on(a-.12,r+7),_on(a+.12,r+7),tint)
				Art.quad(st,_on(a-.12,r+7),_on(a+.12,r+7),_on(a,r+9.6),_on(a,r+9.6),tint)
			for i in 60:
				_arc(TAU*i/60,TAU/60,r+1,r+3.4,TIMBER.darkened(.3 if i%2 else .1))
			for s in [-1,1]:
				Art.quad(st,_v(s*(r+4),-8,1),_v(s*(r+13),-3,1),_v(s*(r+5),-5,1),_v(s*(r+13),-3,1),LEAF)
		"bedroom":  # the night sky, with a moon on top
			for i in 60:
				_arc(TAU*i/60,TAU/60,r+1,r+7,main.darkened(.22*absf(sin(i*.26))))
			_rim(r+7,main.darkened(.4),3)
			for i in 17:
				_starred(TAU*i/17,r+4+1.3*sin(i*2.1),-.3,1.5 if i%3 else 2.2,trim if i%2 else CREAM)
			_dot(0,r+9,-.7,6.2,trim)
			_dot(2.4,r+10.4,-.9,5.0,main)
		"attic":  # a twin-bell alarm clock
			for i in 60:
				_arc(TAU*i/60,TAU/60,r+1,r+2.2,trim)
				_arc(TAU*i/60,TAU/60,r+2.2,r+6,CREAM)
				_arc(TAU*i/60,TAU/60,r+6,r+7,main)
			_rim(r+7,main.darkened(.35),4)
			for i in 12:
				var a := TAU*i/12
				_arc(a-.05,.1,r+2.6 if i%3==0 else r+4,r+5.6,INK)
			for s in [-1,1]:
				_ball(s*r*.72,r*.72+9,1.5,5.4,[trim,trim,trim.darkened(.3),trim],.8)
				_box(s*(r+3),-11,1.5,3,7,3,main.darkened(.2))
			_box(0,r+9,1.5,2,5,2,main)
		"cafe":  # a waffle with cream and berries
			for i in 48:
				var a := TAU*i/48
				for k in 3:
					var crisp := Color("d99142") if (i+k)%2 else Color("b56a2a")
					_arc(a,TAU/48,r+1+k*2,r+3+k*2,crisp)
			_rim(r+7,Color("8a4b1f"),3)
			for i in 7:
				var a := PI*(.2+.1*i)
				_spot(a,r+6.4,-.5,2.9,CREAM)
				_spot(a,r+7.4,-.8,1.5,main if i%2 else other)
		"vet":  # a capsule bent into a ring, crowned with a cross
			for i in 60:
				var a := TAU*i/60
				var col := main if i < 30 else CREAM
				_arc(a,TAU/60,r+1,r+2.6,col.darkened(.16))
				_arc(a,TAU/60,r+2.6,r+4,col.lightened(.3))
				_arc(a,TAU/60,r+4,r+7,col)
			_rim(r+7,main.darkened(.4),3)
			_dot(0,r+8,-.7,6,CREAM)
			_cross(0,r+8,-.9,8.4,main)
		"laundry":  # the washer's porthole
			for i in 60:
				_arc(TAU*i/60,TAU/60,r+1,r+2.6,INK)
				_arc(TAU*i/60,TAU/60,r+2.6,r+7,SKY.darkened(.16*absf(sin(i*.42))))
			_rim(r+7,SKY.darkened(.45),4)
			for i in 12:
				_spot(TAU*(i+.5)/12,r+4.8,-.3,1.0,main)
			_box(r+8,0,-.6,5,9,2.4,main)
			for h in [-5,5]:
				_box(-r-7.4,h,-.3,4,3,2,INK)
			for i in 7:
				_spot(PI*(.2+.1*i),r+10+i%2*2,-.4,1.3+i%3*.7,Color("dff4ff"))
		"petstore":  # a hamster wheel with rungs to run on
			for i in 48:
				_arc(TAU*i/48,TAU/48,r+1,r+3,main if (i/4)%2 else main.lightened(.25))
				_arc(TAU*i/48,TAU/48,r+3,r+4,ink)
				_arc(TAU*i/48,TAU/48,r+4,r+7,main)
			_rim(r+7,main.darkened(.3),8)
			for i in 24:
				var a := TAU*i/24
				Art.quad(st,_on(a,r+2),_on(a+.05,r+2),_on(a,r+2)+ahead*8,_on(a+.05,r+2)+ahead*8,trim)
			for s in [-1,1]:
				_box(s*(r+9),-4,4,2.4,r*.9,2.4,trim)
				_dot(s*(r+9),r*.45-4,2.6,2.4,main.darkened(.3))
		"salon":  # a dressing-room mirror
			for i in 60:
				_arc(TAU*i/60,TAU/60,r+1,r+2,CREAM)
				_arc(TAU*i/60,TAU/60,r+2,r+7,main.lightened(.12*absf(sin(i*.26))))
			_rim(r+7,main.darkened(.35),3)
			for i in 18:
				_spot(TAU*i/18,r+4.5,-.3,1.9,GOLD)
				_spot(TAU*i/18,r+4.5,-.5,1.25,Color.WHITE)
			for s in [-1,1]:  # a bow on top
				Art.quad(st,_v(0,r+8.4,-.7),_v(0,r+7.6,-.7),_v(s*8,r+13,-.7),_v(s*8,r+4.6,-.7),other)
			_dot(0,r+8,-.9,1.9,CREAM)
		"alley":  # a tyre with neon in the rim
			for i in 72:
				var a := TAU*i/72
				_arc(a,TAU/72,r+1,r+1.9,main)
				_arc(a,TAU/72,r+1.9,r+5.6,INK)
				_arc(a,TAU/72,r+3.2,r+3.8,other,-.2)
				_arc(a,TAU/72,r+5.6,r+(7.4 if i%2 else 6.4),INK.lightened(.15))
			_rim(r+6.4,INK.lightened(.08),5)


## A point on a circle around the hoop's centre: angle a, radius r (m), z ahead of the ring.
func _on(a: float, r: float, z := 0.0) -> Vector3:
	return _v(cos(a)*r,sin(a)*r,z)


## One segment of a flat ring from angle a over `span` radians, between two radii.
func _arc(a: float, span: float, inner: float, outer: float, col: Color, z := 0.0) -> void:
	Art.quad(st,_on(a,inner,z),_on(a+span,inner,z),_on(a,outer,z),_on(a+span,outer,z),col)


## The ring's outer edge, running back `depth` metres so it reads as solid.
func _rim(r: float, col: Color, depth: float) -> void:
	for i in 48:
		var a := TAU*i/48
		Art.quad(st,_on(a,r),_on(a+TAU/48,r),_on(a,r,depth),_on(a+TAU/48,r,depth),col.lightened(.1*absf(sin(a))))


func _spot(a: float, r: float, z: float, size: float, col: Color) -> void:
	_dot(cos(a)*r,sin(a)*r,z,size,col)


func _starred(a: float, r: float, z: float, size: float, col: Color) -> void:
	_star(cos(a)*r,sin(a)*r,z,size,col)


# ---- First shortcut: the launcher ----

func _passage(b: Dictionary) -> void:
	super._passage(b)
	var w: float = b.width*.5+b.margin  # barrier's distance from the centre line (m)
	var m: int = b.samples.size()/2
	var tube: bool = room in ["bath","laundry","salon"]
	if not tube:
		# Two padded bands run along the inside of the walls.
		for i in range(m-5,m+5):
			for side in [-1,1]:
				for y in [1.6,7.4]:
					var x: float = side*(w-.2)
					var col: Color = look.pair[(i+int(y))%2]
					_strip(b.samples[i],b.samples[i+1],Vector2(x,y),Vector2(x,y+1.8),col)
					_strip(b.samples[i],b.samples[i+1],Vector2(x-side*.05,y+.7),Vector2(x-side*.05,y+1.1),CREAM)
	_at(b.samples[m-5])
	_board(look.launch, look.sign + (w if tube else 0.0), -5.8 if room=="alley" else -3.4, 3.1)
	# The spring plate throws the kart between two launchers, each with a bouncing toy.
	_at(b.samples[t.toaster+3])
	for side in [-1,1]:
		var x: float = side*(w+6)
		_box(x,2,0,12,5,9,look.pair[0])
		_box(x,4.6,0,12.4,.7,9.4,trim)
		_box(x,5,0,11,.15,5,INK)
		_toy(_v(x,5),side)


## Builds one bouncing toy as its own mesh; track.gd moves it on the race clock.
func _toy(pos: Vector3, side: int) -> void:
	var road := st
	var base := origin
	var col: Color = look.pair[1]
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	origin = Vector3.ZERO
	match room:
		"living":  # yarn ball
			_ball(0,4,0,4.4,[col,col.darkened(.2),col.lightened(.2)])
			_ring(0,4,-4.5,3,.5,col.darkened(.3),.3,2.6)
			_ring(.4,3.2,-4.5,2.6,.5,col.lightened(.3),3.2,2.4)
		"bath":  # rubber duck
			_ball(0,2.6,0,4.2,[GOLD],.7)
			_ball(0,7,-1.2,2.8,[GOLD])
			_box(0,6.6,-4.2,2.4,.9,2.2,Color("ff7a2f"))
			for s in [-1,1]:
				_dot(s*1.1,7.7,-3.9,.5,INK)
				_ball(s*3.8,3.2,.6,2,[GOLD.darkened(.12)],.6)
		"backyard":  # bone
			_bone(0,4,0,9,CREAM)
		"bedroom":  # pillow
			_ball(0,4,0,5.4,[col,col.lightened(.2)],.52)
			_box(0,4,0,10.4,.7,6,CREAM)
			_star(0,4.6,-5.5,1.8,trim)
		"attic":  # a friendly ghost
			_lathe(0,0,0,[Vector2(4.6,0),Vector2(3.8,1.2),Vector2(3.8,6),Vector2(2.8,8.4),Vector2(0,9.4)],[CREAM,Color.WHITE,Color.WHITE,CREAM])
			for s in [-1,1]:
				_dot(s*1.3,6.6,-4,.75,INK)
			_dot(0,4.8,-4,.9,INK)
		"cafe":  # sugar cube
			_box(0,3.6,0,7,7,7,Color.WHITE)
			_box(0,3.6,-3.6,7.1,1.4,.2,look.pair[0])
			for s in [-1,1]:
				_dot(s*1.6,5.4,-3.8,.5,INK)
		"vet":  # capsule
			_lathe(0,0,0,[Vector2(0,0),Vector2(2.2,.6),Vector2(3.2,2.2),Vector2(3.2,5),Vector2(3.2,7.8),Vector2(2.2,9.4),Vector2(0,10)],[RED,RED,RED,CREAM,CREAM,CREAM])
		"laundry":  # one sock
			_box(0,6,0,4,8,3,look.pair[0] if side>0 else col)
			_box(side*1.6,1.6,0,7.2,3.4,3,look.pair[0] if side>0 else col)
			_box(0,9.6,0,4.5,1.6,3.4,CREAM)
			_box(side*4.6,1.6,0,1.6,3.5,3.1,CREAM)
			_box(0,6.4,0,4.1,1,3.1,trim)
		"petstore":  # goldfish
			_ball(0,4,0,3.6,[GOLD,Color("ff8b3d")])
			for s in [-1,1]:
				_dot(s*1.7,5,-3.4,.95,Color.WHITE)
				_dot(s*1.7,5,-3.6,.5,INK)
				Art.quad(st,_v(s*3,4,0),_v(s*3,3,0),_v(s*6.6,6.6,0),_v(s*6.6,2.2,0),RED)
			Art.quad(st,_v(-1,7,0),_v(1,7,0),_v(-2.4,10,1),_v(2.4,10,1),RED)
		"salon":  # hairspray
			_drum(0,0,0,3,7,col,SKY)
			_lathe(0,7,0,[Vector2(2.4,0),Vector2(1.6,1.6),Vector2(1.6,2.4),Vector2(0,2.6)],[SKY,trim,trim])
			_box(0,3.4,-2.9,3.4,2.4,.4,CREAM)
		"alley":  # fish supper
			_box(0,4,0,7.4,.8,.8,CREAM)
			for k in 4:
				_box(-1.9+k*1.4,4,0,.6,4.6-k*.7,.6,CREAM)
			_ball(-4.4,4,0,2,[CREAM])
			_dot(-4.4,4.4,-2.1,.5,INK)
			Art.quad(st,_v(3.6,4,0),_v(3.6,4.2,0),_v(6.2,7,0),_v(6.2,1,0),CREAM)
	var toy := MeshInstance3D.new()
	toy.mesh = st.commit()
	toy.position = pos
	toy.set_meta("rest",pos.y)  # the height it bounces from
	t.toast_props.append(toy)
	extras.append(toy)
	origin = base
	st = road


# ---- Second shortcut: the hop lane ----

func _launch_lane(b: Dictionary) -> void:
	if b.pad < LANE or b.pad+LANE >= b.samples.size():
		return
	var w: float = b.width*.5+b.margin
	var solid := room in CABINETS
	var tube := room == "petstore"
	for i in range(b.pad-LANE,b.pad+LANE):
		var a: Dictionary = b.samples[i]
		var d: Dictionary = b.samples[i+1]
		var step: int = i-b.pad+LANE  # 0 at the mouth
		var sides := [-1,1].filter(func(s): return _free(d,s*(w+DEPTH)) and _free(a,s*(w+DEPTH)))  # where the main road leaves room
		_at(a)
		if tube:
			# Clear plastic tubing: coloured hoops joined by a few long rails.
			for k in 12:
				var p := PI*k/12
				var q := PI*(k+1)/12
				if step%4 == 0:
					_strip(a,d,Vector2(w*cos(p),1+TOP*sin(p)),Vector2(w*cos(q),1+TOP*sin(q)),look.pair[step/4%2])
				elif k in [1,5,6,10]:
					_strip(a,d,Vector2(w*cos(p),1+TOP*sin(p)),Vector2(w*cos(p+.09),1+TOP*sin(p+.09)),trim)
		elif solid:
			_strip(a,d,Vector2(-w-DEPTH,TOP),Vector2(w+DEPTH,TOP),wall.darkened(.38))
		else:
			_open_roof(a,d,w,step,sides)
		if tube:
			if step%6 == 3:
				var s := 1 if step%12 == 3 else -1  # wood shavings and a food bowl on alternate sides
				_drum(s*(w+3.2),0,0,3,3.4,look.pair[1],TIMBER)
				_ball(s*(w+3.2),3.6,0,2.5,[GOLD,TIMBER],.5)
			continue
		for side in sides:
			var x: float = side*w
			if solid:
				_strip(a,d,Vector2(x+side*DEPTH,0),Vector2(x+side*DEPTH,TOP),wall.darkened(.5))
				for y in [0,9,17]:
					_strip(a,d,Vector2(x,y),Vector2(x+side*DEPTH,y),wall)
					_strip(a,d,Vector2(x,y),Vector2(x,y+1),trim)
				_shelf(step,x+side*DEPTH*.5,side)
			else:
				_hung(a,d,step,x,side)
			if step in [0,LANE,2*LANE-1]:
				_box(x+side,9,0,2,19,2,wall)
				_box(x+side,9,-1.1,.5,18,.4,trim)
	_at(b.samples[b.pad-LANE])
	if not tube:
		_box(0,19,0,w*2+17,4,3,wall)
		_box(0,17,-1.6,2*w,.45,.2,trim)
	else:
		_ring(0,1,-.4,w+3,3,trim,0,PI)
	_board(b.label,TOP+(3.4 if tube else 1.2),-2.1,2.8)


## Whether a spot x metres to the side of sample s is well clear of the main road's barriers.
func _free(s: Dictionary, x: float) -> bool:
	var p: Vector3 = t.point(s,x)
	return sqrt(t._nearest_main(p.x,p.z,s.main)[2]) > t.width*.5+C.OFFROAD_MARGIN+1.0


## What stands on a cabinet's two shelves. step counts samples from the mouth.
func _shelf(step: int, x: float, side: int) -> void:
	var col: Color = look.pair[(step/2+(1 if side>0 else 0))%2]
	match room:
		"living":  # a wall of books
			for k in 2:
				for y in [1.0,10.0]:
					var h := 5.0+1.8*absf(sin(step*1.9+k*2.3+y))
					var spine: Color = [col,trim,Color("4776c9"),RED,LEAF][(step*2+k+int(y))%5]
					_box(x-side*1.6,y+h*.5,k*1.9-.9,4.4,h,1.5,spine)
					_box(x-side*3.85,y+h*.66,k*1.9-.9,.15,.7,1.55,CREAM)
		"bedroom":  # blocks below, balls above
			if step%2 == 0:
				_box(x,3.5,0,5,5,5,[RED,GOLD,AQUA][step/2%3])
				_star(x,3.5,-2.7,1.7,CREAM)
				_ball(x,12.6,0,2.7,[col,CREAM,trim])
		"cafe":  # layer cakes below, cups above
			if step%3 == 0:
				_drum(x,1.1,0,3.5,.4,CREAM,CREAM)
				_lathe(x,1.5,0,[Vector2(3,0),Vector2(3,1.4),Vector2(3,2),Vector2(3,3.6),Vector2(3,4.4),Vector2(0,4.4)],[TIMBER,CREAM,TIMBER,col,col])
				_ball(x,6.4,0,.9,[RED])
				_lathe(x,10.1,0,[Vector2(1.4,0),Vector2(2.7,1.4),Vector2(2.9,3.6),Vector2(0,3.3)],[col,col.lightened(.15),TIMBER.darkened(.3)])
		"vet":  # pill jars
			if step%2 == 0:
				for y in [1.1,10.1]:
					_drum(x,y,0,2.5,4,CREAM if (step/2+int(y))%2 else col,trim)
					_drum(x,y+4,0,2.7,1.2,RED if step%4 else SKY,CREAM)
					_cross(x-side*1.1,y+2,-2.6,1.8,RED if (step/2+int(y))%2 else CREAM)
		"salon":  # nail polish
			if step%2 == 0:
				for y in [1.1,10.1]:
					var polish: Color = [col,RED,AQUA,GOLD,Color("8f6bff")][(step/2+int(y))%5]
					_drum(x,y,0,2.4,3,polish,polish.lightened(.2))
					_lathe(x,y+3,0,[Vector2(1.2,0),Vector2(.9,3.4),Vector2(0,3.4)],[INK,INK])


## Beams, glass or awnings over the open lanes.
func _open_roof(a: Dictionary, d: Dictionary, w: float, step: int, sides: Array) -> void:
	match room:
		"backyard":  # pitched glazing bars
			for s in sides:
				if step%3 == 0:
					_strip(a,d,Vector2(s*(w+2),15),Vector2(0,24),trim)
				_strip(a,d,Vector2(s*(w+2),14.6),Vector2(s*(w+2),15.8),trim)
				_strip(a,d,Vector2(s*w*.5,19.4),Vector2(s*w*.5-s*1.2,20.1),wall)
			_strip(a,d,Vector2(-.8,24),Vector2(.8,24),wall)
		"alley":  # striped stall awnings
			for s in sides:
				_strip(a,d,Vector2(s*(w-5),15.5),Vector2(s*(w+DEPTH),19),look.pair[0] if step%4<2 else CREAM)
				_strip(a,d,Vector2(s*(w-5),15.5),Vector2(s*(w-5),14.2),CREAM if step%4<2 else look.pair[0])
			if step%4 == 0:
				for k in range(-2,3):
					_dot(k*4,17.4-absf(k)*.5,0,1.1,[GOLD,look.pair[1]][posmod(k,2)])
				_box(0,18.6,0,2*w,.3,.3,INK)
		"attic":  # a closet rail each side under a plank roof
			_strip(a,d,Vector2(-w-DEPTH,TOP),Vector2(w+DEPTH,TOP),wall.darkened(.3 if step%2 else .42))
			for s in sides:
				_strip(a,d,Vector2(s*(w+DEPTH),0),Vector2(s*(w+DEPTH),TOP),wall.darkened(.5))
				_strip(a,d,Vector2(s*(w+3),14.6),Vector2(s*(w+3),15.4),trim)
		_:  # bath and laundry: rails overhead
			for s in sides:
				_strip(a,d,Vector2(s*(w+2),15),Vector2(s*(w+2),16),SKY)
			if step%5 == 0:
				_box(0,17.4,0,2*w+6,1,1,SKY)


## What hangs along an open lane's side. x is the barrier, side the direction away from the road.
func _hung(a: Dictionary, d: Dictionary, step: int, x: float, side: int) -> void:
	var col: Color = look.pair[(step/3+(1 if side>0 else 0))%2]
	match room:
		"backyard":  # window panes and tomato vines
			_strip(a,d,Vector2(x+side*2,0),Vector2(x+side*2,3),wall)
			_strip(a,d,Vector2(x+side*2,8.6),Vector2(x+side*2,9.2),trim)
			if step%3 == 0:
				_box(x+side*2,8,0,.8,15,.8,trim)
			elif step%3 == 1:
				_drum(x+side*5,0,0,2.3,2.6,CLAY,TIMBER)
				for k in 4:
					_ball(x+side*(5+sin(k*2.0+step)),4+k*2.2,0,2.0-k*.2,[LEAF.darkened(.1),LEAF],.8)
					_ball(x+side*(3.4+k%2),4.6+k*2.1,-1.2,.8,[RED if k%2 else col])
		"alley":  # crates of fish on ice
			_strip(a,d,Vector2(x+side*DEPTH,0),Vector2(x+side*DEPTH,16),wall.darkened(.4))
			_strip(a,d,Vector2(x+side*.6,0),Vector2(x+side*.6,4.4),TIMBER if step%2 else TIMBER.darkened(.2))
			_strip(a,d,Vector2(x+side*.6,4.4),Vector2(x+side*DEPTH,6.4),SKY)
			if step%2 == 0:
				_ball(x+side*4,6.4,0,1.5,[col,CREAM],.7)
				Art.quad(st,_v(x+side*4,6.4,1.4),_v(x+side*4,6.6,1.4),_v(x+side*3,7.6,3.4),_v(x+side*5,7.6,3.4),col)
			if step%6 == 3:
				_dot(x+side*5,12,-.1,2.1,look.pair[1])
				_paw(x+side*5,12,-.3,1.5,INK)
		"attic":  # winter coats and hat boxes
			if step%2 == 0:
				var coat: Color = [col,RED,Color("4776c9"),LEAF,trim][(step/2+(2 if side>0 else 0))%5]
				_lathe(x+side*3,2.2,0,[Vector2(3.1,0),Vector2(2.2,7),Vector2(2.4,10),Vector2(.6,12)],[coat.darkened(.12),coat,coat.lightened(.1)],8)
				_box(x+side*3,13.8,0,.4,1.6,.4,SKY)
			if step%6 == 1:
				_drum(x+side*5.6,0,0,2.2,2.6,trim,col)
		"bath":  # fat striped towels
			_strip(a,d,Vector2(x+side*2.6,2.4 if step%6<5 else 15.0),Vector2(x+side*2.6,15.4),col if step%6<5 else SKY)
			if step%6 < 5:
				for y in [4.2,6.2]:
					_strip(a,d,Vector2(x+side*2.5,y),Vector2(x+side*2.5,y+.9),CREAM)
			_strip(a,d,Vector2(x+side*2.7,0),Vector2(x+side*2.7,1.2),SKY)
		"laundry":  # shirts, pegged out to dry
			if step%3 == 0:
				var shirt: Color = [col,CREAM,GOLD,LEAF.lightened(.3)][(step/3+(2 if side>0 else 0))%4]
				var row: Dictionary = {"a":a,"d":d}  # the shirt hangs between these two samples
				_strip(row.a,row.d,Vector2(x+side*2.4,5),Vector2(x+side*2.4,14.6),shirt)
				_box(x+side*2.4,13,1.9,.3,3.4,8.6,shirt.darkened(.1))
				_box(x+side*2.3,9,1.9,.3,.8,3.9,look.pair[1])
				for z in [.6,3.2]:
					_box(x+side*2.2,15.2,z,.7,1.9,.6,trim)
			if step%6 == 4:
				_drum(x+side*4.6,0,0,3,3.6,trim,col)


# ---- Skyway ----

## A row of large pieces along the outer shelf, with one of the room's real models every so often.
func _skyway(b: Dictionary) -> void:
	for i in range(C.SKY_PAD_SAMPLES+C.SKY_GAP_SAMPLES+3,b.samples.size()-6,4):
		var s: Dictionary = b.samples[i]
		_at(s)
		var x: float = b.side*(b.width*.5+b.margin+C.SHELF_EXTRA*.5)
		var n: int = i/4  # counts the pieces, to alternate colours
		var col: Color = look.pair[n%2]
		_box(x,.7,0,8,1.4,4,trim.darkened(.12))
		match room:
			"living":  # standard lamps
				_box(x,5,0,.9,8,.9,ink)
				_lathe(x,7.4,0,[Vector2(4.4,0),Vector2(2.6,5),Vector2(0,5)],[col,CREAM])
				_dot(x,7.3,-3.8,.7,GOLD)
			"bath":  # toothbrushes
				_box(x,6.2,0,1.5,10.4,1.3,col)
				_box(x,10,-1.6,1.9,3.8,2,Color.WHITE)
				_box(x,10,-1.7,2.0,1.2,2.1,SKY)
				_lathe(x,.9,0,[Vector2(2.4,0),Vector2(2.8,4.4)],[CREAM])
			"backyard":  # sunflowers along a picket fence
				for k in range(-3,4):
					_box(x+k*1.3,2.8,1,.9,4.2-.5*(k%2),.4,CREAM)
				_box(x,3.2,1.3,9.4,.7,.3,CREAM)
				_box(x,5.6,0,.6,8,.6,LEAF)
				_star(x,10,-.1,4.4,col)
				_ring(x,10,-.2,3.2,3.2,col.lightened(.15))
				_dot(x,10,-.4,1.8,TIMBER.darkened(.3))
			"bedroom":  # star night-lights
				_box(x,4,0,.9,6,.9,CREAM)
				_star(x,9,0,4.8,col.lightened(.1))
				_star(x,9,-.25,3.5,trim)
			"attic":  # oil paintings
				_box(x,6.4,0,9.4,8.4,.9,trim)
				_box(x,6.4,-.3,7.6,6.6,.6,Color("28405a") if n%2 else Color("d98b56"))
				_dot(x+1.8,8,-.7,1.1,CREAM)
				Art.quad(st,_v(x-3.7,3.2,-.72),_v(x+3.7,3.2,-.72),_v(x-1.2,7.2,-.72),_v(x+.4,5.6,-.72),col.darkened(.2))
			"cafe":  # pavement parasols
				_box(x,5,0,.8,8.6,.8,CREAM)
				for k in 12:
					_wedge(x,k,col if k%2 else CREAM)
			"vet":  # heart monitors
				_box(x,6,0,9.6,7.6,2,CREAM)
				_box(x,6.2,-1.05,8.4,5.8,.3,INK)
				var beat := [Vector2(-4,0),Vector2(-1.6,0),Vector2(-.7,2.2),Vector2(.3,-1.9),Vector2(1.1,0),Vector2(4,0)]
				for k in beat.size()-1:
					var p := _v(x-beat[k].x,6.2+beat[k].y,-1.4)
					var q := _v(x-beat[k+1].x,6.2+beat[k+1].y,-1.4)
					Art.quad(st,p,p+up*.6,q,q+up*.6,MINT if n%2 else col)
			"laundry":  # giant pegs
				for h in [-1,1]:
					_box(x+h*1.1,6,0,1.7,10.4,2,trim if n%2 else col)
				_ring(x,7,-1.1,1.9,.7,SKY)
				_box(x,3,-.2,3.6,.7,2.2,SKY.darkened(.3))
			"petstore":  # goldfish bowls
				_ball(x,6,0,4.6,[Color("5fd6ea"),Color("5fd6ea"),Color("8be6f2"),Color("d8fbff")],.95)
				_ring(x,9.6,-1,2.8,.7,Color.WHITE,0,PI)
				_fish(x,6,-4.9)
			"salon":  # combs
				_box(x,9.6,0,9,2.6,1.1,col)
				for k in 8:
					_box(x-3.9+k*1.12,5.2,0,.6,7,.9,col.lightened(.12))
			"alley":  # neon signs
				_box(x,6,.2,9.4,9,.6,INK)
				_ring(x,6,-.2,4.2,.45,col)
				if n%2:
					_paw(x,5.8,-.3,2.2,trim)
				else:
					_bone(x,6,-1,4.4,trim)
		if i%12 == 0:
			_prop(theme[1],9,_v(x,0,7),-b.side*across)


## One panel of a parasol, k of 12.
func _wedge(x: float, k: int, col: Color) -> void:
	var top := _v(x,11.4,0)
	var a := TAU*k/12
	var b := TAU*(k+1)/12
	Art.quad(st,top,top,_v(x+DISC*cos(a),8.6,DISC*sin(a)),_v(x+DISC*cos(b),8.6,DISC*sin(b)),col)


# ---- Main tunnel ----

func _gallery(g: Dictionary) -> void:
	super._gallery(g)
	var w: float = t.width*.5+C.OFFROAD_MARGIN
	_at(t.samples[g.index])
	if look.tunnel != "":
		_board(look.tunnel,look.mouth,-2.6,4.4)
	# Bumpers in the room's colours pick out both edges of the mouth.
	for side in [-1,1]:
		for y in 3:
			_ball(side*(w+3.4),2.2+y*4.2,-2.4,2.4,[look.pair[y%2]])
