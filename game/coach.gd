extends Control
## The mentor's notes: a soot smear with a line of advice, pointing at a spot on the screen.
## A modal step dims everything but the spot and waits for a tap; a free step leaves the screen
## playable and waits for the code to call next() (the player has to do the thing).

const Leaf = preload("res://game/inspection.gd")
const U = preload("res://game/ui.gd")
const M = preload("res://game/meta.gd")
const D = preload("res://game/data.gd")

signal finished

var _queue: Array = []
var _cur := {}
var _dims: Array = []
var _catch: ColorRect
var _frame: Panel
var _leaf := Leaf.new()
var _note: PanelContainer
var _text: Label
var _brief_row: HBoxContainer
var _symbol: TextureRect
var _heading: Label
var _more: Label
var _tap: Label
var _done := Callable()
var _tw: Tween

func _init() -> void:
	U.full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	for k in 4:
		var r := ColorRect.new()
		r.color = Color(0, 0, 0, 0.62)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
		_dims.append(r)
	_frame = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(0.95, 0.78, 0.42)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(1.0, 0.7, 0.3, 0.45)
	sb.shadow_size = 10
	_frame.add_theme_stylebox_override("panel", sb)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_catch = ColorRect.new()
	_catch.color = Color(0, 0, 0, 0)
	U.full(_catch)
	_catch.gui_input.connect(_on_catch)
	add_child(_catch)
	_note = U.sheet()
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := U.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.add_child(v)
	_brief_row = U.hbox(7)
	_symbol = U.icon_rect("eye",31)
	_heading = U.title("",21,U.RUST,HORIZONTAL_ALIGNMENT_LEFT)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_more = U.title("",17,U.RUST)
	_more.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for element in [_symbol,_heading,_more]:
		_brief_row.add_child(element)
	_brief_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_brief_row)
	_text = U.hand("", 22, U.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(_text)
	_tap = U.hand("", 18, U.RUST, HORIZONTAL_ALIGNMENT_RIGHT, false)
	v.add_child(_tap)
	# Wrapping and inline symbols can grow the sheet after the first layout pass.
	_note.resized.connect(_keep_on_screen)
	add_child(_note)
	add_child(_leaf)
	visible = false
	resized.connect(func(): if visible: _place())

static func txt(pair: Array) -> String:
	return pair[1] if M.lang() == "en" else pair[0]

## steps: [{text or page, at (Control | Rect2 | Callable -> Rect2 | null), free (bool)}]
func run(steps: Array, done := Callable()) -> void:
	_queue = steps.duplicate()
	_done = done
	next()

## Adds a step; shown now if nothing is shown.
func push(step: Dictionary) -> void:
	_queue.append(step)
	if not visible:
		next()

func busy() -> bool:
	return visible

func current_id() -> String:
	return _cur.get("id", "")

func next() -> void:
	if _queue.is_empty():
		_cur = {}
		visible = false
		if _done.is_valid():
			var d := _done
			_done = Callable()
			d.call()
		finished.emit()
		return
	_cur = _queue.pop_front()
	visible = true
	var free: bool = _cur.get("free", false)
	_catch.mouse_filter = Control.MOUSE_FILTER_IGNORE if free else Control.MOUSE_FILTER_STOP
	_leaf.visible = _cur.has("page")
	_note.visible = not _leaf.visible
	if _leaf.visible:
		_leaf.setup(_cur.page)
		_place()
	else:
		_brief_row.visible = _cur.has("brief")
		if _brief_row.visible:
			_symbol.texture = _cur.icon
			_heading.text = _cur.brief
			_more.text = "Подробнее ›" if M.lang()=="ru" else "Details ›"
		_text.text = _cur.get("text","")
		_tap.text = "" if free else "▸ " + txt(D.tutorial.tap)
		_tap.visible = not free and not _brief_row.visible
	_place.call_deferred()
	var paper: Control = _leaf if _leaf.visible else _note
	paper.modulate = Color(1, 1, 1, 0)
	create_tween().tween_property(paper,"modulate",Color.WHITE,0.16)
	if _tw:
		_tw.kill()
	_tw = create_tween().set_loops()
	_tw.tween_property(_frame, "modulate", Color(1, 1, 1, 0.35), 0.6)
	_tw.tween_property(_frame, "modulate", Color(1, 1, 1, 1), 0.6)

func _rect() -> Rect2:
	var at = _cur.get("at", null)
	var r := Rect2()
	if at is Control and is_instance_valid(at):
		r = at.get_global_rect()
	elif at is Rect2:
		r = at
	elif at is Callable and at.is_valid():
		r = at.call()
	if r.size == Vector2.ZERO:
		return r
	r.position -= get_global_rect().position
	return r.grow(8)

func _keep_on_screen() -> void:
	if not _note.is_visible_in_tree():
		return
	var inset := Vector2(8,8)
	_note.position = _note.position.clamp(inset, (size - _note.size - inset).max(inset))

func _place() -> void:
	var host := get_parent() as Control
	var want: Vector2 = host.size if host and host.size.x > 0 else get_viewport_rect().size
	if size != want:
		position = Vector2.ZERO
		size = want
	var r := _rect()
	var free: bool = _cur.get("free", false)
	var has := r.size != Vector2.ZERO
	_frame.visible = has
	var a := Color(0, 0, 0, 0 if free else (0.28 if _cur.has("brief") else 0.48))
	for d in _dims:
		d.color = a
	if has:
		r = r.intersection(Rect2(Vector2.ZERO, size))
		_frame.position = r.position
		_frame.size = r.size
		_dims[0].position = Vector2.ZERO
		_dims[0].size = Vector2(size.x, r.position.y)
		_dims[1].position = Vector2(0, r.end.y)
		_dims[1].size = Vector2(size.x, size.y - r.end.y)
		_dims[2].position = Vector2(0, r.position.y)
		_dims[2].size = Vector2(r.position.x, r.size.y)
		_dims[3].position = Vector2(r.end.x, r.position.y)
		_dims[3].size = Vector2(size.x - r.end.x, r.size.y)
	else:
		_dims[0].position = Vector2.ZERO
		_dims[0].size = size
		for k in range(1, 4):
			_dims[k].size = Vector2.ZERO
	if _leaf.visible:
		_leaf.fit(size)
		var center := (size - _leaf.size) * 0.5
		if has and Rect2(center,_leaf.size).intersects(r.grow(10)):
			if r.position.x > _leaf.size.x + 30:
				center.x = r.position.x-_leaf.size.x-14
			elif size.x-r.end.x > _leaf.size.x + 30:
				center.x = r.end.x+14
			elif size.y-r.end.y > _leaf.size.y + 30:
				center.y = r.end.y+14
			elif r.position.y > _leaf.size.y + 30:
				center.y = r.position.y-_leaf.size.y-14
		_leaf.position = center.round()
		return
	var brief := _cur.has("brief")
	var w := minf(size.x - 32, 432.0 if brief else 560.0)
	if brief:
		var available := w - 68 - _more.get_minimum_size().x - 45
		var title_size := 21
		while title_size > 15 and U.font("title").get_string_size(_heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x > available:
			title_size -= 1
		_heading.add_theme_font_size_override("font_size",title_size)
	var nh := _fit(w, brief)
	var above := r.position.y
	if brief and _cur.has("above"):
		above = minf(above,_cur.above.global_position.y-global_position.y-8)
	var x := (size.x - w) / 2
	if has:
		x = clampf(r.get_center().x - w / 2, 16, size.x - w - 16)
	if brief and has and above - 12 >= nh:
		# A brief term note keeps its place over the status strip.
		_note.position = Vector2(x, clampf(above - 12 - nh, 8, size.y - nh - 8))
		return
	var spot := _best_spot(Vector2(w, nh), r, has)
	# On a wide screen a free note may fit beside a centred column: try it narrow and keep what covers less.
	if not brief and not has and size.x >= 900:
		var narrow := maxf(290.0, _tap.get_combined_minimum_size().x + 68.0)
		var nh2 := _fit(narrow, false)
		var spot2 := _best_spot(Vector2(narrow, nh2), r, has)
		if nh2 <= size.y-16 and _cover(Rect2(spot2, Vector2(narrow, nh2))) < _cover(Rect2(spot, Vector2(w, nh))):
			_note.position = spot2
			_keep_on_screen()
			return
		_fit(w, false)
	_note.position = spot
	_keep_on_screen()

## Lays the note out at width w and returns its height.
func _fit(w: float, brief: bool) -> float:
	_text.custom_minimum_size = Vector2(w - 68, 0)
	var font := U.font("hand")
	var fs := 20 if brief else 22
	while fs > 14 and font.get_multiline_string_size(_text.text,HORIZONTAL_ALIGNMENT_LEFT,w-70,fs).y > size.y-205:
		fs -= 1
	_text.add_theme_font_size_override("font_size",fs)
	_text.size = Vector2(w - 68, 0)
	_text.update_minimum_size()
	_text.get_parent().update_minimum_size()
	_note.update_minimum_size()
	_note.custom_minimum_size = Vector2(w, 0)
	_note.size = Vector2(w, 0)
	_note.reset_size()
	return _note.size.y

func _cover(box: Rect2) -> float:
	var n := 0.0
	for a in _avoid_rects():
		n += _overlap(box, a)
	return n

## Picks where the note covers the least: never the highlighted spot, then as little as possible of the
## buttons and of anything marked "coach_avoid" (the creature in a fight). Ties go to the spot nearest the target.
func _best_spot(note: Vector2, r: Rect2, has: bool) -> Vector2:
	var avoid := _avoid_rects()
	var xs := [(size.x - note.x) / 2, 16.0, size.x - note.x - 16]
	var ys := [8.0, size.y - note.y - 8, (size.y - note.y) / 2]
	if has:
		xs.push_front(clampf(r.get_center().x - note.x / 2, 16, size.x - note.x - 16))
		xs.append(r.end.x + 12)
		xs.append(r.position.x - note.x - 12)
		ys.push_front(r.end.y + 12)
		ys.append(r.position.y - 12 - note.y)
		ys.append(clampf(r.get_center().y - note.y / 2, 8, size.y - note.y - 8))
	var best := Vector2((size.x - note.x) / 2, (size.y - note.y) / 2)
	var best_score := INF
	for x0 in xs:
		for y0 in ys:
			var at := Vector2(clampf(x0, 8, maxf(8, size.x - note.x - 8)), clampf(y0, 8, maxf(8, size.y - note.y - 8)))
			var box := Rect2(at, note)
			var score := 0.0
			if has:
				score += _overlap(box, r.grow(6)) * 20.0
			for a in avoid:
				score += _overlap(box, a)
			if has:
				score += box.get_center().distance_to(r.get_center()) * 0.5
			if score < best_score:
				best_score = score
				best = at
	return best.round()

static func _overlap(a: Rect2, b: Rect2) -> float:
	var i := a.intersection(b)
	return i.get_area() if a.intersects(b) else 0.0

func _avoid_rects() -> Array:
	var out := []
	var origin := get_global_rect().position
	var host := get_parent()
	if host == null:
		return out
	for n in get_tree().get_nodes_in_group("coach_avoid"):
		if n is Control and n.is_visible_in_tree() and host.is_ancestor_of(n):
			var rr: Rect2 = n.get_global_rect()
			rr.position -= origin
			out.append(rr)
	var stack := [host]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node == self:
			continue
		if node is BaseButton and node.is_visible_in_tree():
			var br: Rect2 = node.get_global_rect()
			br.position -= origin
			out.append(br)
		for c in node.get_children():
			stack.append(c)
	return out

func _on_catch(e: InputEvent) -> void:
	# A touch generates a left click first. Do not let the same finger close the note it just opened.
	if e is InputEventScreenTouch and Input.is_emulating_mouse_from_touch():
		return
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		accept_event()
		if _cur.has("brief"):
			var pos: Vector2 = _catch.global_position + e.position
			var action: Callable = _cur.more if _note.get_global_rect().has_point(pos) else _cur.switch_to.bind(pos)
			next()
			action.call()
		else:
			next()

## Shows the first-visit notes of a screen once. Returns true if shown.
static func once(host: Control, key: String, targets := []) -> bool:
	if not M.d.get("explain", true):
		return false
	var seen: Dictionary = M.d.get("tips", {})
	if seen.has(key) or not D.tutorial.get("screens", {}).has(key):
		return false
	seen[key] = true
	M.d["tips"] = seen
	M.save()
	var c = load("res://game/coach.gd").new()
	host.add_child(c)
	var steps := []
	var lines: Array = D.tutorial.screens[key]
	for i in lines.size():
		steps.append({"text": txt(lines[i]), "at": targets[i] if i < targets.size() else null})
	c.run(steps, c.queue_free)
	return true

## Drops what is queued and hides the note.
func stop() -> void:
	_queue.clear()
	_cur = {}
	visible = false
	if _tw:
		_tw.kill()
