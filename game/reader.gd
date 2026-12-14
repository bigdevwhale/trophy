extends Control
## Scroll by dragging anywhere on the contents, or step by one viewport.
const U = preload("res://game/ui.gd")
const M = preload("res://game/meta.gd")
var scroll := ScrollContainer.new()
var bar := U.hbox(6)
var up: Button
var down: Button
var counter: Label
var start := Vector2.ZERO
var origin := 0
var tracking := false
var dragging := false

func _init() -> void:
	add_child(scroll)
	U.full(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(bar)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -54
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	var ru := M.lang() == "ru"
	up = U.button("Выше" if ru else "Up", _step.bind(-1), 17)
	down = U.button("Ниже" if ru else "Down", _step.bind(1), 17)
	counter = U.hand("", 19, U.BONE, HORIZONTAL_ALIGNMENT_CENTER, false)
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	counter.custom_minimum_size.x = 62
	counter.add_theme_constant_override("outline_size", 5)
	counter.add_theme_color_override("font_outline_color", Color("211910"))
	bar.add_child(up)
	bar.add_child(counter)
	bar.add_child(down)
	bar.hide()
	scroll.get_v_scroll_bar().changed.connect(_refresh)
	scroll.get_v_scroll_bar().value_changed.connect(func(_value): _refresh())
	resized.connect(_refresh)

func _span() -> int:
	return maxi(1, int(scroll.size.y) - mini(90, int(scroll.size.y * 0.25)))

func _refresh() -> void:
	var total := scroll.get_v_scroll_bar().max_value
	var overflow := total > size.y + 1
	bar.visible = overflow
	scroll.offset_bottom = -58 if overflow else 0
	var last := maxi(0, ceili(total - scroll.size.y))
	up.disabled = scroll.scroll_vertical <= 0
	down.disabled = scroll.scroll_vertical >= last - 1
	var pages := ceili(float(last) / _span()) + 1
	var page := pages if down.disabled else 1 + floori(float(scroll.scroll_vertical) / _span())
	counter.text = "%d / %d" % [page, pages]

func _step(direction: int) -> void:
	scroll.scroll_vertical += direction * _span()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not bar.visible:
		tracking = false
		dragging = false
		return
	# Touch presses can arrive before Godot has updated the emulated mouse hover.
	if e is InputEventScreenTouch and e.index == 0:
		if e.pressed:
			tracking = scroll.get_global_rect().has_point(e.position)
			start = e.position
			origin = scroll.scroll_vertical
		else:
			_finish()
		return
	if e is InputEventScreenDrag and e.index == 0 and tracking:
		_move(e.position)
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			_finish()
			return
		var hit := get_viewport().gui_get_hovered_control()
		if hit and not (hit == scroll or scroll.is_ancestor_of(hit)):
			return
		if hit is Slider or not scroll.get_global_rect().has_point(e.position):
			tracking = false
			return
		start = e.position
		origin = scroll.scroll_vertical
		tracking = true
	elif tracking and e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_move(e.position)

func _finish() -> void:
	tracking = false
	if dragging:
		scroll.propagate_notification(NOTIFICATION_SCROLL_END)
	dragging = false

func _move(point: Vector2) -> void:
	var delta: Vector2 = point - start
	if not dragging:
		if absf(delta.y) < 9 or absf(delta.x) > absf(delta.y):
			return
		dragging = true
		scroll.propagate_notification(NOTIFICATION_SCROLL_BEGIN)
	scroll.scroll_vertical = origin - roundi(delta.y)
	get_viewport().set_input_as_handled()
