extends Control
## The hunter’s brand, with the wolf jaw mounted inside the ring.
func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var center := size / 2
	var r := minf(size.x, size.y) * 0.40
	var brass := Color("e6bd77")
	var aged := Color("bf9959ad")
	draw_circle(center, r, Color("101b1bc2"), true, -1, true)
	for ring in [1.0, 0.95, 0.76]:
		draw_arc(center,r*ring,0,TAU,128,aged,0.9,true)
	for i in 64:
		var dir := Vector2.from_angle(i * TAU / 64)
		var length := 0.18 if i % 8 == 0 else (0.09 if i % 4 == 0 else 0.035)
		draw_line(center + dir*r*0.8,center + dir*r*(0.8+length),aged,0.85,true)
	for i in 8:
		var dir := Vector2.from_angle(i*TAU/8)
		var p := center + dir*r
		var point := dir*r*(0.18 if i%2 == 0 else 0.08)
		var side := dir.orthogonal()*r*0.035
		draw_colored_polygon(PackedVector2Array([p+point,p+side,p-point,p-side]),brass)
	for side in [-1,1]:
		var last := center + Vector2(side*r*0.56, r*0.87)
		for j in 9:
			var dir := Vector2.from_angle(1.0 - j * 0.135)
			dir.x *= side
			var p := center + dir*r*1.10
			draw_line(last,p,aged,1,true)
			var tangent: Vector2 = dir.orthogonal()*side
			var tip := p + (tangent*0.13+dir*0.07)*r
			draw_colored_polygon(PackedVector2Array([p, p+(tangent*0.075+dir*0.058)*r,tip,p+(tangent*0.08+dir*0.018)*r]),brass)
			last = p
	var jaw := preload("res://art/icon_fg.png")
	var extent := Vector2.ONE*r*1.66
	draw_texture_rect(jaw,Rect2(center-extent, extent*2),false, Color(1.46,1.39,1.25))
