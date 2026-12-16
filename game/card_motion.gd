extends Control
## All positions are in battlefield coordinates. The battle owns card identities and
## resolves immediately. Only outgoing cards leave the interactive hand.
const U = preload("res://game/ui.gd")
const M = preload("res://game/meta.gd")
var deck := Vector2.ZERO
var spent := Vector2.ZERO
var stacks := false
var counts := Vector2i.ZERO

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 18

func layout(area: Vector2, upright: bool, free_row: bool, hand: Rect2, left: int, used: int) -> void:
	size = area
	stacks = upright and free_row
	counts = Vector2i(left,used)
	if upright:
		deck = Vector2(45,area.y-53)
		spent = Vector2(area.x-45,deck.y)
	else:
		deck = Vector2(57,hand.position.y+36)
		spent = Vector2(area.x-74,deck.y)
	queue_redraw()

func _draw() -> void:
	if not stacks:
		return
	for i in 2:
		var at := spent if i else deck
		var amount := counts[i]
		var paper := Color("573126") if i else Color("8c291a")
		for n in range(mini(2,amount),-1,-1):
			var rect := Rect2(at-Vector2(18,25)+Vector2(3,-2)*n, Vector2(36,50))
			draw_rect(rect,paper if amount else Color("241411"))
			draw_rect(rect,U.GOLD if amount else U.DIM,false,1)
			if not n:
				draw_rect(rect.grow(-3),Color("bc8354"),false,1)
		draw_string(U.font("title"),at+Vector2(-18,6),str(amount),HORIZONTAL_ALIGNMENT_CENTER,36,19,U.BONE)
		var label: String = (["Сумка","Сброс"] if M.lang()=="ru" else ["Satchel","Discard"])[i]
		draw_string_outline(U.font("title"),at+Vector2(-40,44),label,HORIZONTAL_ALIGNMENT_CENTER,80,16,4,U.DARK)
		draw_string(U.font("title"),at+Vector2(-40,44),label,HORIZONTAL_ALIGNMENT_CENTER,80,16,U.BONE)

func _back(c: Control) -> Control:
	var back := Control.new()
	back.name = "CardBack"
	back.size = c.size
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.draw.connect(func():
		var rect := Rect2(Vector2.ZERO,back.size)
		back.draw_rect(rect,Color("601e18"))
		back.draw_rect(rect.grow(-1),U.GOLD,false,2)
		back.draw_rect(rect.grow(-5),Color("cc905f"),false,1)
		var mid := rect.get_center()
		for f in [0.30,0.35]:
			var x := Vector2(back.size.x*f,0)
			var y := Vector2(0,back.size.y*f)
			back.draw_polyline(PackedVector2Array([mid-y,mid+x,mid+y,mid-x,mid-y]),U.GOLD,1.3,true)
		var icon := U.ornament("trophy")
		var extent := Vector2.ONE*back.size.x*0.36
		back.draw_texture_rect(icon,Rect2(mid-extent/2,extent),false))
	c.add_child(back)
	return back

func stop(c) -> void:
	if c.motion:
		c.motion.kill()
		c.motion = null
	var back: Control = c.get_node_or_null("CardBack")
	if back:
		back.hide()
		back.queue_free()
	c.modulate.a = 1
	c.mouse_filter = MOUSE_FILTER_STOP

func _center(c: Control) -> Vector2:
	return c.get_global_transform() * (c.size/2) - global_position

func pose(c) -> Dictionary:
	return {"model":c.model, "center":_center(c), "width":c.size.x*c.scale.x, "angle":c.rotation}

func _place(c: Control, center: Vector2, factor: Vector2, angle: float) -> void:
	c.scale = factor
	c.rotation = angle
	c.position = center + global_position - c.get_parent().global_position - c.pivot_offset + ((c.pivot_offset-c.size/2)*factor).rotated(angle)

func arrange(cards: Array, old: Array, source: Vector2, delay: float) -> void:
	var dealt := 0
	for c in cards:
		var prior := old.find_custom(func(state): return is_same(state.model,c.model))
		var goal := pose(c)
		if prior < 0:
			_deal(c,source,goal,delay+minf(0.30,dealt*0.052))
			dealt += 1
			continue
		var start: Dictionary = old[prior]
		if start.center.distance_to(goal.center) < 0.5 and absf(start.width-goal.width) < 0.5 and absf(start.angle-goal.angle)<0.001:
			continue
		c.motion = c.create_tween()
		c.motion.tween_method(_slide.bind(c,start,goal),0.0,1.0,0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide(0,c,start,goal)

func _slide(t: float, c: Control, start: Dictionary, goal: Dictionary) -> void:
	var pos: Vector2 = start.center.lerp(goal.center,t)
	_place(c,pos,Vector2.ONE*lerpf(start.width,goal.width,t)/c.size.x,lerpf(start.angle,goal.angle,t))

func _deal(c, source: Vector2, goal: Dictionary, wait: float) -> void:
	var back := _back(c)
	c.motion = c.create_tween()
	c.modulate.a = 0
	c.motion.tween_interval(wait)
	c.motion.tween_callback(U.sfx.bind("card",-15))
	c.motion.tween_method(_turn_over.bind(c,back,source,goal),0.0,1.0,0.34)
	c.motion.tween_callback(back.queue_free)
	_turn_over(0,c,back,source,goal)

func _turn_over(t: float, c: Control, back: Control, source: Vector2, goal: Dictionary) -> void:
	var u := 1.0-pow(1.0-t,2.4)
	var center := source.lerp(goal.center,u)
	center.y -= sin(PI*u)*minf(72,c.size.y*0.45)
	var factor := lerpf(36.0/c.size.x,goal.width/c.size.x,u)+0.085*sin(PI*t)
	var turn := smoothstep(0.14,0.78,t)
	back.visible = turn < 0.5
	c.mouse_filter = MOUSE_FILTER_IGNORE if t < 0.68 else MOUSE_FILTER_STOP
	c.modulate.a = minf(1,t*9)
	_place(c,center,Vector2(maxf(0.018,absf(cos(PI*turn))),1)*factor,lerpf(-0.34,goal.angle,u)+0.12*sin(PI*t))

## Move the actual card into a non-interactive layer. Its tween dies with the scene.
func _take(c) -> Vector2:
	var here := _center(c)
	stop(c)
	c.reparent(self)
	c.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	c.set_state(false,true)
	c.pivot_offset = c.size/2
	c.position = here-c.pivot_offset
	c.z_index = 1
	c.motion = c.create_tween()
	return here

func reshuffle(wait: float) -> void:
	for i in 3:
		var paper := Control.new()
		paper.mouse_filter = MOUSE_FILTER_IGNORE
		paper.size = Vector2(40,56)
		paper.pivot_offset = paper.size/2
		paper.position = spent-paper.pivot_offset
		paper.modulate.a = 0
		add_child(paper)
		_back(paper)
		var tw := paper.create_tween()
		tw.tween_interval(wait+i*0.04)
		tw.tween_method(_return_card.bind(paper,i),0.0,1.0,0.30)
		tw.tween_callback(paper.queue_free)

func _return_card(t: float, paper: Control, i: int) -> void:
	var center := spent.lerp(deck,smoothstep(0,1,t))
	center.y -= sin(t*PI)*(40+i*12)
	paper.modulate.a = minf(1.0, sin(t*PI)*3)
	_place(paper,center,Vector2.ONE,lerpf(0.32,-0.23,t))

func discard(c, wait: float) -> void:
	var start := _take(c)
	c.motion.tween_interval(wait)
	c.motion.tween_method(_to_pile.bind(c,start,c.scale,c.rotation),0.0,1.0,0.25)
	c.motion.tween_callback(c.queue_free)

func _to_pile(t: float, c: Control, start: Vector2, factor: Vector2, angle: float) -> void:
	var u := smoothstep(0,1,t)
	var pos := start.lerp(spent,u)-Vector2(0,sin(PI*t)*25)
	_place(c,pos,factor.lerp(Vector2.ONE*0.24,u),lerpf(angle,0.40,u))
	c.modulate.a = 1.0-smoothstep(0.54,1.0,t)

func play(c, target: Vector2, exhaust: bool, dragged: bool) -> float:
	var start := _take(c)
	if dragged:
		start = get_local_mouse_position()
		c.position = start-c.pivot_offset
	var duration := 0.085 if dragged else 0.19
	var angle: float = clampf((target.x-start.x)/size.x,-0.5,0.5)
	var scale_in: Vector2 = c.scale
	c.motion.tween_method(_cast.bind(c,start,target,scale_in,angle),0.0,1.0,duration)
	c.motion.tween_callback(_impact.bind(target))
	if exhaust:
		c.motion.tween_property(c,"modulate",Color(1.7,0.75,0.34,0),0.19)
	else:
		c.motion.tween_interval(0.045)
		c.motion.tween_method(_to_pile.bind(c,target,Vector2.ONE*0.47,angle),0.0,1.0,0.23)
	c.motion.tween_callback(c.queue_free)
	return duration

func _cast(t: float, c: Control, start: Vector2, target: Vector2, factor: Vector2, angle: float) -> void:
	var u := t*t
	var pos := start.lerp(target,u)-Vector2(0,sin(t*PI)*c.size.y*0.25)
	var zoom := factor.lerp(Vector2.ONE*0.47,u)+Vector2.ONE*0.11*sin(t*PI)
	_place(c,pos,zoom,angle*t)
	c.modulate = Color.WHITE.lerp(Color(1.55,1.26,0.89),u)

func _impact(at: Vector2) -> void:
	var stamp := Control.new()
	stamp.mouse_filter = MOUSE_FILTER_IGNORE
	stamp.position = at
	add_child(stamp)
	stamp.draw.connect(func():
		stamp.draw_arc(Vector2.ZERO,19,0,TAU,32,U.GOLD,1.8,true)
		for i in 8:
			var dir := Vector2.RIGHT.rotated(i*PI/4)
			stamp.draw_line(dir*24,dir*(36 if i%2 else 44),U.BONE,1.5,true))
	stamp.scale = Vector2.ONE*0.4
	var tw := stamp.create_tween().set_parallel()
	tw.tween_property(stamp,"scale",Vector2.ONE*1.35,0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(stamp,"modulate:a",0.0,0.20).set_delay(0.03)
	tw.chain().tween_callback(stamp.queue_free)

