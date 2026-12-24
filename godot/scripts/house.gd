@tool
extends RefCounted
## Turns the bare walls of each course into the room it is named after: fitted furniture along the walls and
## one arrangement inside the loop. Everything except a few models is a single mesh, so a room costs one draw call.
##
## Pieces are placed in a frame: x runs along the wall from its middle, y is up from the floor and z comes out
## into the room. _face() moves the frame to a wall, _spot() to a place on the floor, _over() to a place on the
## main road. Sizes are metres at the karts' scale, where a door is about 280 high.
const Models = preload("res://scripts/models.gd")
const Art = preload("res://scripts/circuit_art.gd")
const Sway = preload("res://scripts/sway.gd")
const C = preload("res://scripts/config.gd")
## Rooms whose main road runs under or through furniture built here, in place of the tunnel in room_art.gd.
const THROUGH := ["living","bedroom","cafe","backyard","laundry","petstore","vet","salon"]
const HEAD := 14.0  ## headroom furniture leaves above the road (m)
const INK := Color("2a2540")
const CREAM := Color("fff3dc")
const WHITE := Color("f7f8fb")
const STEEL := Color("b9c6d3")
const OAK := Color("c48a55")
const WALNUT := Color("7a4a35")
const GLASS := Color("bfe6f7")
const LEAF := Color("5aa354")
const GOLD := Color("ffc54d")
const RED := Color("e5535a")
const MIXED := [Color("e5535a"),Color("ffc54d"),Color("3fb5a8"),Color("4776c9"),Color("fff3dc"),Color("a56cc9")]  ## goods, books and bottles

var st: SurfaceTool
var glass: SurfaceTool  ## see-through pieces: water, tank walls and the shade under furniture; one more draw call
var road  ## the track (track.gd)
var pit: Array[Dictionary] = []  ## the main road's samples in and around the basin
var parent: Node3D  ## models and signs are added here
var at := Transform3D.IDENTITY  ## the current frame
var lo: Vector3  ## the room's low corner: west wall, floor, north wall
var hi: Vector3  ## and its high corner: east wall, top of the walls, south wall
var span := 0.0  ## length of the wall the frame is on (m)
var tall := 0.0  ## height of the walls (m)


## Furnishes a track's room. Does nothing for a track without walls or without a layout here.
func build(track, under: Node3D, look: Material) -> void:
	if not has_method("_"+track.room_id) or not track.has_node("Room/WallNorth"):
		return
	parent = under
	road = track
	for s in track.samples:
		if track.basin_rim.size() and track.basin.grow(70).has_point(Vector2(s.x,s.z)):
			pit.append(s)
	var room: Node = track.get_node("Room")
	lo = Vector3(room.get_node("WallWest").position.x,room.get_node("WallNorth").position.y,room.get_node("WallNorth").position.z)
	tall = room.get_node("WallNorth/Mesh").mesh.size.y
	hi = Vector3(room.get_node("WallEast").position.x,lo.y+tall,room.get_node("WallSouth").position.z)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass = SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	call("_"+track.room_id)
	var house := MeshInstance3D.new()
	house.name = "House"
	house.mesh = st.commit()
	house.material_override = look
	parent.add_child(house)
	var panes: ArrayMesh = glass.commit()
	if panes.get_surface_count():
		var sheet := MeshInstance3D.new()
		sheet.name = "Glass"
		sheet.mesh = panes
		sheet.material_override = look.duplicate()
		sheet.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		parent.add_child(sheet)


# ---- Frames ----

## Moves the frame to a wall: "N", "S", "W" or "E".
func _face(wall: String) -> void:
	var turn: float = {"N":0.0,"S":PI,"W":PI*.5,"E":-PI*.5}[wall]
	var mid := (lo+hi)*.5
	var foot: Vector3 = {"N":Vector3(mid.x,lo.y,lo.z+1.2),"S":Vector3(mid.x,lo.y,hi.z-1.2),
		"W":Vector3(lo.x+1.2,lo.y,mid.z),"E":Vector3(hi.x-1.2,lo.y,mid.z)}[wall]
	at = Transform3D(Basis(Vector3.UP,turn),foot)
	span = hi.x-lo.x if wall in ["N","S"] else hi.z-lo.z


## Moves the frame to a place on the ground the road crosses, turned by `turn` radians.
func _spot(x: float, z: float, turn := 0.0) -> void:
	at = Transform3D(Basis(Vector3.UP,turn),Vector3(x,0,z))


## Moves the frame to the floor under main-road sample i: z runs the way the race goes and x to the driver's left.
func _over(i: int) -> void:
	var s: Dictionary = road.samples[i]
	at = Transform3D(Basis(Vector3.UP,atan2(s.tx,s.tz)),Vector3(s.x,road.floor_at(s.x,s.z),s.z))


## The highest the road reaches within n samples of sample i, counting the raised side of a bend.
func _crest(i: int, n: int) -> float:
	var top := 0.0
	for k in range(i-n,i+n+1):
		var s: Dictionary = road.samples[posmod(k,road.samples.size())]
		top = maxf(top,s.y+(road.width*.5+C.OFFROAD_MARGIN)*absf(s.slope))
	return top


## Whether something at p (in the room) leaves the road through the basin free: beside it, or high enough above it.
func _free(p: Vector3) -> bool:
	for s in pit:
		var reach: float = road.width*.5+C.OFFROAD_MARGIN+2.0
		if Vector2(p.x-s.x,p.z-s.z).length_squared() < reach*reach and p.y < s.y+reach*absf(s.slope)+HEAD:
			return false
	return true


# ---- Shapes ----

func _q(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	Art.quad(st,at*a,at*b,at*c,at*d,col)


## A box standing on y with its back at z. x is its middle.
func _b(x: float, y: float, z: float, w: float, h: float, d: float, col: Color) -> void:
	var a := Vector3(x-w*.5,y,z)
	var u := Vector3(w,0,0)
	var v := Vector3(0,h,0)
	var o := Vector3(0,0,d)
	_q(a+o,a+o+u,a+o+v,a+o+u+v,col)
	_q(a+v,a+v+u,a+v+o,a+v+u+o,col.lightened(.16))
	_q(a,a+v,a+o,a+o+v,col.darkened(.2))
	_q(a+u,a+u+v,a+u+o,a+u+o+v,col.darkened(.2))
	_q(a,a+u,a+o,a+o+u,col.darkened(.36))
	_q(a,a+u,a+v,a+u+v,col.darkened(.28))


## A flat panel facing the room, standing on y.
func _p(x: float, y: float, z: float, w: float, h: float, col: Color) -> void:
	_q(Vector3(x-w*.5,y,z),Vector3(x+w*.5,y,z),Vector3(x-w*.5,y+h,z),Vector3(x+w*.5,y+h,z),col)


## A disc facing the room; y is its centre.
func _disc(x: float, y: float, z: float, r: float, col: Color, n := 18) -> void:
	var c := Vector3(x,y,z)
	for i in range(0,n,2):
		var p := []  # three points on the rim: two triangles share the middle one
		for k in 3:
			var a := TAU*(i+k)/n
			p.append(c+Vector3(cos(a),sin(a),0)*r)
		_q(c,p[0],p[2],p[1],col)


## A turned solid. profile: [radius, height] pairs from the bottom; cols: one colour per band.
func _round(x: float, y: float, z: float, profile: Array, cols: Array, n := 12) -> void:
	var c := Vector3(x,y,z)
	for i in n:
		var a := TAU*i/n
		var b := TAU*(i+1)/n
		var u := Vector3(cos(a),0,sin(a))
		var v := Vector3(cos(b),0,sin(b))
		for j in profile.size()-1:
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j+1]
			var col: Color = cols[j%cols.size()]
			_q(c+u*p.x+Vector3.UP*p.y,c+v*p.x+Vector3.UP*p.y,c+u*q.x+Vector3.UP*q.y,c+v*q.x+Vector3.UP*q.y,col.darkened(.1-.1*sin(a+.6)))


func _drum(x: float, y: float, z: float, r: float, h: float, side: Color, lid: Color, n := 12) -> void:
	_round(x,y,z,[Vector2(r,0),Vector2(r,h),Vector2(0,h)],[side,lid],n)


func _ball(x: float, y: float, z: float, r: float, col: Color, squash := 1.0) -> void:
	var profile := []
	for j in 6:
		var a := PI*(j/5.0-.5)
		profile.append(Vector2(r*cos(a),r*squash*sin(a)))
	_round(x,y,z,profile,[col.darkened(.18),col.darkened(.08),col,col.lightened(.08),col.lightened(.14)],9)


## A mat on the floor, bordered by a second colour. Round if d is 0.
func _rug(x: float, z: float, w: float, d: float, col: Color, edge: Color, y := .06) -> void:
	for ring in [[1.0,edge,0.0],[.88,col,.03]]:
		if d > 0.0:
			var a := Vector3(w*.5,0,0)
			var b := Vector3(0,0,d*.5)
			var inset: float = (1.0-ring[0])*minf(w,d)*.5  # the border is equally wide on all sides
			a.x -= inset
			b.z -= inset
			var c := Vector3(x,y+ring[2],z)
			_q(c-a-b,c+a-b,c-a+b,c+a+b,ring[1])
		else:
			_round(x,y+ring[2],z,[Vector2(w*.5*ring[0],0),Vector2(0,0)],[ring[1]],28)


## One of the game's models, `size` metres along `axis`, facing out into the room.
func _model(id: String, size: float, x: float, y: float, z: float, turn := 0.0, axis := "y") -> Node3D:
	var node := Models.fitted("prop-"+id,size,axis)
	var grow := node.scale
	node.transform = at*Transform3D(Basis(Vector3.UP,turn),Vector3(x,y,z))
	node.scale = grow
	parent.add_child(node)
	return node


func _sign(words: String, x: float, y: float, z: float, h: float, back: Color, ink := CREAM) -> void:
	_b(x,y-h*.8,z-1.5,words.length()*h*.62+h,h*1.6,1.5,back)
	var label := Label3D.new()
	label.text = words
	label.font_size = 96
	label.outline_size = 0
	label.modulate = ink
	label.pixel_size = h/96.0
	label.transform = at*Transform3D(Basis.IDENTITY,Vector3(x,y,z+.6))
	parent.add_child(label)


## A repeatable number from 0 to 1, so shelves are filled the same way every time.
func _vary(n: float) -> float:
	return absf(fposmod(sin(n*12.9898)*43758.5,1.0))


## A see-through panel; the alpha of col says how much shows.
func _pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	Art.quad(glass,at*a,at*b,at*c,at*d,col)


## Shade on the floor under a piece of furniture.
func _shade(x: float, z: float, w: float, d: float) -> void:
	_pane(Vector3(x-w*.5,.05,z-d*.5),Vector3(x+w*.5,.05,z-d*.5),Vector3(x-w*.5,.05,z+d*.5),Vector3(x+w*.5,.05,z+d*.5),Color(.08,.05,.16,.34))


## Water filling the basin to `y` (below 0 is below the floor).
func _water(y: float, col: Color) -> void:
	var edge: PackedVector2Array = road._outline(-y*C.BASIN_LEAN+.2)
	glass.set_color(col)
	for k in Geometry2D.triangulate_polygon(edge):
		glass.add_vertex(Vector3(edge[k].x,y,edge[k].y))


## A raised lip round the basin, `w` wide and `h` high, left out where the road crosses it.
func _lip(w: float, h: float, col: Color) -> void:
	var inner: PackedVector2Array = road.basin_rim
	var outer: PackedVector2Array = road._outline(-w)
	at = Transform3D.IDENTITY
	for k in inner.size():
		var n := (k+1)%inner.size()
		var steps := maxi(1,ceili(inner[k].distance_to(inner[n])/8.0))  # short pieces, so the gap fits the road
		for j in steps:
			var a := inner[k].lerp(inner[n],float(j)/steps)
			var b := inner[k].lerp(inner[n],float(j+1)/steps)
			var c := outer[k].lerp(outer[n],float(j)/steps)
			var d := outer[k].lerp(outer[n],float(j+1)/steps)
			if not _free(Vector3(a.x,0,a.y)) or not _free(Vector3(b.x,0,b.y)):
				continue
			_q(Vector3(a.x,h,a.y),Vector3(b.x,h,b.y),Vector3(c.x,h,c.y),Vector3(d.x,h,d.y),col)
			_q(Vector3(a.x,-1,a.y),Vector3(b.x,-1,b.y),Vector3(a.x,h,a.y),Vector3(b.x,h,b.y),col.darkened(.1))
			_q(Vector3(c.x,-1,c.y),Vector3(d.x,-1,d.y),Vector3(c.x,h,c.y),Vector3(d.x,h,d.y),col.darkened(.18))


## Beams across the basin from north to south, every `gap` metres, wherever they leave room for the road.
func _bars(gap: float, w: float, h: float, y: float, col: Color) -> void:
	var box: Rect2 = road.basin
	at = Transform3D.IDENTITY
	for i in range(1,int(box.size.x/gap)+1):
		var x := box.position.x+(i-.5)*gap
		var steps := ceili(box.size.y/10.0)
		var z := box.size.y/steps
		for j in steps:
			var mid := box.position.y+z*(j+.5)
			if x < box.end.x-w and _free(Vector3(x,y,mid-z*.5)) and _free(Vector3(x,y,mid+z*.5)):
				_b(x,y,mid-z*.5,w,h,z,col)


## A wall facing -z with a round hole for the road: w by h, the hole's centre at cy and its radius r.
func _holed(z: float, w: float, h: float, cy: float, r: float, col: Color, see_through := false) -> void:
	var turns: Array[float] = []
	for k in 32:
		turns.append(TAU*k/32)
	for corner in [Vector2(w*.5,h-cy),Vector2(-w*.5,h-cy),Vector2(-w*.5,-cy),Vector2(w*.5,-cy)]:
		turns.append(fposmod(corner.angle(),TAU))
	turns.sort()
	var ends := []  # where the line at each angle meets the hole and the wall's edge
	for a in turns:
		var u := Vector2.from_angle(a)
		var reach := minf(w*.5/maxf(.0001,absf(u.x)),((h-cy) if u.y > 0.0 else cy)/maxf(.0001,absf(u.y)))
		ends.append([Vector3(u.x*r,cy+u.y*r,z),Vector3(u.x*reach,cy+u.y*reach,z)])
	for k in ends.size():
		var n: Array = ends[(k+1)%ends.size()]
		if see_through:
			_pane(ends[k][0],n[0],ends[k][1],n[1],col)
		else:
			_q(ends[k][0],n[0],ends[k][1],n[1],col)


## The inside of a round passage from z0 to z1, striped with cols. Only the part above y = 0 is drawn.
func _bore(z0: float, z1: float, cy: float, r: float, cols: Array, see_through := false) -> void:
	for k in 24:
		var a := Vector2.from_angle(TAU*k/24)*r+Vector2(0,cy)
		var b := Vector2.from_angle(TAU*(k+1)/24)*r+Vector2(0,cy)
		if maxf(a.y,b.y) < 0.0:
			continue
		var p := [Vector3(a.x,a.y,z0),Vector3(b.x,b.y,z0),Vector3(a.x,a.y,z1),Vector3(b.x,b.y,z1)]
		if see_through:
			_pane(p[0],p[1],p[2],p[3],cols[k%cols.size()])
		else:
			_q(p[0],p[1],p[2],p[3],cols[k%cols.size()])


## A raised ring round a hole, facing -z.
func _collar(z: float, cy: float, r: float, w: float, col: Color) -> void:
	for k in 32:
		var u := Vector2.from_angle(TAU*k/32)
		var v := Vector2.from_angle(TAU*(k+1)/32)
		var c := Vector3(0,cy,z)
		var a := Vector3(u.x,u.y,0)
		var b := Vector3(v.x,v.y,0)
		var tint := col.darkened(.12-.12*u.y)
		_q(c+a*r+Vector3(0,0,-4),c+b*r+Vector3(0,0,-4),c+a*(r+w),c+b*(r+w),tint)
		_q(c+a*r+Vector3(0,0,-4),c+b*r+Vector3(0,0,-4),c+a*r,c+b*r,tint.darkened(.3))


## A chair facing +z whose seat is h high.
func _chair(x: float, z: float, turn: float, h: float, col: Color, wood := WALNUT) -> void:
	var old := at
	at = at*Transform3D(Basis(Vector3.UP,turn),Vector3(x,0,z))
	var w := h*.95
	for i in [-1,1]:
		for j in [-1,1]:
			_b(i*w*.42,0,j*w*.42-2.5,5,h if j > 0 else h*2.1,5,wood)
	_b(0,h,-w*.5,w,7,w,col)
	_b(0,h*1.35,-w*.5,w*.8,h*.7,5,col.lightened(.08))
	at = old


# ---- Fittings ----

## Skirting and cornice on all four walls, and a ceiling with rows of lamps.
func _finish(trim: Color, ceiling: Color, lamp := CREAM) -> void:
	for wall in ["N","S","W","E"]:
		_face(wall)
		_b(0,0,0,span,14,2.4,trim)
		_b(0,tall-12,0,span,12,6,trim)
	at = Transform3D(Basis.IDENTITY,Vector3(lo.x,hi.y,lo.z))
	var size := hi-lo
	_q(Vector3.ZERO,Vector3(size.x,0,0),Vector3(0,0,size.z),Vector3(size.x,0,size.z),ceiling)
	for i in 4:
		for j in 3:
			var c := Vector3(size.x*(i+.5)/4,-.8,size.z*(j+.5)/3)
			_round(c.x,c.y,c.z,[Vector2(34,.4),Vector2(28,0),Vector2(0,0)],[trim,lamp],16)


## A framed window with a view, and curtains unless cloth is transparent. y is the bottom of the glass.
func _window(x: float, y: float, w: float, h: float, frame: Color, cloth := Color.TRANSPARENT, sky := GLASS, land := LEAF) -> void:
	_b(x,y-7,0,w+14,h+14,3,frame)
	_p(x,y,3.2,w,h,sky)
	_p(x,y+h*.62,3.25,w,h*.38,sky.darkened(.07))
	if land.a > 0.0:
		_p(x,y,3.3,w,h*.16,land)
		_ellipse_hill(x-w*.22,y+h*.15,w*.24,h*.14,land)
		_ellipse_hill(x+w*.2,y+h*.15,w*.28,h*.09,land.darkened(.08))
	_b(x,y,3,4,h,2,frame)
	_b(x,y+h*.6,3,w,4,2,frame)
	_b(x,y-11,0,w+34,6,14,frame.lightened(.1))
	if cloth.a > 0.0:
		_b(x,y+h+14,4,w+92,5,5,WALNUT)
		for side in [-1,1]:
			for k in 6:
				var cx: float = x+side*(w*.5-14+k*9.5)
				_b(cx,y-34,5+k%2*3,9.6,h+48,3,cloth.darkened(.12*(k%2)))
			_b(x+side*(w*.5+9),y+h*.22,12,60,5,2,GOLD)


func _ellipse_hill(x: float, y: float, w: float, h: float, col: Color) -> void:
	for i in 8:
		var a := PI*i/8
		var b := PI*(i+1)/8
		_q(Vector3(x,y,3.3),Vector3(x,y,3.3),Vector3(x+cos(a)*w,y+sin(a)*h,3.3),Vector3(x+cos(b)*w,y+sin(b)*h,3.3),col)


func _door(x: float, w: float, h: float, col: Color, frame := WHITE, glass := false) -> void:
	_b(x,0,0,w+22,h+11,4,frame)
	_b(x,0,4,w,h,2,col)
	for row in 2:
		var y: float = h*(.08+row*.42)
		for side in [-1,1]:
			_p(x+side*w*.23,y,6.2,w*.36,h*(.34 if row == 0 else .44),GLASS if glass and row else col.darkened(.14))
	_ball(x+w*.4,h*.46,8,4,GOLD)


## A run of fitted units from x0 to x1 with doors, handles, a plinth and a worktop. y > 0 hangs it on the wall.
func _units(x0: float, x1: float, y: float, h: float, d: float, col: Color, top: Color, unit := 90.0, drawers := false) -> void:
	var n := maxi(1,roundi((x1-x0)/unit))
	var w := (x1-x0)/n
	var foot := 9.0 if y == 0.0 else 0.0
	if foot > 0:
		_b((x0+x1)*.5,0,0,x1-x0-4,foot,d-6,INK)
	_b((x0+x1)*.5,y+foot,0,x1-x0,h-foot-5,d,col.darkened(.16))
	_b((x0+x1)*.5,y+h-5,0,x1-x0+4,5,d+4,top)
	for i in n:
		var cx := x0+w*(i+.5)
		var rows := 3 if drawers and i%2 else 1
		for r in rows:
			var ph := (h-foot-9)/rows
			_b(cx,y+foot+2+r*ph,d,w-5,ph-3,1.6,col)
			if rows > 1:
				_b(cx,y+foot+ph*(r+.62),d+1.6,w*.34,3,2.6,STEEL)
			else:
				_b(cx+w*.34*(1 if i%2 else -1),y+foot+(h-foot)*(.55 if y == 0.0 else .1),d+1.6,3,h*.24,2.6,STEEL)


## Open shelving filled with one kind of goods: books, jars, tins, boxes, towels, toys, bottles, plates or bags.
func _shelves(x: float, w: float, h: float, d: float, rows: int, goods: String, frame: Color, y := 0.0) -> void:
	_b(x,y,0,w,h,2,frame.darkened(.3))
	for side in [-1,1]:
		_b(x+side*(w*.5-2),y,0,4,h,d,frame)
	var step := (h-5)/rows
	for r in rows+1:
		_b(x,y+r*step,0,w,5,d,frame)
	for r in rows:
		_goods(x-w*.5+6,x+w*.5-6,y+r*step+5,step-8,d,goods,r*7.0+x)


## A row of goods from x0 to x1 on a surface at y, at most h high.
func _goods(x0: float, x1: float, y: float, h: float, d: float, goods: String, seed := 0.0) -> void:
	var x := x0
	var i := 0
	var widest: float = {"books":4.0,"jars":minf(h*.62,30),"tins":minf(h*.55,26),"boxes":h*.8,"towels":h*1.1,"toys":h*.72,
		"bottles":minf(h*.42,24),"plates":h*.92,"bags":h*.7}[goods]  # room one item needs
	while x+widest <= x1:
		var v := _vary(seed+i)
		var col: Color = MIXED[int(v*97)%MIXED.size()]
		var w := 0.0  # width this item takes up
		match goods:
			"books":
				w = minf(5+v*6,x1-x)
				var tall_one := h*(.68+.28*_vary(seed+i*3.1))
				_b(x+w*.5,y,d*.25,w-.6,tall_one,d*.6,col)
				_p(x+w*.5,y+tall_one*.7,d*.85+.2,w-.6,tall_one*.08,CREAM)
			"jars":
				w = minf(h*.62,30)
				_drum(x+w*.5,y,d*.55,w*.38,h*.62,[CREAM,GLASS,col][i%3],col.darkened(.1),8)
				_drum(x+w*.5,y+h*.62,d*.55,w*.42,h*.14,col,col.lightened(.1),8)
			"tins":
				w = minf(h*.55,26)
				for k in 2:
					_drum(x+w*.5,y+k*h*.4,d*.55,w*.42,h*.36,MIXED[(i/3+k)%4],STEEL,8)
					_p(x+w*.5,y+k*h*.4+h*.1,d*.55+w*.43,w*.4,h*.16,CREAM)
			"boxes":
				w = h*.8
				_b(x+w*.5,y,d*.15,w*.88,h*(.55+.35*v),d*.7,OAK.lightened(.18*v))
				_p(x+w*.5,y+h*.18,d*.85+.2,w*.4,h*.2,CREAM)
			"towels":
				w = h*1.1
				for k in 3:
					_b(x+w*.5,y+k*h*.27,d*.15,w*.86,h*.25,d*.75,MIXED[(i+k)%5])
			"toys":
				w = h*.72
				if i%3 == 1:
					_ball(x+w*.5,y+h*.32,d*.5,h*.32,col)
				elif i%3 == 2:
					for k in 3:
						_drum(x+w*.5,y+k*h*.22,d*.5,h*(.3-k*.07),h*.2,MIXED[(i+k)%4],MIXED[(i+k)%4].lightened(.2),10)
				else:
					_b(x+w*.5,y,d*.25,h*.5,h*.5,h*.5,col)
					_p(x+w*.5,y+h*.1,d*.25+h*.5+.3,h*.3,h*.3,CREAM)
			"bottles":
				w = minf(h*.42,24)
				_drum(x+w*.5,y,d*.55,w*.36,h*.6,col,col.lightened(.2),8)
				_drum(x+w*.5,y+h*.6,d*.55,w*.14,h*.26,CREAM,INK,6)
			"plates":
				w = h*.92
				_disc(x+w*.5,y+h*.46,d*.4,h*.44,CREAM)
				_disc(x+w*.5,y+h*.46,d*.4+.4,h*.34,[Color("3fb5a8"),RED][i%2])
				_disc(x+w*.5,y+h*.46,d*.4+.8,h*.27,CREAM)
			"bags":
				w = h*.7
				_b(x+w*.5,y,d*.1,w*.86,h*.86,d*.7,col)
				_b(x+w*.5,y+h*.86,d*.35,w*.86,h*.08,d*.2,col.darkened(.25))
				_disc(x+w*.5,y+h*.42,d*.8+.4,w*.26,CREAM,10)
		x += w
		i += 1


func _picture(x: float, y: float, w: float, h: float, frame: Color, art: Color) -> void:
	_b(x,y,0,w,h,4,frame)
	_p(x,y+w*.07,4.2,w*.86,h-w*.14,CREAM)
	_p(x,y+w*.13,4.4,w*.74,h-w*.26,art)
	_disc(x+w*.16,y+h*.64,4.6,w*.1,GOLD,12)
	_q(Vector3(x-w*.37,y+w*.13,4.7),Vector3(x+w*.37,y+w*.13,4.7),Vector3(x-w*.1,y+h*.55,4.7),Vector3(x+w*.12,y+h*.42,4.7),art.darkened(.3))


## A lamp on a cord from the ceiling; drop is how far below it the shade ends.
func _pendant(x: float, z: float, drop: float, r: float, col: Color) -> void:
	var top := hi.y-at.origin.y
	_b(x,top-drop,z-.6,1.2,drop,1.2,INK)
	_round(x,top-drop-r*.8,z,[Vector2(r,0),Vector2(r*.36,r*.72),Vector2(r*.1,r*.86)],[col,col.darkened(.2)],14)
	_ball(x,top-drop-r*.72,z,r*.34,GOLD.lightened(.5))


func _plant(x: float, z: float, h: float, pot := Color("c9643a")) -> void:
	_round(x,0,z,[Vector2(h*.13,0),Vector2(h*.18,h*.26),Vector2(0,h*.26)],[pot,WALNUT],10)
	for k in 7:
		var a := k*2.4
		var r := h*(.1+.04*(k%3))
		_ball(x+cos(a)*r,h*(.42+k*.075),z+sin(a)*r,h*.16*(1.0-k*.06),LEAF.darkened(.06*(k%3)))


func _table(x: float, z: float, w: float, d: float, h: float, col: Color) -> void:
	_b(x,h-6,z-d*.5,w,6,d,col)
	for i in [-1,1]:
		for j in [-1,1]:
			_b(x+i*(w*.5-6),0,z+j*(d*.5-6)-3,6,h-6,6,col.darkened(.18))


func _round_table(x: float, z: float, r: float, h: float, top: Color, leg: Color) -> void:
	_round(x,0,z,[Vector2(r*.5,0),Vector2(r*.5,3),Vector2(4,6),Vector2(4,h-5),Vector2(r,h-5),Vector2(r,h),Vector2(0,h)],[leg,leg,leg,leg.darkened(.3),top.darkened(.15),top],20)


## A padded wall bench.
func _bench(x: float, w: float, col: Color) -> void:
	_b(x,0,0,w,34,44,WALNUT)
	_b(x,34,0,w,12,46,col)
	var n := maxi(1,roundi(w/60))
	for i in n:
		_b(x-w*.5+w*(i+.5)/n,48,0,w/n-3,50,12,col.lightened(.08*(i%2)))


## Shop windows either side of a glazed door, looking out on a street.
func _shopfront(frame: Color, words: String, sky: Color, night := false) -> void:
	var pane := (span-200)*.5
	for side in [-1,1]:
		var x: float = side*(80+pane*.5)
		_b(x,0,0,pane,42,8,frame.darkened(.15))
		_window(x,48,pane-20,tall*.5,frame,Color.TRANSPARENT,sky,Color("8d93a8"))
		# Houses across the street.
		for k in 5:
			var hx: float = x+(k-2)*(pane-40)/5
			var hh: float = tall*(.2+.14*_vary(k+side*3))
			_p(hx,48,3.4,(pane-50)/5.4,hh,[Color("e8a37c"),Color("9fb8d9"),Color("e7cf8d"),Color("c79ac9"),Color("a9c9a4")][k])
			for r in 2:
				_p(hx,60+r*hh*.4,3.6,14,hh*.2,GOLD if night else WHITE)
	_door(0,118,tall*.62,frame,frame.lightened(.2),true)
	_sign(words,0,tall*.62+44,9,30,frame)


# ---- The rooms ----

func _kitchen() -> void:
	var paint := Color("8fc1b5")
	var stone := Color("f4e6cf")
	_finish(WHITE,Color("fff8ea"))
	# Sink under the window.
	_face("S")
	var side := span*.5
	_units(-side,side,0,140,120,paint,stone,100,true)
	_p(0,140,1.4,span,120,Color("dff0ee"))
	for k in range(1,5):
		_p(0,140+k*24,1.6,span,1.4,WHITE)
	_window(0,190,330,210,WHITE,Color("f08a5b"))
	_b(0,140.4,24,190,2.4,84,STEEL)
	for s in [-1,1]:
		_b(s*46,141,34,80,2.4,62,STEEL.darkened(.35))
	_model("faucet",74,0,142,18)
	for s in [-1,1]:
		_units(s*side*.62-side*.24,s*side*.62+side*.24,300,170,64,paint,WHITE,100)
	_goods(-side*.86,-side*.42,140,52,60,"jars",3)
	_goods(side*.4,side*.62,140,62,60,"bottles",5)
	# Cooker, hood and a rail of pans.
	_face("N")
	side = span*.5
	_units(-side,-86,0,140,120,paint,stone,100,true)
	_units(86,side,0,140,120,paint,stone,100,true)
	_p(0,140,1.4,span,160,Color("dff0ee"))
	_b(0,0,0,168,142,124,Color("394056"))
	_b(0,22,124,140,70,2,INK)
	_p(0,34,126.4,112,42,Color("ffa24a"))
	_b(0,98,126,130,5,5,STEEL)
	for k in 5:
		_disc(-52+k*26,122,125,7,STEEL,10)
	for s in [-1,1]:
		for z in [38,88]:
			_drum(s*42,142,z,24,2.5,INK,Color("5b6078"),14)
	_drum(-42,145,40,25,30,RED,RED.darkened(.4),16)
	_b(-42,164,64,8,5,16,INK)
	_round(42,145,88,[Vector2(20,0),Vector2(27,9),Vector2(24,9),Vector2(18,3),Vector2(0,3)],[INK,INK,INK.lightened(.2)],16)
	_b(42,151,112,6,4,42,WALNUT)
	_q(Vector3(-90,300,100),Vector3(90,300,100),Vector3(-42,390,60),Vector3(42,390,60),STEEL)
	for s in [-1,1]:
		_q(Vector3(s*90,300,0),Vector3(s*90,300,100),Vector3(s*42,390,0),Vector3(s*42,390,60),STEEL.darkened(.18))
	_b(0,290,0,184,12,104,STEEL.lightened(.1))
	_b(0,390,0,84,tall-390,60,STEEL.darkened(.06))
	for s in [-1,1]:
		_units(s*side*.6-side*.3,s*side*.6+side*.3,300,170,64,paint,WHITE,100)
	_goods(side*.3,side*.7,140,56,60,"jars",11)
	_model("toaster",62,-side*.45,140,60)
	# Fridge, larder and shelves of plates.
	_face("E")
	side = span*.5
	_model("fridge",430,-side*.34,0,96)
	_units(-side*.98,-side*.6,0,430,110,paint,WHITE,110)
	_units(-side*.1,side*.98,0,140,110,paint,stone,100,true)
	_shelves(side*.42,side*.86,170,44,2,"plates",OAK,250)
	_model("kettle",72,side*.2,140,56)
	_goods(side*.5,side*.8,140,48,56,"jars",21)
	# Door, clock and a dresser.
	_face("W")
	side = span*.5
	_door(-side*.62,170,390,Color("e8b04a"))
	_units(-side*.2,side*.8,0,140,100,OAK,WALNUT,100,true)
	_shelves(side*.3,side*.92,260,40,3,"plates",OAK,150)
	_disc(-side*.32,430,3,46,INK,24)
	_disc(-side*.32,430,3.6,40,CREAM,24)
	_b(-side*.32,430,4,4,30,1,INK)
	_b(-side*.32+10,428,4,22,4,1,INK)
	# The road dives through the island's sink: suds, a tap that is left running, and plates in the corner.
	_lip(9,3,STEEL.lightened(.25))
	_water(2.4-road.basin_depth,Color(.45,.8,.95,.6))
	var box: Rect2 = road.basin
	at = Transform3D.IDENTITY
	for k in 60:
		var p: Vector2 = road._outline(14+8*_vary(k*2.3))[int(_vary(k)*road.basin_rim.size())]
		var spot := Vector3(p.x+26*(_vary(k+5)-.5),1.5-road.basin_depth,p.y+26*(_vary(k+8)-.5))
		var size := 3+5*_vary(k*3)
		if _free(spot+Vector3(size,0,size)) and _free(spot-Vector3(size,0,size)):
			_ball(spot.x,spot.y+size*.4,spot.z,size,WHITE.darkened(.05*(k%3)))
	_spot(box.position.x+44,box.end.y-44)
	at.origin.y = -road.basin_depth
	for k in 7:
		_round(k%2*2,k*3.4,k%3,[Vector2(13,0),Vector2(25,4),Vector2(22,4),Vector2(12,1.5),Vector2(0,1.5)],[CREAM,[RED,Color("3fb5a8")][k%2],CREAM,CREAM],16)
	_spot(box.end.x+15,box.position.y+48,-PI*.5)
	_round(0,0,0,[Vector2(16,0),Vector2(12,6),Vector2(8,8),Vector2(8,60),Vector2(0,64)],[STEEL,STEEL.lightened(.2)],14)
	_b(0,54,0,11,10,62,STEEL.lightened(.12))
	_b(0,44,52,11,12,11,STEEL)
	_b(14,22,-4,26,6,8,STEEL.lightened(.2))
	_pane(Vector3(-4,44,57),Vector3(4,44,57),Vector3(-6,-road.basin_depth,60),Vector3(6,-road.basin_depth,60),Color(.7,.92,1,.7))
	# On the worktop, breakfast on a tray.
	_spot(113,424,.25)
	_b(0,0,-46,140,4,92,OAK)
	_b(0,4,-40,126,.6,80,OAK.lightened(.25))
	_model("kettle",46,-28,5,-6)
	_model("mug",24,34,5,-16,.6)
	_model("mug",24,30,5,22,-.4)


func _living() -> void:
	var trim := Color("f3ead7")
	_finish(trim,Color("fdf6e6"))
	# Fireplace between two bookcases.
	_face("N")
	var brick := Color("b5624a")
	_b(0,0,0,250,tall-12,46,Color("e6d5b8"))
	_b(0,0,46,230,130,16,brick)
	for r in 6:
		_p(0,14+r*20,62.3,230,1.6,brick.lightened(.25))
	_b(0,0,62,126,92,1,INK)
	for k in 5:
		_round(-34+k*17,8,58,[Vector2(9,0),Vector2(11,12),Vector2(0,44+14*(k%2))],[Color("ff7a2f"),GOLD],6)
	for s in [-1,1]:
		_b(s*18,0,56,60,9,10,WALNUT)
	_b(0,0,62,190,5,34,Color("8a8d99"))
	_b(0,130,40,266,12,42,WALNUT)
	_picture(0,172,150,120,GOLD,Color("5fa9c9"))
	_goods(-110,-74,142,34,66,"jars",4)
	_goods(74,112,142,30,66,"books",8)
	for s in [-1,1]:
		_shelves(s*270,250,310,50,5,"books",WALNUT)
		_window(s*490,130,120,170,WHITE,Color("d86f7c"))
	# Television wall.
	_face("S")
	_units(-230,230,0,52,74,WALNUT,OAK,92)
	_model("tv",150,0,52,40)
	for s in [-1,1]:
		_b(s*150,52,18,34,74,34,INK)
		_disc(s*150,104,52.4,10,STEEL,12)
		_disc(s*150,74,52.4,14,STEEL,12)
		_picture(s*280,190,96,120,WALNUT,[Color("e5935a"),Color("6a86c9")][(s+1)/2])
		_plant(s*300,44,130)
		_window(s*450,110,150,190,WHITE,Color("d86f7c"))
	# A window seat to the west; the door and a reading corner to the east.
	_face("W")
	_window(0,120,330,190,WHITE,Color("d86f7c"))
	_bench(0,340,Color("4b9c95"))
	_shelves(-320,170,290,46,5,"books",WALNUT)
	_picture(300,150,120,150,GOLD,Color("4b9c95"))
	_face("E")
	_door(-300,130,292,Color("e9dcc3"))
	_model("armchair",124,60,0,56)
	_model("lamp",140,170,0,44)
	_shelves(320,190,290,46,5,"books",WALNUT)
	_picture(60,190,150,100,WALNUT,Color("d98b56"))
	# The road runs under the sofa and on under the coffee table.
	var cloth := Color("2f8f8a")
	_over(63)
	var y := _crest(63,20)+HEAD  # underside of the seat
	_shade(0,0,330,130)
	for i in [-1,1]:
		for j in [-1,1]:
			_round(i*146,0,j*50,[Vector2(6,0),Vector2(9,y)],[WALNUT],8)
		_b(i*150,y,-66,42,72,132,cloth.lightened(.05))
		_b(i*150,y+72,-62,46,8,124,cloth.lightened(.16))
	_b(0,y,-62,262,24,124,cloth.darkened(.12))
	_b(0,y+20,-66,262,100,36,cloth)
	for i in 3:
		_b((i-1)*86,y+24,-30,83,20,94,Color("ffc75a").lightened(.12*(i%2)))
		_b((i-1)*86,y+44,-32,80,62,18,Color("ffc75a").darkened(.08*(i%2)))
	_model("teddy",62,-94,y+44,14)
	_b(92,y+44,-12,46,44,14,RED)
	_over(91)
	y = _crest(91,11)+HEAD
	_shade(0,0,210,80)
	_table(0,0,210,80,y+7,OAK)
	_model("mug",30,-62,y+7,10,.7)
	for i in 3:
		_b(44+i*2,y+7+i*6,-22+i*2,58,6,42,MIXED[i])
	# A rug and the knitting inside the loop.
	_spot(-30,142)
	_rug(0,0,270,180,Color("f4d6b6"),Color("c94f4a"))
	_model("yarnbasket",64,0,.1,0)


func _bath() -> void:
	var tile := Color("cfe9f4")
	_finish(WHITE,Color("f4fbff"))
	# Shower riser over the tub, a frosted window and a shelf of bottles.
	_face("N")
	_window(-330,300,260,190,WHITE,Color.TRANSPARENT,Color("e4f4fa"),Color.TRANSPARENT)
	_b(0,120,4,8,370,8,STEEL)
	_b(0,482,4,8,8,250,STEEL)
	_round(0,462,250,[Vector2(46,0),Vector2(40,8),Vector2(8,20)],[STEEL,STEEL.lightened(.1)],20)
	_b(0,180,4,90,20,18,STEEL)
	for s in [-1,1]:
		_round(s*50,180,20,[Vector2(13,0),Vector2(13,20),Vector2(0,20)],[[RED,Color("4776c9")][(s+1)/2],STEEL],10)
	_b(190,250,0,220,7,40,WHITE)
	_goods(90,290,257,64,36,"bottles",3)
	_shelves(480,220,330,60,4,"towels",WHITE)
	# Curtain rail round the tub, with the curtain drawn back at one end.
	at = Transform3D(Basis.IDENTITY,Vector3(0,lo.y,0))
	for z in [-300,300]:
		_b(0,530,z,1000,6,6,STEEL)
	for x in [-500,500]:
		_b(x,530,-300,6,6,600,STEEL)
	for z in [-300,300]:
		for k in 13:
			_b(-494+k*13,120,z+(k%2)*6,13.4,410,4,[Color("ff8f8a"),CREAM][k%2])
	# Double basins under a lit mirror.
	_face("S")
	_units(-300,300,0,150,110,Color("5fa3b8"),WHITE,100,true)
	_b(0,215,0,540,200,5,STEEL)
	_p(0,223,5.4,524,184,Color("dff3fb"))
	_q(Vector3(-200,223,5.8),Vector3(-140,223,5.8),Vector3(-90,407,5.8),Vector3(-30,407,5.8),WHITE)
	for k in 7:
		_ball(-240+k*80,438,10,13,GOLD.lightened(.55))
	for s in [-1,1]:
		_round(s*140,150,62,[Vector2(34,0),Vector2(54,20),Vector2(50,20),Vector2(30,5),Vector2(0,5)],[WHITE,WHITE,tile,tile],20)
		_model("faucet",52,s*140,150,14)
	_drum(0,150,50,13,28,Color("ffb3a0"),INK,12)
	for k in 3:
		_b(-6+k*6,168,48+k*2,3,40,3,MIXED[k])
	_goods(-60,-24,150,48,56,"bottles",7)
	_model("soap",20,46,150,64)
	_plant(400,60,230)
	_window(-500,250,200,200,WHITE,Color("ff8f8a"),Color("e4f4fa"),Color.TRANSPARENT)
	# Toilet and door.
	_face("E")
	_model("toilet",250,150,0,100)
	_b(290,150,0,44,8,12,STEEL)
	_round(290,130,16,[Vector2(18,0),Vector2(18,34),Vector2(0,34)],[WHITE,tile],14)
	_picture(150,320,110,110,WHITE,Color("3fb5a8"))
	_door(-230,180,400,Color("5fa3b8"))
	# Heated towel rail and a linen basket.
	_face("W")
	for s in [-1,1]:
		_b(s*90,60,6,8,360,8,STEEL)
	for k in 8:
		_b(0,80+k*44,8,180,6,6,STEEL)
	for k in 3:
		_b(0,130+k*110,14,140,86,8,MIXED[[0,4,2][k]])
		_b(0,142+k*110,22,140,8,1,CREAM)
	_round(260,0,60,[Vector2(44,0),Vector2(54,130),Vector2(56,138),Vector2(0,150)],[OAK,WALNUT,OAK.lightened(.15)],16)
	_shelves(-300,200,260,54,3,"towels",WHITE)
	# The road slides into the bath: ducks, foam, the taps at one end and the plug on its chain.
	_lip(12,5,WHITE)
	_water(2.4-road.basin_depth,Color(.25,.7,.96,.62))
	var box: Rect2 = road.basin
	for duck in [[50.0,.5,.17,2.6],[24.0,.72,.2,2.2],[24.0,.86,.86,-2.2]]:  # size, then how far across and along the bath it floats, then its turn
		_spot(box.position.x+box.size.x*duck[1],box.position.y+box.size.y*duck[2],duck[3])
		var node := _model("rubberduck",duck[0],0,-road.basin_depth,0)
		node.set_script(Sway)
		node.bob = 1.4
		node.sway = .06
	at = Transform3D.IDENTITY
	for k in 70:  # foam gathers along the sides
		var p: Vector2 = road._outline(15+7*_vary(k*2.3))[int(_vary(k)*road.basin_rim.size())]
		var spot := Vector3(p.x+22*(_vary(k+5)-.5),1.5-road.basin_depth,p.y+22*(_vary(k+8)-.5))
		var size := 3+6*_vary(k*3)
		if _free(spot+Vector3(size,0,size)) and _free(spot-Vector3(size,0,size)):
			_ball(spot.x,spot.y+size*.4,spot.z,size,WHITE.darkened(.05*(k%3)))
	_spot(box.position.x-14,box.get_center().y+40,PI*.5)
	_round(0,0,0,[Vector2(17,0),Vector2(13,5),Vector2(9,8),Vector2(9,52),Vector2(0,56)],[STEEL,STEEL.lightened(.2)],14)
	_b(0,40,0,15,13,52,STEEL.lightened(.12))
	_b(0,28,40,13,14,12,STEEL)
	for s in [-1,1]:
		_drum(s*42,0,0,9,16,STEEL,STEEL,10)
		_round(s*42,16,0,[Vector2(15,0),Vector2(15,9),Vector2(0,11)],[WHITE,[RED,Color("4776c9")][(s+1)/2]],10)
	_pane(Vector3(-5,28,46),Vector3(5,28,46),Vector3(-7,-road.basin_depth,50),Vector3(7,-road.basin_depth,50),Color(.6,.88,1,.7))


func _bedroom() -> void:
	var night := Color("26346f")
	var cloth := Color("7d62c4")
	_finish(Color("cfc6ea"),Color("303c86"),GOLD.lightened(.45))
	# The road runs under the bed, which stands out from the wall between two bedside tables.
	_face("E")
	var mid := 58.0  # the bed's middle along this wall
	var long := 480.0  # and how far it reaches into the room
	var under := 50.0  # height of the frame
	_shade(mid,long*.5,250,long)
	_b(mid,0,0,262,250,18,WALNUT)
	for k in 3:
		_b(mid-82+k*82,96,18,76,136,8,cloth.lightened(.08*(k%2)))
		_ball(mid-82+k*82,164,27,5,GOLD)
	for s in [-1,1]:
		_ball(mid+s*124,256,9,13,GOLD)
		_b(mid+s*118,0,long-16,16,132,16,WALNUT)
		_ball(mid+s*118,138,long-8,12,GOLD)
		_b(mid+s*118,under,18,12,18,long-30,WALNUT)
		_b(mid+s*121,under+16,120,8,46,long-150,cloth.darkened(.08))  # the quilt hangs over the side
		var slip := Color("ffb3c7") if s > 0 else Color("a9c6f2")  # this pillow's cover
		for soft in [Vector3(104,16,52),Vector3(94,26,62),Vector3(74,34,54)]:  # stacked sizes round its corners
			_b(mid+s*56,under+72-soft.y*.5,66-soft.z*.5,soft.x,soft.y,soft.z,slip)
		_units(mid+s*196-50,mid+s*196+50,0,96,80,WALNUT,OAK,100,true)
		_model("lamp",96,mid+s*196,96,40)
	_b(mid,under,long-14,232,60,10,WALNUT)
	for k in 11:
		_b(mid,under+4,44+k*40,228,5,14,OAK)  # the slats, seen from below
	_b(mid,under+10,20,232,44,long-36,CREAM)
	_b(mid,under+52,118,240,12,long-134,cloth)
	for k in 5:
		for q in 3:
			_b(mid-76+q*76,under+63.5,142+k*64,70,1.5,58,[Color("ffd97a"),Color("8f78d8"),Color("f7a6c4")][(k+q)%3])
	_model("teddy",104,mid+30,under+64,250,-.5)
	# Things pushed under it, back by the wall.
	for k in 3:
		_crate(mid-66+k*60,44,40,k)
	_ball(mid-30,14,92,14,RED)
	for s in [-1,1]:
		_b(mid+70+s*13,0,70,20,5,46,Color("4b9c95"))
		_ball(mid+70+s*13,7,82,10,Color("4b9c95").lightened(.15),.8)
	_picture(-330,240,150,120,GOLD,Color("5fa9c9"))
	_star_string()
	# The night outside, with a desk under the window.
	_face("S")
	_window(0,210,360,250,WHITE,cloth,night,Color("1a2450"))
	_disc(90,390,3.7,34,CREAM,20)
	_disc(104,400,3.9,29,night.darkened(.07),20)
	for k in 14:
		_disc(-160+k*24,250+_vary(k)*190,4,2.2+2*_vary(k+9),CREAM,6)
	_units(-190,-90,0,130,96,OAK,WHITE,100,true)
	_b(0,124,0,390,7,100,OAK.lightened(.12))
	for z in [6,84]:
		_b(182,0,z,8,124,8,OAK)
	_goods(-170,-60,131,50,60,"books",5)
	_model("lamp",92,120,131,44)
	_model("chair",150,60,0,150,PI)
	_shelves(-360,190,340,60,4,"books",WHITE)
	_shelves(400,190,340,60,4,"toys",WHITE)
	# Wardrobe and chest of drawers.
	_face("W")
	_model("wardrobe",390,-190,0,80)
	_units(30,280,0,130,90,OAK,WHITE,125,true)
	_b(155,170,0,170,190,5,GOLD)
	_p(155,178,5.4,154,174,Color("c9dcf7"))
	_goods(50,140,130,46,50,"bottles",2)
	_model("teddy",70,230,130,44)
	_picture(-390,200,120,150,GOLD,cloth)
	# Door and toy shelves at the foot of the bed.
	_face("N")
	_door(-330,170,370,Color("cfc6ea"))
	_shelves(60,420,250,64,3,"toys",WHITE)
	_star(60,330,3,46,GOLD)
	_shelves(400,180,330,60,4,"books",WHITE)
	at.origin.y += .3
	_rug(0,170,420,170,Color("f7a6c4"),CREAM)
	# A train of building blocks inside the loop.
	_spot(20,142,.35)
	_rug(0,0,230,0,Color("5a68b8"),GOLD)
	for k in 4:
		_b(-66+k*44,8,-17,36,30,34,MIXED[k])
		_star(-66+k*44,24,17.4,11,CREAM)
		for s in [-1,1]:
			_disc(-66+k*44+s*10,8,18.5,8,INK,12)
	_b(66,38,-14,30,22,28,MIXED[3].lightened(.15))
	_drum(-66,38,0,6,18,RED,INK,10)


## Little lights on a string along the wall the frame is on.
func _star_string() -> void:
	for k in 18:
		var x := span*(k/17.0-.5)*.96
		var y := tall-70-26*sin(PI*fposmod(k/17.0*4,1.0))
		_star(x,y,5,9,GOLD.lightened(.2*(k%2)))


func _star(x: float, y: float, z: float, r: float, col: Color) -> void:
	var c := Vector3(x,y,z)
	for i in 5:
		var a := TAU*i/5+PI*.5
		var p := []  # left notch, right notch, tip
		for v in [[a-PI/5,.45],[a+PI/5,.45],[a,1.0]]:
			p.append(c+Vector3(cos(v[0]),sin(v[0]),0)*r*v[1])
		_q(c,p[0],p[1],p[2],col)


func _cafe() -> void:
	var rose := Color("d9637f")
	_finish(CREAM,Color("fff6ea"))
	# The counter: cakes under glass, coffee machine, cups on shelves and the menu.
	_face("S")
	_units(-330,330,0,104,70,Color("8f5a48"),CREAM,94)
	for x in [-190,190]:
		_b(x,104,8,230,4,56,CREAM)
		_b(x,154,8,230,4,56,STEEL)
		for s in [-1,1]:
			_b(x+s*114,104,8,3,54,56,STEEL)
		for k in 6:
			var cake: Color = MIXED[(k+(2 if x > 0 else 0))%5]
			_drum(x-92+k*37,108,38,14,17,cake,cake.lightened(.3),12)
			_ball(x-92+k*37,128,38,4,RED)
	_model("espresso",92,0,104,40)
	_goods(56,74,104,30,50,"jars",1)
	for s in [-1,1]:
		_shelves(s*230,190,92,26,2,"jars",OAK,196)
	for k in 3:
		_b(-100+k*100,206,0,92,84,4,WALNUT)
		_p(-100+k*100,211,4.3,82,74,INK)
		for r in 5:
			_p(-112+k*100,268-r*12,4.6,40,3,CREAM)
			_p(-74+k*100,268-r*12,4.6,14,3,GOLD)
	_sign("CAT CAFE",0,324,8,30,rose)
	for s in [-1,1]:
		_plant(s*430,40,150)
	_face("N")
	_shopfront(Color("7b4f63"),"OPEN",Color("bfe6f7"))
	# Padded benches with small tables down both sides.
	for wall in ["W","E"]:
		_face(wall)
		_bench(0,560,rose if wall == "W" else Color("4b9c95"))
		for k in 3:
			_round_table(-190+k*190,70,24,62,CREAM,INK)
			_drum(-190+k*190,62,70,6,7,WHITE,WALNUT,10)
			_picture(-190+k*190,150,100,90,WALNUT,[Color("e5935a"),Color("7fb48f"),Color("8aa5d8")][k])
			_pendant(-190+k*190,70,90,20,GOLD)
	# The road runs between the chairs and under two laid tables.
	for i in [64,214]:
		_over(i)
		var w := 170.0 if i == 64 else 230.0  # across the road
		var y := _crest(i,14)+HEAD+3  # underside of the table
		_shade(0,0,w,110)
		_table(0,0,w,110,y+7,OAK)
		for k in 9:
			var x := w*((k+.5)/9-.5)
			for e in [-1,1]:
				_b(x,y-1-3*(k%2),e*55.6-.4,w/9,9+3*(k%2),.8,[rose,CREAM][k%2])  # the cloth's scalloped edge
		_b(0,y+7,-55,w,.8,110,CREAM)
		_b(0,y+7.8,-20,w,.5,40,rose)
		for e in [-1,1]:
			_chair(e*(w*.5+24),0,-e*PI*.5,y*.62,[rose,Color("4b9c95")][int(i > 100)])
			_drum(e*w*.3,y+8,-24,17,1.6,WHITE,WHITE,16)
		_model("coffeecup",34,-w*.3,y+9,-24)
		_model("cupcake",32,w*.3,y+9,-24)
		_drum(0,y+8,10,6,16,GLASS,GLASS,10)
		_disc(0,y+33,10,9,RED,12)
		_b(0,y+18,10,1.4,12,1.4,LEAF)
	# One laid table inside the loop.
	_spot(13,8)
	_rug(0,0,250,0,Color("e9b48a"),Color("a5554f"))
	_round_table(0,0,56,72,CREAM,INK)
	for k in 4:
		var a := k*PI*.5+.4
		_model("chair",104,sin(a)*92,0,cos(a)*92,a+PI)
	_model("coffeecup",26,-20,72,8)
	_model("cupcake",26,20,72,-8)
	_pendant(0,0,110,44,rose)


func _backyard() -> void:
	var wood := Color("a98467")
	# The back of the house, with a porch.
	_face("N")
	var x := 0.0
	var siding := Color("f2e3c4")
	_b(x,0,0,620,300,30,siding)
	for r in 14:
		_p(x,20+r*20,30.3,620,1.6,siding.darkened(.14))
	_q(Vector3(x-340,296,56),Vector3(x+340,296,56),Vector3(x-300,420,-60),Vector3(x+300,420,-60),Color("b5524a"))
	_b(x,290,30,680,8,28,WHITE)
	for r in 5:
		_q(Vector3(x-336+r*7,310+r*22,46-r*21),Vector3(x+336-r*7,310+r*22,46-r*21),Vector3(x-336+r*7,313+r*22,44-r*21),Vector3(x+336-r*7,313+r*22,44-r*21),Color("8f3d3a"))
	at = at*Transform3D(Basis.IDENTITY,Vector3(0,0,30))
	_door(x,110,220,Color("4b9c95"),WHITE,true)
	for s in [-1,1]:
		_window(x+s*190,100,150,120,WHITE,Color.TRANSPARENT,Color("8fc6de"),Color.TRANSPARENT)
		_b(x+s*190,74,6,170,20,22,WALNUT)
		for k in 7:
			_ball(x+s*190-72+k*24,98,17,10,[RED,GOLD,Color("ffb3c7")][k%3])
		_b(x+s*300,0,2,8,290,8,WHITE)
	_b(x,0,0,560,9,54,wood)
	for k in 14:
		_b(x-260+k*40,9,51,3,26,3,WHITE) if absf(-260+k*40) > 70 else null
	for s in [-1,1]:
		_b(x+s*174,35,50,212,5,5,WHITE)
	# Flower beds along the fences, vegetables to the south.
	for wall in ["W","E","S"]:
		_face(wall)
		var bed := span*.62 if wall != "E" else span*.5
		var mid := -span*.08 if wall == "E" else 0.0
		_b(mid,0,4,bed,10,44,WALNUT)
		_b(mid,8,46,bed,8,5,wood)
		var n := int(bed/26)
		for k in n:
			var fx := mid-bed*.5+bed*(k+.5)/n
			var v := _vary(k+span)
			if wall == "S":
				_round(fx,10,26,[Vector2(3,0),Vector2(11,6),Vector2(9,14),Vector2(0,20)],[LEAF.darkened(.1),LEAF,LEAF.lightened(.15)],8)
				if k%5 == 2:
					_b(fx,10,34,2,40,2,wood)
					_b(fx,42,35,20,13,1.5,CREAM)
			else:
				_b(fx,10,18+v*14,2,26+v*30,2,LEAF.darkened(.2))
				_disc(fx,38+v*30,21+v*14,11,[RED,GOLD,Color("ff9ac2"),CREAM][k%4],10)
				_disc(fx,38+v*30,21.6+v*14,5,WALNUT,8)
				_ball(fx,14,30,12,LEAF.darkened(.08*(k%3)),.8)
	_face("S")
	_model("wateringcan",48,-span*.36,0,40)
	_face("E")
	_shelves(span*.5-110,150,70,34,3,"jars",wood)
	_spot(-500,372)
	_model("tree",300,0,0,0)
	_spot(452,-452)
	_model("tree",300,0,0,0,2.0)
	# The road runs in at one end of the potting shed and out at the other.
	_over(247)
	var y := _crest(247,20)  # the road's height in the doorway
	var red := Color("b5483f")
	var high := y+46  # top of the walls
	_shade(0,0,130,130)
	for e in [-1,1]:
		_b(e*58,0,-65,6,high,130,red)
		for k in 9:
			_b(e*61.4,0,-62+k*14.4,1,high,2,red.darkened(.22))
			_b(e*54.6,0,-62+k*14.4,1.4,high,2.4,red.darkened(.3))
		_b(e*62,y+16,-14,1.4,22,28,WHITE)
		_b(e*62.4,y+18,-12,1.6,18,24,GLASS)
		var z: float = e*65-2
		_b(0,y+32,z,116,high-y-32,4,red)  # over the doors
		_q(Vector3(-61,high,z+2),Vector3(61,high,z+2),Vector3(0,high+34,z+2),Vector3(0,high+34,z+2),red.lightened(.06))
		_b(0,high+4,z-1,18,16,6,WHITE)
		_b(0,high+6,z-1.6,14,12,7.2,INK)
		_b(0,y+30,z-1.4,96,4,7,WHITE)
		for d in [-1,1]:
			_b(d*49,0,z-1.4,5,y+32,7,WHITE)
			_b(d*78,2,z+e*6,38,y+28,3,red.lightened(.08))  # a door folded back against the shed's front
			_b(d*78,y+8,z+e*7.8-.4,34,3,3,WHITE)
		_q(Vector3(e*70,high-6,-74),Vector3(e*70,high-6,74),Vector3(0,high+38,-74),Vector3(0,high+38,74),Color("5b6b7a").darkened(.08*(e+1)))
	for k in 4:  # tools hang along the walls
		for e in [-1,1]:
			_b(e*53,y+13,-42+k*28,1.6,22,1.6,OAK)
			_b(e*53,y+8+27*(k%2),-45+k*28,1.6,6,8,STEEL)
	# Then under a picnic table and its benches.
	_over(758)
	y = _crest(758,14)
	_shade(0,0,190,130)
	for e in [-1,1]:
		_b(0,y+HEAD,e*56-9,180,4,18,wood)
		_b(e*70,y+HEAD-4,-62,5,4,124,wood.darkened(.2))
		for d in [-1,1]:
			_q(Vector3(e*70,0,d*48),Vector3(e*70,0,d*42),Vector3(e*70,y+27,d*16),Vector3(e*70,y+27,d*10),wood.darkened(.25))
	for k in 5:
		_b(0,y+27,-37+k*15,190,4,13.5,wood.lightened(.05*(k%2)))
	_model("wateringcan",34,-50,y+31,0)
	_round(30,y+31,0,[Vector2(12,0),Vector2(22,8),Vector2(19,8),Vector2(0,4)],[CREAM,RED,CREAM],14)
	for k in 5:
		_ball(30+cos(k*1.26)*9,y+40,sin(k*1.26)*9,6,[RED,LEAF][k%2])
	# A pond with stepping stones, and the dog's corner.
	_spot(44,35)
	_round(0,.02,0,[Vector2(104,0),Vector2(98,5),Vector2(84,5),Vector2(82,.6),Vector2(0,.6)],[Color("9a9fa8"),Color("c3c7cd"),Color("7f8792"),Color("4fb4dd")],24)
	for k in 16:
		_ball(cos(k*TAU/16)*96,4,sin(k*TAU/16)*96,10+3*_vary(k),Color("aeb3bc").darkened(.12*(k%3)),.6)
	for k in 5:
		_round(cos(k*2.1)*46,.9,sin(k*2.1)*44,[Vector2(13,0),Vector2(0,.2)],[LEAF.lightened(.08*(k%2))],12)
		if k%2 == 0:
			_ball(cos(k*2.1)*46,4,sin(k*2.1)*44,5,Color("ffb3d9"))
	_spot(-160,190,.7)
	_model("doghouse",92,0,0,-20)
	_drum(46,0,52,12,7,RED,WALNUT,14)
	_rug(0,40,60,34,Color("7fa9d9"),CREAM)


func _attic() -> void:
	var beam := Color("7c5138")
	var board := Color("5c3c30")
	var size := hi-lo
	at = Transform3D(Basis.IDENTITY,Vector3((lo.x+hi.x)*.5,lo.y,(lo.z+hi.z)*.5))
	var w := size.x*.5
	var d := size.z*.5
	# The roof comes down to the floorboards on both sides.
	for s in [-1,1]:
		_q(Vector3(0,tall,-d),Vector3(0,tall,d),Vector3(s*w,24,-d),Vector3(s*w,24,d),board)
		for k in 9:
			var z := -d+size.z*(k+.5)/9
			var top := Vector3(0,tall-10,z)
			var foot := Vector3(s*w,14,z)
			for e in [-6,6]:
				_q(top+Vector3(0,0,e),top+Vector3(0,-14,e),foot+Vector3(0,0,e),foot+Vector3(0,-14,e),beam.darkened(.12))
			_q(top+Vector3(0,-14,-6),top+Vector3(0,-14,6),foot+Vector3(0,-14,-6),foot+Vector3(0,-14,6),beam)
		# A skylight on each side.
		var a := Vector3(s*w*.42,24+(tall-24)*.58-4,-60)
		var c := Vector3(s*w*.66,24+(tall-24)*.34-4,-60)
		_q(a+Vector3(0,-1,-8),a+Vector3(0,-1,128),c+Vector3(0,-1,-8),c+Vector3(0,-1,128),CREAM)
		_q(a+Vector3(0,-2,0),a+Vector3(0,-2,120),c+Vector3(0,-2,0),c+Vector3(0,-2,120),Color("9fd3f0"))
	_b(0,tall-30,-d,14,26,size.z,beam)
	for k in 5:
		_b(0,190,-d+size.z*(k+.5)/5-5,w*.92,12,10,beam)
	for k in [-1,1]:
		_b(0,132,k*d*.4,1.2,58,1.2,INK)
		_ball(0,126,k*d*.4,9,GOLD.lightened(.4))
	# Round windows in both gables.
	for wall in ["N","S"]:
		_face(wall)
		_disc(0,215,3,62,beam,24)
		_disc(0,215,3.5,54,Color("ffe3a3"),24)
		_b(0,161,4,5,108,2,beam)
		_b(0,212,4,108,5,2,beam)
	# Packed boxes and trunks wait under the eaves; each corner holds one kind of thing.
	_face("N")
	for k in 6:
		_crate(-290+k*36,30+8*_vary(k),30,k)
		if k%2 == 0:
			_crate(-290+k*36+14,26,26,k+3,30+8*_vary(k))
	_shelves(220,190,92,30,2,"books",beam)
	_face("S")
	_model("oldtrunk",62,250,0,34)
	_model("oldtrunk",50,170,0,32)
	for k in 5:
		_crate(-150-k*38,34,32,k+2)
		if k < 3:
			_crate(-164-k*38,28,28,k+5,34)
	# A reading corner under the south window.
	_rug(0,44,150,70,Color("a5554f"),GOLD)
	_model("armchair",78,0,0,34)
	_model("lamp",64,66,0,28)
	_goods(-78,-52,0,26,40,"books",3)
	for wall in ["W","E"]:
		_face(wall)
		for k in 7:
			var px := -span*.42+k*span*.14
			_b(px,0,6,44,16+6*_vary(k),30,OAK.darkened(.1*(k%3)))
	# A stretch of floorboards is up, and the road runs down between the joists.
	_bars(27,7,9,-9.5,beam.lightened(.06))
	_lip(3,1.4,OAK)
	var hole: Rect2 = road.basin
	for k in 46:
		var p := Vector3(lerpf(hole.position.x+14,hole.end.x-14,_vary(k*1.3)),-road.basin_depth,lerpf(hole.position.y+14,hole.end.y-14,_vary(k*4.1)))
		if _free(p+Vector3(9,8,9)) and _free(p-Vector3(9,-8,9)):
			_ball(p.x,p.y,p.z,8+4*_vary(k),Color("ef9fb4").darkened(.07*(k%3)),.6)  # lagging
	_spot(hole.get_center().x,hole.position.y-26,.08)
	for k in 5:  # the boards that came up, stacked beside the hole
		_b(3*(k%2),k*3.2,-10+k%3,150,3,18,OAK.darkened(.08*(k%3)))
	# The old nursery things inside the loop.
	_spot(54,92,-.5)
	_rug(0,0,190,0,Color("6d6fa8"),Color("d9a45a"))
	_model("rockinghorse",98,0,0,0)


## A taped cardboard box on y.
func _crate(x: float, s: float, d: float, n: int, y := 0.0) -> void:
	var card := OAK.lightened(.1*(n%3))
	_b(x,y,4,s,s*.86,d,card)
	_p(x,y,d+4.2,s*.16,s*.86,CREAM.darkened(.1))
	_p(x+s*.26,y+s*.16,d+4.4,s*.3,s*.2,CREAM)


func _laundry() -> void:
	var blue := Color("3f86c6")
	_finish(WHITE,Color("f4fbff"))
	# Washers below, dryers above.
	_face("S")
	for k in 8:
		var x := -span*.5+span*(k+.5)/8
		_machine(x,0,116,118,56,WHITE,blue)
		_machine(x,120,116,118,56,Color("e7edf5"),RED)
	_sign("WASH & PURR",0,286,8,34,blue)
	_face("N")
	_shopfront(blue,"OPEN",Color("bfe6f7"))
	# Folding counter, soap and baskets.
	_face("W")
	_units(-210,210,0,96,66,Color("f0b94d"),WHITE,84)
	_goods(-190,20,96,34,56,"towels",2)
	for k in 3:
		_model("detergent",50,60+k*46,96,34)
	_shelves(0,420,104,34,2,"bottles",WHITE,150)
	_door(-285,100,220,blue)
	_face("E")
	for k in 2:
		_b(-250+k*96,0,0,88,200,50,[RED,Color("3fb5a8")][k])
		_p(-262+k*96,60,50.3,52,122,INK)
		for r in 4:
			_goods(-286+k*96,-240+k*96,64+r*29,22,60,"tins",k*9+r)
		_p(-222+k*96,96,50.4,14,40,CREAM)
	_bench(80,330,blue)
	_picture(-20,140,90,70,WHITE,Color("7fb48f"))
	_picture(150,140,90,70,WHITE,Color("e5935a"))
	# The road runs in through the door of a washing machine that stands between two others, and out at the back.
	_over(64)
	var hole := _crest(64,8)+16  # height of its middle
	var body := Color("e9eff6")
	_shade(0,0,150,68)
	for e in [-1,1]:
		_holed(e*32,134,156,hole,42,body)
		_b(e*66,0,-32,2,156,64,body.darkened(.1))
	_b(0,156,-32,134,4,64,body)
	_bore(-32,32,hole,42,[STEEL,STEEL.darkened(.12),STEEL.lightened(.1),STEEL.darkened(.06)])
	_collar(-32,hole,42,8,Color("5f6b80"))
	at = at*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)  # the panel faces the drivers
	_b(0,hole+54,32,134,18,2,blue)
	_b(-38,hole+57,34,40,12,1,WHITE)
	for k in 3:
		_disc(12+k*14,hole+63,34.6,4.4,[GOLD,Color("7fe0a8"),RED][k],10)
	var here := at
	for e in [-1,1]:
		at = here*Transform3D(Basis.IDENTITY,Vector3(e*138,0,-32))
		_machine(0,0,134,156,64,WHITE,[RED,Color("3fb5a8")][(e+1)/2])
	at = here
	_goods(-190,-90,156,34,50,"towels",4)
	# And under the folding table.
	_over(482)
	var y := _crest(482,14)+HEAD
	_shade(0,0,220,100)
	_table(0,0,220,100,y+7,WHITE)
	_b(0,y,-51,220,7,2,blue)
	at = at*Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,30))
	_goods(-100,100,y+7,40,56,"towels",1)
	# Ironing inside the loop.
	_spot(-42,0)
	_rug(0,0,250,190,Color("dcecf8"),blue)
	_model("ironingboard",92,0,0,0)
	for s in [-1,1]:
		_basket(s*84,s*40,26,s)


## A washing machine or dryer with its porthole, dial and powder drawer.
func _machine(x: float, y: float, w: float, h: float, d: float, body: Color, tint: Color) -> void:
	_b(x,y,0,w-3,h-3,d,body)
	_b(x,y+h*.82,d,w-3,h*.13,1,tint)
	_b(x-w*.28,y+h*.845,d+1,w*.24,h*.08,1,WHITE)
	_disc(x+w*.3,y+h*.885,d+2.4,w*.05,INK,10)
	_disc(x,y+h*.42,d+.6,w*.35,STEEL,20)
	_disc(x,y+h*.42,d+1.2,w*.28,INK,20)
	_disc(x-w*.04,y+h*.38,d+1.6,w*.2,Color("5f8fc0"),16)
	_disc(x+w*.09,y+h*.5,d+1.9,w*.06,GLASS,10)


func _basket(x: float, z: float, r: float, n: int) -> void:
	_round(x,0,z,[Vector2(r*.76,0),Vector2(r,r*1.1),Vector2(r*1.06,r*1.2),Vector2(0,r*1.1)],[Color("f0b94d"),Color("c98b2c"),INK],14)
	for k in 4:
		_ball(x+cos(k*1.7)*r*.42,r*1.2,z+sin(k*1.7)*r*.42,r*.44,MIXED[posmod(k*2+n,5)],.7)


func _petstore() -> void:
	var teal := Color("2e9d94")
	_finish(WHITE,Color("f7fff9"))
	# Three rows of tanks.
	_face("S")
	var water := Color("49b7e0")
	for r in 3:
		for k in 9:
			var x := -span*.5+span*(k+.5)/9
			var y := 30+r*68
			_b(x,y,0,span/9-5,58,44,water.darkened(.1*r))
			_p(x,y,44.3,span/9-5,9,Color("e7cf8d"))
			_p(x,y+53,44.4,span/9-5,5,Color("dff6ff"))
			for f in 2:
				var fx := x-22+f*36+8*_vary(r*9+k+f)
				var fy := y+22+f*16
				var tint: Color = [Color("ff8b3d"),GOLD,RED,CREAM][(k+f+r)%4]
				_disc(fx,fy,45,6,tint,10)
				_q(Vector3(fx-4,fy,45),Vector3(fx-4,fy,45),Vector3(fx-13,fy+6,45),Vector3(fx-13,fy-6,45),tint)
			_b(x+26,y+6,44.3,3,24,.6,LEAF)
		_b(0,24+r*68,0,span,6,50,INK)
	_b(0,0,0,span,24,48,teal)
	_sign("FISH",0,270,8,34,Color("2f7fb5"))
	_face("N")
	_shopfront(teal,"PETS",Color("bfe6f7"))
	# Food down one side, birds and the till down the other.
	_face("W")
	_shelves(-170,310,200,44,4,"bags",teal)
	_shelves(170,310,200,44,4,"tins",teal)
	_sign("CAT",-170,240,8,30,RED)
	_sign("DOG",170,240,8,30,Color("f0953a"))
	_face("E")
	_units(-250,40,0,86,60,Color("f0953a"),WHITE,96)
	_b(-60,86,14,46,28,34,INK)
	_b(-60,114,18,36,20,6,STEEL)
	_goods(-240,-120,86,36,44,"jars",6)
	_sign("PAY HERE",-105,190,8,24,teal)
	for k in 3:
		_model("birdcage",118,110+k*78,0,44)
	_sign("BIRDS",188,190,8,30,LEAF.darkened(.2))
	# The road runs through the big aquarium in a glass tunnel.
	_over(277)
	var y := _crest(277,11)-3
	var hole := y+16  # height of the tunnel's middle
	var sea := Color(.2,.68,.9,.3)
	_shade(0,0,170,90)
	for e in [-1,1]:
		_holed(e*44,170,132,hole,45,sea,true)
		_collar(-44 if e < 0 else 48,hole,45,4,teal)
		_pane(Vector3(e*85,0,-44),Vector3(e*85,0,44),Vector3(e*85,132,-44),Vector3(e*85,132,44),sea)
		for d in [-1,1]:
			_b(e*85,0,d*44-2,5,138,4,teal)
		_b(0,132,e*44-2,175,7,4,teal)
		_b(e*85,132,-44,5,7,88,teal)
		_b(e*64,0,-42,40,9,84,Color("e7cf8d"))  # gravel
		for k in 5:
			var px: float = e*(48+k*8)
			var pz := -32+64*_vary(k*3+e)
			for q in 4:  # water plants
				_b(px+q*2.4-4,9,pz+q*2,2,30+34*_vary(k+q+e*4),1.4,LEAF.lightened(.08*q))
			_ball(px+6,11,-pz,7+4*_vary(k),[Color("ff8b8b"),Color("b98cf0"),GOLD][k%3],.8)
	_pane(Vector3(-85,126,-44),Vector3(85,126,-44),Vector3(-85,126,44),Vector3(85,126,44),Color(.75,.95,1,.4))
	_bore(-44,44,hole,45,[Color(.6,.92,1,.22),Color(.6,.92,1,.12)],true)
	for k in 26:  # fish, seen from both sides
		var fx := -74+148*_vary(k*1.7)
		var fy := 24+96*_vary(k*2.9)
		if Vector2(fx,fy-hole).length() < 52:
			fy = hole+54+_vary(k)*24
		var fz := -32+64*_vary(k*5.3)
		var tint: Color = [Color("ff8b3d"),GOLD,RED,CREAM,Color("b98cf0")][k%5]
		var size := 5+4*_vary(k*7)
		var way := -1 if k%2 else 1
		_ball(fx,fy,fz,size,tint,.8)
		_q(Vector3(fx+way*size*.8,fy,fz),Vector3(fx+way*size*.8,fy,fz),Vector3(fx+way*size*2,fy+size*.8,fz),Vector3(fx+way*size*2,fy-size*.8,fz),tint.darkened(.12))
	# And under a display table of beds and cages.
	_over(503)
	y = _crest(503,14)+HEAD
	_shade(0,0,200,100)
	_table(0,0,200,100,y+7,Color("f0953a"))
	for k in 3:
		_round(-66+k*66,y+7,14,[Vector2(24,0),Vector2(28,10),Vector2(21,11),Vector2(19,4),Vector2(0,4)],[MIXED[k],MIXED[k].lightened(.15),CREAM,CREAM],14)
	_model("birdcage",70,-40,y+7,-24)
	_model("birdcage",70,40,y+7,-24)
	# The cat tree is the shop's centrepiece, ringed by beds.
	_spot(1,120)
	_rug(0,0,250,0,Color("f4b860"),teal)
	_model("cattree",150,0,0,0)
	for k in 5:
		var a := k*TAU/5+.3
		_round(cos(a)*92,0,sin(a)*92,[Vector2(22,0),Vector2(25,9),Vector2(19,10),Vector2(17,4),Vector2(0,4)],[MIXED[k%4],MIXED[k%4].lightened(.15),CREAM,CREAM],14)


func _vet() -> void:
	var mint := Color("5fb7a6")
	_finish(WHITE,Color("f7fffb"))
	# Waiting room.
	_face("S")
	for k in 9:
		var x := -330+k*46
		_b(x,24,8,40,6,34,[mint,Color("4776c9")][k%2])
		_b(x,32,4,40,34,6,[mint,Color("4776c9")][k%2])
		_b(x,0,20,6,24,6,STEEL)
	_window(-150,100,300,110,WHITE)
	_units(170,430,0,92,56,WHITE,mint,66)
	_b(260,92,16,40,30,6,INK)
	_goods(330,420,92,30,40,"books",2)
	_sign("RECEPTION",300,196,8,28,mint)
	_picture(70,110,80,100,WHITE,Color("e5935a"))
	_plant(130,34,120)
	_door(490,96,210,mint,WHITE,true)
	# Medicines and the recovery kennels.
	_face("N")
	_shelves(-380,270,170,40,4,"jars",WHITE)
	_shelves(-90,270,170,40,4,"boxes",WHITE)
	_sign("PHARMACY",-235,212,8,28,RED)
	for r in 2:
		for k in 5:
			var x := 130+k*82
			_b(x,6+r*82,0,78,78,46,STEEL)
			_p(x,14+r*82,46.4,64,62,INK.lightened(.14))
			if (k+r)%2 == 0:  # a patient looks out
				var fur: Color = [Color("ff9d3b"),CREAM,Color("8a8fa3")][(k+r)%3]
				_disc(x,34+r*82,46.8,17,fur,14)
				for s in [-1,1]:
					_q(Vector3(x+s*4,46+r*82,46.8),Vector3(x+s*15,42+r*82,46.8),Vector3(x+s*14,60+r*82,46.8),Vector3(x+s*14,60+r*82,46.8),fur)
					_disc(x+s*6,37+r*82,47.2,2.6,INK,8)
			for b in 6:
				_b(x-26+b*10.4,14+r*82,47.4,1.6,62,1,WHITE)
	_sign("RECOVERY",294,204,8,28,Color("4776c9"))
	# Treatment counter with an X-ray viewer.
	_face("W")
	_units(-190,190,0,92,66,WHITE,STEEL,76,true)
	_b(-90,92,12,70,2,44,STEEL.darkened(.3))
	_model("faucet",36,-90,93,8)
	_goods(20,170,92,34,50,"bottles",5)
	_b(40,130,0,190,96,5,INK)
	for s in [-1,1]:
		_p(40+s*46,137,5.4,84,82,Color("d9f3ff"))
	_b(-6,170,5.6,44,7,.4,Color("7f98b5"))
	for e in [-1,1]:
		for h in [-1,1]:
			_disc(-6+e*22,173.5+h*5,6.2,6.5,Color("7f98b5"),10)
			_disc(86+e*10,184+h*2,6.2,6,Color("7f98b5"),10)
	_disc(86,166,6.2,14,Color("7f98b5"),14)
	_picture(-150,150,90,90,WHITE,mint)
	_face("E")
	_door(0,190,226,mint,WHITE,true)
	_b(0,254,0,46,14,5,RED)
	_b(0,238,0,14,46,5.2,RED)
	for s in [-1,1]:
		_shelves(s*200,130,190,42,4,"boxes" if s < 0 else "towels",WHITE)
	# The road runs through a pet carrier with its door open.
	_over(66)
	var y := _crest(66,14)-3
	var hole := y+15  # height of the way through
	var shell := Color("3f7fd0")
	_shade(0,0,120,130)
	for e in [-1,1]:
		_holed(e*62,122,hole+52,hole,40,shell.lightened(.2))
		_b(e*61,0,-62,4,hole*.9,124,shell)
		_b(e*61,hole*.9,-64,7,5,128,WHITE)
		_b(e*61,hole*.9+5,-62,4,52+hole*.1-5,124,WHITE.darkened(.03))
		for k in 6:  # air slits
			_b(e*63.2,hole+12,-46+k*17,1,26,7,INK)
			_b(e*58.8,hole+12,-46+k*17,1,26,7,GLASS)
	_b(0,hole+52,-64,128,7,128,WHITE)
	for k in 5:
		_b(-46+k*23,hole+59,-56,6,2.4,112,STEEL.lightened(.3))
	for e in [-1,1]:
		_b(0,hole+59,e*30-4,12,15,8,shell)
	_b(0,hole+72,-34,14,8,68,shell)
	_bore(-62,62,hole,40,[Color("dfe9f5"),Color("cfdcec")])
	_collar(-62,hole,40,5,shell)
	for k in 8:  # the barred door, swung right back
		_b(-104+k*11,hole-30,-68,2.2,64,2.2,STEEL)
	for k in 3:
		_b(-66,hole-30+k*31,-68.4,80,2.4,3,STEEL)
	# Then under a row of waiting-room seats.
	_over(262)
	y = _crest(262,14)+HEAD
	_shade(0,0,250,60)
	_b(0,y-5,-4,250,5,8,STEEL)
	for e in [-1,1]:
		_b(e*96,0,-4,7,y-5,8,STEEL)
		_b(e*96,0,-30,9,4,60,STEEL.darkened(.15))
	for k in 5:
		var x := (k-2)*50.0
		var tint: Color = [mint,Color("4776c9")][k%2]
		_b(x,y,-24,45,6,46,tint)
		_b(x,y+10,-28,45,42,5,tint.lightened(.08))
	_model("teddy",44,50,y+6,0)
	# The examination table under its lamp.
	_spot(38,59)
	_rug(0,0,210,0,Color("e4f7f2"),mint)
	_b(0,0,-14,34,54,28,STEEL.darkened(.2))
	_b(0,54,-30,132,7,60,STEEL)
	_b(0,61,-27,124,2,54,Color("8fd8ca"))
	_model("carrier",48,-24,63,0)
	_b(74,0,-46,5,140,5,WHITE)
	_b(40,136,-46,72,5,5,WHITE)
	_round(8,118,-42,[Vector2(26,0),Vector2(20,12),Vector2(6,20)],[WHITE,STEEL],16)


func _salon() -> void:
	var pink := Color("e76f9d")
	var plum := Color("7d4a86")
	_finish(CREAM,Color("fff1f7"))
	# Styling stations.
	_face("W")
	for k in 5:
		var x := (k-2)*168.0
		_b(x,72,0,120,7,34,WHITE)
		_b(x,40,0,60,32,28,plum)
		_b(x,96,0,108,130,5,GOLD)
		_p(x,104,5.4,92,114,Color("dff3fb"))
		_q(Vector3(x-30,104,5.8),Vector3(x-12,104,5.8),Vector3(x+8,218,5.8),Vector3(x+26,218,5.8),WHITE)
		for b in 5:
			for s in [-1,1]:
				_disc(x+s*50,112+b*24,6.4,5,GOLD.lightened(.55),8)
		_goods(x-50,x+46,79,22,28,"bottles",k*5.0)
		if k%2 == 0:
			_model("salonchair",96,x,0,62,PI)
	# Hood dryers.
	_face("E")
	for k in 5:
		var x := (k-2)*130.0
		_b(x,0,12,58,40,48,plum)
		_b(x,40,6,58,54,12,pink)
		for s in [-1,1]:
			_b(x+s*30,40,12,7,16,46,WHITE)
		_b(x+34,0,2,5,150,5,STEEL)
		_b(x+17,146,2,38,5,30,STEEL)
		_round(x,108,34,[Vector2(24,0),Vector2(26,14),Vector2(18,32),Vector2(0,38)],[Color("8fd6e4"),Color("8fd6e4"),WHITE],16)
	for s in [-1,1]:
		_picture(s*180,200,120,100,GOLD,plum if s > 0 else Color("3fb5a8"))
	_door(410,100,230,plum)
	# Basins, with towels between them.
	_face("N")
	for k in 3:
		var x := (k-1)*250.0
		_b(x,0,0,120,70,58,WHITE)
		_round(x,64,46,[Vector2(30,0),Vector2(46,18),Vector2(42,18),Vector2(24,5),Vector2(0,5)],[plum,plum,INK,INK],18)
		_model("faucet",36,x,70,8)
		_shelves(x,150,86,28,2,"towels",WHITE,150)
	for s in [-1,1]:
		_shelves(s*125,110,230,34,5,"bottles",pink)
		_window(s*400,110,90,160,WHITE,pink)
	# Reception and the window.
	_face("S")
	_units(-130,130,0,92,66,pink,WHITE,86)
	_b(60,92,20,40,30,6,INK)
	_goods(-110,-40,92,34,50,"bottles",9)
	_sign("PURR & CURL",0,220,8,38,plum)
	for s in [-1,1]:
		_window(s*310,90,230,160,WHITE,pink)
		_plant(s*170,50,130)
	# The road runs under a double-sided styling counter, between its drawers.
	_over(350)
	var y := _crest(350,14)+HEAD
	_shade(0,0,270,90)
	_b(0,y,-46,270,8,92,WHITE)
	_b(0,y-3,-47,270,3,94,GOLD)
	for e in [-1,1]:
		_b(e*92,0,-40,76,y-3,80,plum)
		for d in [-1,1]:
			for k in 3:
				_b(e*92,4+k*(y-6)/3,d*41-.8,68,(y-6)/3-3,1.6,plum.lightened(.12))
				_ball(e*92,4+(k+.45)*(y-6)/3,d*43,2.4,GOLD)
	for k in 3:
		var x := (k-1)*88.0
		_b(x,y+8,-3,76,86,6,GOLD)
		for d in [-1,1]:
			_b(x,y+14,d*3.4-.4,64,74,.8,Color("dff3fb"))
			for b in 4:
				for e in [-1,1]:
					_ball(x+e*35,y+20+b*20,d*4,3.6,GOLD.lightened(.6))
	at = at*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	_goods(-126,126,y+8,24,46,"bottles",4)
	# And under the manicure table.
	_over(584)
	y = _crest(584,14)+HEAD
	_shade(0,0,190,86)
	_table(0,0,190,86,y+7,pink.lightened(.25))
	at = at*Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,20))
	_goods(-84,-10,y+7,28,40,"towels",3)
	_goods(10,84,y+7,30,40,"bottles",8)
	# The star's chair, on its own dais.
	_spot(15,4)
	_round(0,.05,0,[Vector2(124,0),Vector2(120,5),Vector2(104,5),Vector2(104,9),Vector2(0,9)],[GOLD,CREAM,GOLD,pink.lightened(.35)],28)
	_model("salonchair",150,0,9,0)
	_b(-76,9,-40,46,40,30,plum)
	_goods(-96,-56,49,20,-20,"bottles",3)


func _alley() -> void:
	var lit := Color("ffd35c")
	var iron := Color("23263a")
	for wall in ["N","S"]:
		_face(wall)
		var n := 6
		for k in n:
			var x := -span*.5+span*(k+.5)/n
			# Two storeys of sash windows over a row of back doors.
			for r in 2:
				var glow: bool = _vary(k*3+r+(7 if wall == "S" else 0)) > .45
				_window(x,150+r*120,56,74,Color("cbb9a0"),Color.TRANSPARENT,lit if glow else Color("31425c"),Color.TRANSPARENT)
				if glow and r == 1:
					_disc(x-12,166+r*120,3.8,10,iron,10)  # a cat on the sill
					for s in [-1,1]:
						_q(Vector3(x-12+s*3,172+r*120,3.8),Vector3(x-12+s*9,170+r*120,3.8),Vector3(x-12+s*8,183+r*120,3.8),Vector3(x-12+s*8,183+r*120,3.8),iron)
			match (k+(3 if wall == "S" else 0))%3:
				0:
					_door(x,54,104,[Color("3f7a6d"),Color("7a3f5c")][k%2],Color("cbb9a0"))
					for q in 6:
						_q(Vector3(x-42+q*14,124,4),Vector3(x-28+q*14,124,4),Vector3(x-42+q*14,108,30),Vector3(x-28+q*14,108,30),[RED,CREAM][q%2])
				1:
					_b(x,0,0,96,106,4,iron)  # a roller shutter
					for q in 9:
						_p(x,6+q*11,4.4,88,8,Color("7f8aa3").darkened(.05*(q%2)))
				2:
					for q in 3:
						_b(x-34+q*34,0,2,28,28,26,WALNUT.lightened(.12*(q%2)))
						if q < 2:
							_b(x-17+q*34,28,2,28,28,26,OAK.darkened(.15))
			_b(x+span/n*.5-3,0,2,6,tall,6,Color("5a6278"))
		# A fire escape zigzags down between the windows.
		for e in [-1,1]:
			var x: float = e*span/n*1.5
			for r in 2:
				var y := 138+r*120
				_b(x,y,2,96,4,34,iron)
				_b(x,y+30,34,96,3,2,iron)
				for q in 9:
					_b(x-46+q*11.5,y+4,34,1.6,28,1.6,iron)
				if r == 0:
					for q in 10:
						_b(x-40+q*8.6,y+4+q*11.8,14,10,3,14,iron.lightened(.1))
	_face("N")
	_sign("NOODLES",-span/6*1.5,122,34,24,Color("d63a6a"),lit)
	_model("dumpster",50,-120,0,28,0.0)
	_model("trashcan",36,-76,0,20)
	_model("streetlamp",150,200,0,14)
	_face("S")
	_sign("FISH",span/6*1.5,122,34,24,Color("2786a8"),lit)
	_model("trashcan",36,150,0,20)
	_model("streetlamp",150,-200,0,14)
	# The far end opens on the city at night.
	for wall in ["W","E"]:
		_face(wall)
		_p(0,0,.6,span*.62,tall,Color("35406e"))
		_disc(60,330,1.0,30,CREAM,20)
		for k in 9:
			var x := (k-4)*span*.067
			var h := 110+170*_vary(k*1.7+(4 if wall == "E" else 0))
			_b(x,0,1,span*.062,h,3,Color("1f2546").lightened(.05*(k%3)))
			for r in int(h/26)-1:
				for c in 2:
					if _vary(k*5+r*3+c) > .4:
						_p(x-6+c*12,16+r*26,4.3,6,10,lit)
	# Washing lines and lanterns between the buildings.
	at = Transform3D(Basis.IDENTITY,Vector3((lo.x+hi.x)*.5,lo.y,(lo.z+hi.z)*.5))
	var deep := hi.z-lo.z
	for x in [-250,20,290]:
		_b(x,262,-deep*.5,1.2,1.2,deep,CREAM)
		for k in 11:
			var z := -deep*.5+deep*(k+.5)/11
			if x == 20:
				_ball(x,254,z,8,[RED,lit][k%2],.9)
			else:
				_b(x,232-6*(k%3),z-13,1.4,30+6*(k%3),26,MIXED[k%6])
	# The road drops into the storm drain: a grating overhead, a stream along the bottom and pipes in the walls.
	_bars(9,1.6,3,-3.4,iron.lightened(.12))
	_lip(7,2.4,Color("7f8aa3"))
	_water(2.2-road.basin_depth,Color(.25,.85,.62,.5))
	var drain: Rect2 = road.basin
	for wall in 2:
		for k in 6:
			at = Transform3D(Basis(Vector3.UP,PI*wall),Vector3(drain.position.x+drain.size.x*(k+.5)/6,-road.basin_depth,drain.position.y+7 if wall == 0 else drain.end.y-7))
			if not _free(at*Vector3(9,12,12)) or not _free(at*Vector3(-9,12,12)):
				continue
			_disc(0,12,1.6,8,Color("8c96ad"),16)
			_disc(0,12,2,6,INK,16)
			_pane(Vector3(-4,10,2.4),Vector3(4,10,2.4),Vector3(-5,1,6),Vector3(5,1,6),Color(.35,.95,.7,.7))
	# What the cats dragged together inside the loop.
	_spot(94,86,.3)
	_model("dumpster",76,-20,0,-26)
	_model("trashcan",44,40,0,-16)
	_crate(34,30,28,1)
	_crate(66,26,26,2)
	_crate(44,24,24,4,26)
