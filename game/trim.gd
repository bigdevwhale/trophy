extends RefCounted
## Ornaments in logical pixels, independent of the control's hit area.
const SHADOW := Color("180d0c")
const BRASS := Color("ba8150")
const LIGHT := Color("efc182")

static func lozenge(c: Control, at: Vector2, radius: Vector2, color: Color) -> void:
	var x := Vector2(radius.x,0)
	var y := Vector2(0,radius.y)
	c.draw_colored_polygon(PackedVector2Array([at-x,at-y,at+x,at+y]),color)

static func rim(c: Control, path: PackedVector2Array, fill: Color, edge: Color, width: float) -> void:
	c.draw_colored_polygon(path,fill)
	path.append(path[0])
	c.draw_polyline(path,edge,width,true)

## Split ends, a worn top edge and two iron tacks on the village boards.
static func plank(c: Control, state: int) -> void:
	var w := c.size.x
	var h := c.size.y
	var face := Color("382a22")
	if state == BaseButton.DRAW_HOVER:
		face = Color("503929")
	elif state == BaseButton.DRAW_PRESSED:
		face = Color("281d18")
	var outline := PackedVector2Array([
		Vector2(3,5),Vector2(w*.33,3),Vector2(w*.43,4),Vector2(w-6,3),
		Vector2(w-3,9),Vector2(w-5,h*.58),Vector2(w-16,h*.61),
		Vector2(w-4,h*.63),Vector2(w-3,h-6),Vector2(w*.71,h-5),
		Vector2(w*.66,h-6),Vector2(5,h-4),Vector2(3,h*.61),
		Vector2(5,h*.38),Vector2(19,h*.34),Vector2(4,h*.34)])
	var shadow := outline.duplicate()
	for i in shadow.size():
		shadow[i].y += 3
	rim(c,shadow,Color("160e0bc0"),Color("160e0b80"),2)
	rim(c,outline,face,SHADOW,2)
	c.draw_polyline(outline.slice(0,4),Color("ae8258"),1.6,true)
	c.draw_polyline(outline.slice(8,12),Color("775139"),1,true)
	# Taper the grain at the ends so it doesn't frame the lettering.
	for side in 2:
		var origin := Vector2(w*side,h*side)
		var dir: int = 1-2*side
		for cut in [[6,8,w*.42,7],[20,11,w*.23,10],[w-8,8,w*.54,9],[w-21,10,w*.78,12]]:
			var p := origin + dir*Vector2(cut[0],cut[1])
			var tip := origin + dir*Vector2(cut[2],cut[3])
			c.draw_colored_polygon(PackedVector2Array([p,p+Vector2(0,dir*1.6),tip]),Color("cf9f694d"))
	for p in [Vector2(11,h*.56), Vector2(w-12,h*.43)]:
		c.draw_circle(p,3,SHADOW,true,-1,true)
		c.draw_circle(p-Vector2(0,1),2,Color("83705c"),true,-1,true)
		c.draw_line(p-Vector2(1,2),p-Vector2(0,2),Color("dbbe90"),1,true)

static func shield(c: Control, bg: Color, lit: bool, body: bool) -> void:
	var w := c.size.x
	var h := c.size.y
	var edge := LIGHT if lit else BRASS
	var d := 14.0 if body else 9.0
	var path := PackedVector2Array([
		Vector2(0,h*0.49), Vector2(5,13), Vector2(4,8),Vector2(d,7),Vector2(d+6,3),
		Vector2(w*0.5,1),Vector2(w-d-6,3),Vector2(w-d,7),Vector2(w-4,8),Vector2(w-5,13),
		Vector2(w,h*0.49),Vector2(w-4,h-14),Vector2(w-3,h-10),Vector2(w-d-3,h-6),
		Vector2(w*0.5,h-1),Vector2(d+3,h-6),Vector2(3,h-10),Vector2(4,h-14)])
	var shadow := path.duplicate()
	for i in shadow.size():
		shadow[i] += Vector2(0,2)
	rim(c,shadow,SHADOW,SHADOW,2.4)
	rim(c,path,bg,edge,1.5 if lit else 1.1)
	for side in [0,1]:
		var sign_x := 1 if side == 0 else -1
		var start := Vector2(w*side,0)
		var curl := PackedVector2Array()
		for p in [Vector2(6,22),Vector2(9,11),Vector2(d+2,10),Vector2(d+7,6),Vector2(w*0.41,4.5)]:
			curl.append(start+p*Vector2(sign_x,1))
		c.draw_polyline(curl,Color(edge,0.65),1,true)
		lozenge(c,start+Vector2(sign_x*5,h*0.5),Vector2(1.7,3.8),edge)
	lozenge(c,Vector2(w*0.5,3),Vector2(4.5,2.7),edge)

static func seal(c: Control, at: Vector2, color: Color, active: bool) -> void:
	var outline := PackedVector2Array()
	for i in 32:
		outline.append(at+Vector2.RIGHT.rotated(TAU*i/32)*(21 if i%2==0 else 18.7))
	rim(c,outline,Color("872919") if active else Color("44251a"),LIGHT if active else BRASS,1.1)
	c.draw_circle(at,16.3,color,true,-1,true)
	c.draw_arc(at,16.5,0,TAU,36,LIGHT,1.25,true)
	c.draw_arc(at,15.2,0,TAU,36,SHADOW,1.1,true)

## The pale segment shows the selected card's predicted damage.
static func life(c: Control, at: Vector2, width: float, ratio: float, after := -1.0, lit := false) -> void:
	var end := at+Vector2(width,0)
	var dy := Vector2(0,3.3)
	var tip := Vector2(6,0)
	rim(c,PackedVector2Array([at-tip,at-dy,end-dy,end+tip,end+dy,at+dy]),SHADOW,LIGHT if lit else BRASS,0.9)
	var fill := clampf(ratio,0.0,1.0)
	var remaining := fill if after < 0 else clampf(after,0.0,fill)
	var cut := at.lerp(end,remaining)
	if remaining > 0:
		c.draw_line(at,cut,Color("b23123"),5)
		c.draw_line(at-Vector2(0,1),cut-Vector2(0,1),Color("f86d46"),1.9,true)
	if remaining < fill:
		c.draw_line(cut,at.lerp(end,fill),Color("ffc26a"),4.6)
	for i in range(1,4):
		var mark := at.lerp(end,i*0.25)
		c.draw_line(mark-Vector2(0,2.8),mark+Vector2(0,2.8),Color("381817bb"),1.0)
	for pos in [at-Vector2(2.5,0),end+Vector2(2.5,0)]:
		lozenge(c,pos,Vector2(1.8,1.8),LIGHT)
	if remaining < fill:
		lozenge(c,cut,Vector2(2.3,4),Color("fff0bf"))

static func rule(c: Control, y: float, margin: float, accent: Color) -> void:
	var mid := Vector2(c.size.x/2,y)
	for side in [-1,1]:
		c.draw_line(mid+Vector2(side*8,0),mid+Vector2(side*(mid.x-margin),0),accent,1,true)
		lozenge(c,mid+Vector2(side*8,0),Vector2(1.6,1.6),accent)
	lozenge(c,mid,Vector2(5,2.7),accent)

