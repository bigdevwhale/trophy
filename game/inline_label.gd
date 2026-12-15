extends Label
## Godot shapes the text, including wrapping, font changes and alignment.
## The transparent slots reserve one em each for the interactive glyphs.
const G = preload("res://game/glossary.gd")
var literal := false
var _display := ""
var _slots := []

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	if literal or text == _display:
		return
	for slot in _slots:
		slot[1].free()
	_slots.clear()
	_display = text
	var spans := G.matches(text)
	if not spans.is_empty():
		# A standalone heading is also the name the player needs to learn.
		if spans.size()==1 and spans[0][1]-spans[0][0]==text.length():
			return
		var copy := text
		_display = ""
		var cursor := 0
		for span in spans:
			_display += copy.substr(cursor,span[0]-cursor)
			if span[3] and not _display.is_empty() and _display.ends_with(" ") and _display.left(-1).right(1).is_valid_int():
				_display = _display.left(-1)+"\u00a0"
			_slots.append([_display.length()+1,G.glyph(self,span[2])])
			_display += G.SLOT if span[3] else G.SLOT+"\u00a0"
			cursor = span[1] if span[3] else span[0]
		_display += copy.substr(cursor)
		accessibility_name = copy
		text = _display
	elif not accessibility_name.is_empty():
		accessibility_name = text

func _draw() -> void:
	# The native Label has already painted this frame. Change the text between
	# frames to invalidate its cached drawing before showing the new icons.
	if not literal and text != _display:
		_refresh.call_deferred()
		return
	for slot in _slots:
		var g: Control = slot[1]
		var rect := get_character_bounds(slot[0])
		g.visible = rect.has_area() and rect.get_center().y < size.y and rect.get_center().x <= size.x
		if g.visible:
			var edge := minf(rect.size.y,rect.size.x+2)
			g.size = Vector2.ONE*edge
			g.position = (rect.get_center()-g.size/2).round()

# Keep the button's action text for accessibility, layout and keyboard navigation.
# Only the glyphs inside its caption intercept a tap.
static func attach(b: Button) -> void:
	var spans := G.matches(b.text)
	if spans.is_empty() or (spans.size()==1 and b.text==b.text.substr(spans[0][0],spans[0][1]-spans[0][0])):
		return
	var colors := {}
	for key in ["font_color","font_hover_color","font_pressed_color","font_disabled_color","font_outline_color"]:
		colors[key] = b.get_theme_color(key)
		b.add_theme_color_override(key,Color.TRANSPARENT)
	var caption := new()
	caption.add_theme_font_override("font",b.get_theme_font("font"))
	caption.add_theme_font_size_override("font_size",b.get_theme_font_size("font_size"))
	caption.add_theme_constant_override("outline_size",b.get_theme_constant("outline_size"))
	caption.add_theme_color_override("font_outline_color",colors.font_outline_color)
	caption.text = b.text
	caption.autowrap_mode = b.autowrap_mode
	caption.horizontal_alignment = b.alignment
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(caption)
	var style := b.get_theme_stylebox("normal")
	caption.offset_left = style.get_margin(SIDE_LEFT)
	caption.offset_right = -style.get_margin(SIDE_RIGHT)
	if b.icon:
		caption.offset_left += b.get_theme_constant("icon_max_width")+b.get_theme_constant("h_separation")
	b.draw.connect(func():
		if caption.accessibility_name != b.text and caption.text != b.text:
			caption.text = b.text
		var mode := b.get_draw_mode()
		var color: Color = colors.font_color
		if mode == BaseButton.DRAW_DISABLED:
			color = colors.font_disabled_color
		elif mode == BaseButton.DRAW_PRESSED:
			color = colors.font_pressed_color
		elif mode == BaseButton.DRAW_HOVER:
			color = colors.font_hover_color
		if caption.get_theme_color("font_color") != color:
			caption.add_theme_color_override("font_color",color))
