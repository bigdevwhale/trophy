extends RefCounted
## Shared typography, ink, parchment and brass trim.
const Binding = preload("res://game/binding.gd")
const Trim = preload("res://game/trim.gd")
const InlineLabel = preload("res://game/inline_label.gd")
const BONE := Color("fff0d4")
const INK := Color("25201a")
const INK_SOFT := Color("4c4031")
const RUST := Color("823421")
const DIM := Color("dac6af")
const RED := Color("932e1d")
const TEAL := Color("214843")
const DARK := Color("291716f2")
const GOLD := Color("f0c384")

static var _tex := {}
static var _fonts := {}
static var _cutout: ShaderMaterial

static func part_material() -> ShaderMaterial:
	if not _cutout:
		_cutout = ShaderMaterial.new()
		_cutout.shader = preload("res://game/cutout.gdshader")
	return _cutout

static func family_portrait(family: String) -> String:
	return "res://art/combat/%s.png" % family

## Map the largest centred disc of a painting onto a round portrait mount.
## Polygon UVs refer to the full texture, including for cards cut from a sheet.
static func draw_medallion(canvas: CanvasItem, art: Texture2D, center: Vector2, radius: float, tint := Color.WHITE) -> void:
	var source := Rect2(Vector2.ZERO,art.get_size())
	if art is AtlasTexture:
		source = art.region
		art = art.atlas
	var origin := source.get_center()
	var half := minf(source.size.x,source.size.y) * 0.5
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 80:
		var dir := Vector2.from_angle(TAU * i / 80)
		points.append(center + dir * radius)
		uvs.append((origin + dir * half) / art.get_size())
	canvas.draw_colored_polygon(points,tint,uvs,art)

static func uses_sheet(path: String) -> bool:
	if not path.begins_with("res://art/parts/"):
		return false
	var family := path.get_file().get_slice("_",0)
	return preload("res://game/data.gd").families.get(family,{}).get("district",false)

## A short sound through the Snd autoload.
static func sfx(name: String, vol_db := 0.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var s := tree.root.get_node_or_null("Snd")
	if s:
		s.play(name, vol_db)

## Touch down should be heard at once, not when the finger lifts. In a list long enough
## to drag, the touch may be the start of a scroll, so there the sound waits for the press.
static func press_sound(b: BaseButton, name: String, vol_db := 0.0) -> void:
	b.button_down.connect(func():
		if not in_long_list(b):
			sfx(name, vol_db))
	b.pressed.connect(func():
		if in_long_list(b):
			sfx(name, vol_db))

static func in_long_list(node: Node) -> bool:
	var p := node.get_parent()
	while p:
		if p is ScrollContainer:
			var v: ScrollBar = p.get_v_scroll_bar()
			var h: ScrollBar = p.get_h_scroll_bar()
			if v.max_value > v.page + 1 or h.max_value > h.page + 1:
				return true
		p = p.get_parent()
	return false

static func ambience(name: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var s := tree.root.get_node_or_null("Snd")
	if s:
		s.ambience(name)

static func music(name: String, fade := 2.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var s := tree.root.get_node_or_null("Snd")
	if s:
		s.music(name, fade)

static func fight_music(great_beast: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var s := tree.root.get_node_or_null("Snd")
	if s:
		s.fight_music(great_beast)

static func tex(path: String) -> Texture2D:
	# A run can visit dozens of large scenes. Let Godot release each one
	# once the last screen using it is gone.
	if path.begins_with("res://art/bg/") or path.ends_with("_tall.jpg"):
		return load(path) if ResourceLoader.exists(path) else null
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	_tex[path] = t
	return t

const FIELD_ICONS := {"satchel":"pouch","feather":"quill","eye":"sight","blow":"damage","guard":"guard","blood":"bleed","skull":"hex"}

static func icon(name: String) -> Texture2D:
	if name.begins_with("stat_"):
		return tex(InlineLabel.G.path(name.trim_prefix("stat_")))
	if FIELD_ICONS.has(name):
		return tex(InlineLabel.G.path(FIELD_ICONS[name]))
	if name.begins_with("@"):
		var key := name.substr(1)
		if not _tex.has(name):
			_tex[name] = engraving(TOOLS[key],true) if TOOLS.has(key) else engraving(WOODCUTS[key])
		return _tex[name]
	var t := tex("res://art/icons/%s.png" % name)
	return t if t else tex("res://art/ui/%s.png" % name)

static func ornament(key: String) -> Texture2D:
	return tex("res://art/amber/%s.svg" % key)

static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var f := FontVariation.new()
	f.base_font = preload("res://art/type/Alegreya.ttf")
	f.variation_opentype = { "weight": {"title": 625, "button": 570, "display": 545, "hand": 440}.get(kind, 485) }
	# Lining figures keep health, price and damage on a common baseline.
	f.opentype_features = {0x6c6e756d: 1, 0x746e756d: 1}
	if kind in ["button", "display"]:
		f.base_font = preload("res://art/type/Kurale-Regular.ttf")
	elif kind == "cover":
		f.base_font = preload("res://art/type/Triodion-Regular.ttf")
	if kind == "display":
		f.spacing_glyph = 2
	_fonts[kind] = f
	return f

# ---------------------------------------------------------------- text

## wrap: only for labels that get their width from a vertical container or an explicit minimum width.
static func label(text: String, size := 20, color := BONE, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := true) -> Label:
	var l := InlineLabel.new()
	l.text = text
	l.add_theme_font_override("font", font("body"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	# Small hints and counters often sit directly on the painting.
	if color.get_luminance() > 0.43:
		l.add_theme_constant_override("outline_size", 3)
		l.add_theme_color_override("font_outline_color", Color("21120fee"))
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func row_label(text: String, size := 18, color := BONE) -> Label:
	return label(text, size, color, HORIZONTAL_ALIGNMENT_LEFT, false)

## Only light headings need a shadow against painted backgrounds.
static func title(text: String, size := 40, color := BONE, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := label(text, size, color, align, false)
	l.add_theme_font_override("font", font("button" if size >= 26 else "title"))
	if color.get_luminance() < 0.3:
		return l
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 1)
	return l

## Reading text for notes, clues and the journal.
static func hand(text: String, size := 22, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := true) -> Label:
	var l := label(text, maxi(16, roundi(size * 0.96)), color, align, wrap)
	l.add_theme_font_override("font", font("hand"))
	return l

## Ink on paper in the reading face.
static func ink(text: String, size := 18, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return label(text, size, color, align, true)

static func rich(text: String, size := 18, color := BONE) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = text
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("italics_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", color)
	return r

## An ornamental ink line under headings.
static func divider(w := 320.0, light := true) -> Control:
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := TextureRect.new()
	r.texture = ornament("vines")
	r.custom_minimum_size = Vector2(w, w / 14.0)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate = GOLD if light else RUST
	c.add_child(r)
	return c

static func heading(text: String, size := 40) -> Control:
	var v := vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading_label := title(text, size)
	heading_label.literal = true
	v.add_child(heading_label)
	v.add_child(divider(minf(420.0, size * 9.0)))
	return v

# ---------------------------------------------------------------- paper

## margin: texture margins (one number, or Vector4 left, top, right, bottom); 0 stretches the whole picture.
static func _tex_style(path: String, margin, content: Vector4) -> StyleBox:
	var t := tex(path)
	if t == null:
		var f := StyleBoxFlat.new()
		f.bg_color = Color(0.80, 0.75, 0.63)
		f.content_margin_left = content.x
		f.content_margin_top = content.y
		f.content_margin_right = content.z
		f.content_margin_bottom = content.w
		return f
	var s := StyleBoxTexture.new()
	s.texture = t
	var m: Vector4 = margin if margin is Vector4 else Vector4(margin, margin, margin, margin)
	s.texture_margin_left = m.x
	s.texture_margin_top = m.y
	s.texture_margin_right = m.z
	s.texture_margin_bottom = m.w
	s.content_margin_left = content.x
	s.content_margin_top = content.y
	s.content_margin_right = content.z
	s.content_margin_bottom = content.w
	return s

static func sheet_style() -> StyleBox:
	return Binding.new("paper", "normal", Vector4(34, 24, 34, 24))

static func sheet() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sheet_style())
	return p

static func shade() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Binding.new("tag", "normal", Vector4(16,10,16,10)))
	return p

static func panel(dark := true) -> PanelContainer:
	return shade() if dark else sheet()

static func note() -> PanelContainer:
	var p := sheet()
	p.add_theme_stylebox_override("panel", Binding.new("note","normal",Vector4(34,40,34,30)))
	return p

static func tag_style(lit := false) -> StyleBox:
	return Binding.new("tag", "hover" if lit else "normal", Vector4(14, 6, 14, 6))

static func _style_button(b: Button, seal: bool, size: int, literal := false) -> void:
	b.add_theme_font_override("font", font("button"))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", BONE)
	b.add_theme_constant_override("outline_size", 2)
	b.add_theme_color_override("font_outline_color", Color("48190e" if seal else "241512"))
	b.add_theme_color_override("font_hover_color", Color("fff2cb"))
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color("c6b7a5"))
	for mode in ["normal","hover","pressed","disabled"]:
		var pad := 23 if seal else 14
		b.add_theme_stylebox_override(mode, Binding.new("primary" if seal else "button", mode, Vector4(pad,6,pad,6)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(52, maxf(50, size * 2.45))
	if not literal:
		b.ready.connect(InlineLabel.attach.bind(b))

static func button(text: String, cb: Callable, size := 22, wide := false, literal := false) -> Button:
	var b := Button.new()
	b.text = text
	_style_button(b, false, size, literal)
	if wide:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	press_sound(b, "pick", -4)
	b.pressed.connect(cb)
	return b

static func village_sign(key: String, caption: String, hint: String, cb: Callable) -> Button:
	var b := button(caption,cb,22)
	var ru := preload("res://game/meta.gd").lang()=="ru"
	b.custom_minimum_size = Vector2(154,72 if hint else 60)
	b.add_theme_font_override("font",font("cover" if ru else "title"))
	if not ru:
		b.add_theme_font_size_override("font_size",19)
	b.add_theme_color_override("font_color",Color("f6e2bb"))
	var blank := StyleBoxEmpty.new()
	blank.content_margin_left = 60
	blank.content_margin_right = 21
	blank.content_margin_bottom = 21 if hint else 2
	for state in ["normal","hover","pressed"]:
		b.add_theme_stylebox_override(state,blank)
	var wood := Control.new()
	wood.show_behind_parent = true
	wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(full(wood))
	wood.draw.connect(func(): Trim.plank(wood,b.get_draw_mode()))
	b.draw.connect(wood.queue_redraw)
	var emblem := TextureRect.new()
	emblem.texture = ornament("etch-"+key)
	emblem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(emblem)
	emblem.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	emblem.position = Vector2(18,b.size.y/2-20)
	emblem.size = Vector2(39,39)
	if hint:
		var action := label(hint,16,DIM,HORIZONTAL_ALIGNMENT_CENTER,false)
		b.add_child(action)
		action.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		action.offset_left = blank.content_margin_left
		action.offset_right = -21
		action.offset_top = -34
		action.offset_bottom = -9
		action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.accessibility_name = caption + " · " + hint
	return b

## Primary action.
static func seal_button(text: String, cb: Callable, size := 22, wide := false) -> Button:
	var b := Button.new()
	b.text = text
	_style_button(b, true, size)
	if wide:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	press_sound(b, "seal", -3)
	b.pressed.connect(cb)
	return b

## The small gear that opens the settings without leaving the hunt.
static func gear(cb: Callable) -> Button:
	var b := Button.new()
	b.name = "Gear"
	b.flat = true
	b.icon = ornament("gear")
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(44, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = preload("res://game/texts.gd").t("settings")
	for st in ["normal", "hover", "pressed"]:
		var pad := StyleBoxEmpty.new()
		pad.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, pad)
	press_sound(b, "pick", -4)
	b.pressed.connect(cb)
	return b

## A big round wax seal pressed to end something: the turn, the hunt. The words are pressed into the wax.
static func round_seal(text: String, cb: Callable, d := 92.0) -> Button:
	var b := Button.new()
	b.text = text.replace(" ", "\n")
	b.add_theme_font_override("font", font("title"))
	b.add_theme_font_size_override("font_size", int(d / 5.6))
	b.add_theme_color_override("font_color", Color(0.98, 0.88, 0.78))
	b.add_theme_color_override("font_hover_color", Color(1, 0.96, 0.85))
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.5, 0.45))
	b.add_theme_color_override("font_outline_color", Color(0.22, 0.03, 0.02))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_constant_override("line_spacing", -4)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := _tex_style("res://art/ui/seal.png", 0, Vector4(6, 6, 6, 6))
		if sb is StyleBoxTexture:
			(sb as StyleBoxTexture).modulate_color = {"normal": Color(1, 1, 1), "hover": Color(1.2, 1.08, 1.0), "pressed": Color(0.8, 0.7, 0.7), "disabled": Color(0.45, 0.42, 0.42)}[st]
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(d, d)
	press_sound(b, "seal")
	b.pressed.connect(cb)
	b.resized.connect(func(): b.pivot_offset = b.size / 2)
	b.mouse_entered.connect(func(): b.create_tween().tween_property(b, "scale", Vector2(1.06, 1.06), 0.1))
	b.mouse_exited.connect(func(): b.create_tween().tween_property(b, "scale", Vector2(1, 1), 0.1))
	return b

## The same woodcuts appear on the cards and in the hunter's notes.
static func engraving(tile: int, equipment := false, sheet := 1) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = tex(("res://art/ui/equipment2.png" if sheet == 2 else "res://art/ui/equipment.png") if equipment else "res://art/ui/woodcuts.png")
	var cell := atlas.atlas.get_size() / 4.0
	atlas.region = Rect2(Vector2(tile % 4, floori(tile / 4.0)) * cell, cell)
	return atlas

const WOODCUTS := {"iron":0, "shield":1, "silver":2, "aspen":3, "fire":4, "salt":5, "eye":6, "herbs":7, "trap":8, "vial":9,
	"prayer":10, "skull":11, "claw":12, "trophy":13, "feather":14, "drop":15}
const TOOLS := {"axe":0, "candle":10, "thread":13}

static func print_icon(key: String, edge: int) -> TextureRect:
	var mark := TextureRect.new()
	mark.texture = icon("@" + key)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.custom_minimum_size = Vector2.ONE * edge
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.material = part_material()
	return mark

static func icon_rect(name: String, sz := 28) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(name)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.custom_minimum_size = Vector2(sz, sz)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func image(path: String, sz: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(path)
	if uses_sheet(path):
		r.material = part_material()
	if path.begins_with("res://art/combat/") or path.begins_with("res://art/hunters/"):
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.custom_minimum_size = sz
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Keep one scale on both axes. The returned rect includes the cropped margins
## so that points painted on the source can be mapped to the visible area.
static func cover_rect(source: Vector2, frame: Rect2, focus := Vector2(0.5,0.5)) -> Rect2:
	var scaled := source * maxf(frame.size.x/source.x, frame.size.y/source.y)
	var origin := (frame.size/2-focus*scaled).clamp(frame.size-scaled,Vector2.ZERO)
	return Rect2(frame.position+origin,scaled)

## Only full-page scenes switch paintings. Wide inserts and the interactive
## district maps keep their own composition and coordinates.
static func scene_art(path: String, portrait: bool) -> String:
	if portrait:
		match path:
			"res://art/bg/village.jpg": return "res://art/amber/marsh-town.png"
			"res://art/bg/village_forest.jpg": return "res://art/amber/village-art.png"
			"res://art/bg/village_manor.jpg": return "res://art/amber/manor-town.png"
		var tall := path.get_basename()+"_tall.jpg"
		if ResourceLoader.exists(tall):
			return tall
	return path

## A background picture that covers the area, cropped to keep its middle.
static func backdrop(path: String, dim := 0.0) -> Control:
	var root := Control.new()
	full(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := TextureRect.new()
	r.texture = tex(path)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if path.ends_with("_tall.jpg"):
		var paper := ShaderMaterial.new()
		paper.shader = preload("res://game/paper.gdshader")
		r.material = paper
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full(r)
	root.add_child(r)
	if dim > 0:
		var c := ColorRect.new()
		c.color = Color(0.13, 0.058, 0.04, dim * 0.88)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		full(c)
		root.add_child(c)
	return root

static func mat_color(m: String) -> Color:
	match m:
		"silver": return Color(0.75, 0.78, 0.80)
		"salt": return Color(0.92, 0.90, 0.84)
		"aspen": return Color(0.55, 0.62, 0.40)
		"fire": return Color(0.85, 0.45, 0.20)
		"iron": return Color(0.45, 0.45, 0.48)
	return DIM

## A transparent action for the quieter links under the primary button.
static func link(text: String, cb: Callable, size := 19, literal := false) -> Button:
	var b := button(text, cb, size, true, literal)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_color_override("font_hover_color", BONE)
	b.add_theme_color_override("font_outline_color", Color("0d1516"))
	b.add_theme_constant_override("outline_size", 3)
	return b

static func wash(host: Control, colors: PackedColorArray, offsets: PackedFloat32Array, horizontal := false) -> void:
	var tx := GradientTexture2D.new()
	tx.gradient = Gradient.new()
	tx.gradient.offsets = offsets
	tx.gradient.colors = colors
	tx.fill_to = Vector2.RIGHT if horizontal else Vector2.DOWN
	var rect := TextureRect.new()
	rect.texture = tx
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(full(rect))

static func fade(host: Control, horizontal := false) -> void:
	var colors := PackedColorArray([Color("281310d9"), Color("29151400"), Color("221212ba"), Color("1f1011f5")])
	if horizontal:
		colors = PackedColorArray([Color("211011ed"), Color("2a1516c9"), Color("371b1533"), Color("26101028")])
	wash(host, colors, PackedFloat32Array([0, 0.38, 0.68, 1]), horizontal)
