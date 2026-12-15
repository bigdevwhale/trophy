extends Control
## A card on the table: a sheet of old card with a wax seal for its cost, its name in the old face,
## a large mark in the middle (the material, or what it does) and the rule in ink.
## Emits picked when tapped; can be dragged onto a target (drag data: {"card": index, "zone": zone}).

const D = preload("res://game/data.gd")
const T = preload("res://game/texts.gd")
const U = preload("res://game/ui.gd")

# Row-major positions on the equipment engraving sheet.
const EQUIPMENT := {
	"zamah": 0, "podrub": 0, "kolun": 0, "bolt": 1, "fakel": 2, "tesak": 3,
	"gvozd": 4, "plashch": 5, "fonar": 6, "serp": 7,
	"bomba": 8, "plet": 9, "svecha": 10, "samostrel": 11,
	"koster": 12, "igla": 13, "shov": 13, "nit": 13, "dogovor": 14, "kazn": 15,
}
# the second sheet (art/ui/equipment2.png, tools/gen_tools.py): cards that used to share a generic woodcut
const EQUIPMENT2 := {
	"rogatina": 0, "kremen": 1, "chesnok": 2, "strela_ogon": 3,
	"set_serebr": 4, "voda_svyat": 5, "klin": 6, "oborona": 7,
	"volchiy_kapkan": 8, "dorozhka": 9, "kapkan": 10, "silok": 11,
	"kropilo": 12, "krug": 13, "primanka": 14, "yad": 15,
}

signal picked(card)
signal inspected(card)

var engraving: AtlasTexture
var id := ""
var index := 0
var zone := "hand"
var cost := 0
var stack_size := 1
var suggested := false
var selected := false
var playable := true
var draggable := true
var _press := Vector2.ZERO
var _held := false
var _hold_id := 0

func setup(card_id: String, w := 150.0, c := -1, caption := "", context := {}) -> Control:
	id = card_id
	var d := D.card(id)
	cost = int(d.get("cost", 0)) if c < 0 else c
	custom_minimum_size = Vector2(w, w * 1.4)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = size / 2
	var paper := Panel.new()
	paper.add_theme_stylebox_override("panel", U.Binding.new("card", "normal", Vector4.ZERO))
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.full(paper)
	add_child(paper)
	var pool: String = d.get("pool", "")
	# class and trophy cards carry a coloured thread along the top
	var band := {"execut": Color(0.45, 0.14, 0.10), "alch": Color(0.20, 0.34, 0.30), "trap": Color(0.36, 0.30, 0.16),
		"trophy": Color(0.30, 0.22, 0.30), "forged": Color(0.30, 0.30, 0.34), "brewed": Color(0.22, 0.30, 0.40), "curse": Color(0.25, 0.10, 0.28)}
	if band.has(pool):
		var br := ColorRect.new()
		br.color = band[pool]
		br.position = Vector2(w * 0.16, w * 0.066)
		br.size = Vector2(w * 0.68, maxf(2.0, w * 0.018))
		br.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(br)
	# Keep the engraving clear of the value and cost, even in a fanned hand.
	if EQUIPMENT2.has(id) and ResourceLoader.exists("res://art/ui/equipment2.png"):
		engraving = U.engraving(EQUIPMENT2[id],true,2)
	else:
		engraving = U.engraving(EQUIPMENT[id],true) if EQUIPMENT.has(id) else U.engraving(_woodcut(d))
	var print_mark := TextureRect.new()
	print_mark.texture = engraving
	print_mark.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	print_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	print_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	print_mark.size = Vector2.ONE * w * 0.52
	print_mark.position = Vector2(w * 0.24, w * 0.39)
	add_child(print_mark)
	# A coloured underline supplements the printed material name.
	var inks := {"salt": "f9eed1", "iron": "433e3d", "silver": "b7d9ee", "fire": "b23a13", "aspen": "39592f"}
	var material := T.Effects.material_for(d,context)
	if inks.has(material):
		var stroke := ColorRect.new()
		stroke.color = Color(inks[material])
		stroke.position = Vector2(w * 0.37, w * 0.90)
		stroke.size = Vector2(w * 0.26, maxf(1, w * 0.016))
		stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(stroke)
	var big := _big(d,context)
	if big[0] != "":
		var bl := U.label(big[0], int(w / (4.6 if big[0].length() > 2 else 3.5)), big[1], HORIZONTAL_ALIGNMENT_CENTER, false)
		bl.add_theme_color_override("font_outline_color", Color("f6e5bb"))
		bl.add_theme_constant_override("outline_size", maxi(4, int(w / 23)))
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.position = Vector2(w * 0.03, w * 0.61)
		bl.size = Vector2(w * 0.46, w * 0.32)
		add_child(bl)
	_caption(T.card_name(id), w, Rect2(0.21, 0.09, 0.71, 0.32), 0.16)
	if caption != "":
		_caption(caption,w,Rect2(0.09,0.91,0.82,0.43),0.14)
	else:
		_effects(d,w,context)
	# the wax seal with the cost
	var seal := Control.new()
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.position = Vector2(-w * 0.05, -w * 0.05)
	seal.size = Vector2(w * 0.32, w * 0.32)
	var sr := U.image("res://art/ui/seal.png", seal.size)
	U.full(sr)
	seal.add_child(sr)
	var cl := U.label(str(cost) if not d.get("unplayable", 0) else "–", int(w / 5.4), U.BONE, HORIZONTAL_ALIGNMENT_CENTER, false)
	cl.add_theme_font_override("font", U.font("title"))
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cl.add_theme_color_override("font_outline_color", Color(0.18, 0.03, 0.02))
	cl.add_theme_constant_override("outline_size", 6)
	U.full(cl)
	seal.add_child(cl)
	add_child(seal)
	queue_redraw()
	return self

## The card's main number and its ink: damage (with the number of blows), or else the guard it gives.
func _big(d: Dictionary, context := {}) -> Array:
	var dmg := T.Effects.damage(d) if d.has("dmg") else int(d.get("trap",{}).get("dmg",0))
	if d.has("trap") and not d.has("dmg"):
		dmg += int(context.get("trap_plus",0))
	if dmg > 0:
		var hits := int(d.get("hits", 1))
		return [str(dmg) + ("×%d" % hits if hits > 1 else ""), Color(0.50, 0.12, 0.08)]
	if int(d.get("block", 0)) > 0:
		return [str(int(d.block)), Color(0.16, 0.24, 0.30)]
	return ["", U.INK]

## Two short lines remain readable in a fanned hand. An ellipsis points to further
## rules on the full leaf, which is also available for unplayable cards.
func _effects(d: Dictionary, w: float, context: Dictionary) -> void:
	var rows := T.Effects.describe(d,context)
	var ru := preload("res://game/meta.gd").lang() == "ru"
	if d.has("trap") and d.trap.has("mat"):
		rows.insert(1,{"icon":d.trap.mat, "short":T.mat(d.trap.mat).capitalize()})
	if rows.size() == 1 and d.get("target") == "part":
		rows.append({"icon":"@trophy","short":"По части" if ru else "Part only"})
	if d.has("rot"):
		rows[0].short = ("−%d в ход" if ru else "−%d/turn") % int(d.rot)
	var count := mini(rows.size(),2)
	var face := U.font("title")
	for i in count:
		var more := rows.size() - count if i == count - 1 else 0
		var text: String = rows[i].short
		var spans := U.InlineLabel.G.matches(text)
		var term := ""
		if spans.size()==1:
			var span: Array = spans[0]
			var value := (text.left(span[0])+text.substr(span[1])).strip_edges()
			if not value.is_empty():
				term = span[2]
				if span[3]:
					text = value
		var edge := roundf(w * 0.155)
		var suffix := "…" if more > 0 else ""
		var fs := maxi(9,roundi(w * (0.138 if count==1 else 0.124)))
		var width := floorf(w*0.86-edge-2)
		while fs > 8 and face.get_string_size(text+suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > width:
			fs -= 1
		var label := U.title(text+suffix,fs,U.INK if i==0 else U.RUST)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var tw := minf(width,ceilf(face.get_string_size(text+suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+1)
		var mid := w * (1.116 + (i-(count-1)*0.5)*0.197)
		var x := floorf((w-edge-tw-2)/2.0)
		var symbol: String = rows[i].icon
		var icon: TextureRect
		if term.is_empty():
			icon = U.icon_rect("@" + symbol if symbol in D.MATS else symbol,int(edge))
			add_child(icon)
		else:
			icon = U.InlineLabel.G.glyph(self,term)
			label.accessibility_name = rows[i].short
		icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.position = Vector2(x,roundf(mid-edge*0.5))
		icon.size = Vector2.ONE*edge
		label.size = Vector2(tw,ceilf(face.get_height(fs)))
		label.position = Vector2(x+edge+2,roundf(mid-label.size.y/2))
		add_child(label)

func _caption(copy: String, w: float, area: Rect2, ratio: float) -> void:
	var fs := roundi(w * ratio)
	var l := U.label(copy, fs, U.INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.literal = area.position.y < 0.5
	l.position = area.position * w
	l.size = area.size * w
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", -2)
	add_child(l)
	var face := U.font("title" if area.position.y < 0.5 else "body")
	l.add_theme_font_override("font", face)
	var lines := 1
	while true:
		var line_height := face.get_height(fs) - 2
		lines = maxi(1, floori((area.size.y * w + 1) / line_height))
		var needed := face.get_multiline_string_size(copy, HORIZONTAL_ALIGNMENT_CENTER, floorf(area.size.x * w) - 1, fs).y
		var fits := needed <= lines * face.get_height(fs) + 1
		for word in copy.split(" ", false):
			if face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > floorf(area.size.x * w) - 1:
				fits = false
				break
		if fits or fs <= 9:
			break
		fs -= 1
	l.add_theme_font_size_override("font_size", fs)
	l.size = area.size * w
	if area.position.y > 0.5:
		l.max_lines_visible = lines
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _woodcut(d: Dictionary) -> int:
	if d.has("trap") or d.has("trap_all"):
		return 8
	if d.has("prayer") or id == "post":
		return 10
	if d.has("rot") or d.get("pool") == "curse":
		return 11
	if d.has("heal"):
		return 7
	if d.has("coat") or d.has("poison") or d.get("pool") == "brewed":
		return 9
	if d.has("bleed_plus"):
		return 15
	if d.has("reveal") or d.has("mark"):
		return 6
	if d.get("pool") == "trophy":
		return 13
	if d.has("mat"):
		return {"iron": 0, "silver": 2, "aspen": 3, "fire": 4, "salt": 5}.get(d.mat, 12)
	if d.has("block") or d.has("natisk_block"):
		return 1
	return 12 if d.has("dmg") else 14

func set_state(sel: bool, can: bool) -> void:
	selected = sel
	playable = can
	modulate = Color(1, 1, 1) if can else Color(0.74, 0.72, 0.70)
	queue_redraw()

func show_stack(count: int, matches: bool) -> void:
	stack_size = count
	suggested = matches
	if matches:
		get_child(0).self_modulate = Color(1.19,1.12,1.02)
		var pin := PanelContainer.new()
		pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pin.add_theme_stylebox_override("panel", U.Binding.new("tag","normal", Vector4(4,3,4,3)))
		pin.add_child(U.icon_rect(D.card(id).get("mat","eye"),21))
		pin.position = Vector2(size.x-25,-6)
		add_child(pin)
	if count > 1:
		var tag := PanelContainer.new()
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_stylebox_override("panel", U.Binding.new("tag","normal", Vector4(4,0,4,0)))
		tag.add_child(U.title("×%d" % count,16,U.BONE))
		tag.position = Vector2(size.x - 27, size.x * 0.89 - 21)
		add_child(tag)
	queue_redraw()

func _draw() -> void:
	for i in range(mini(3,stack_size),1,-1):
		draw_texture_rect(U.tex("res://art/ui/card.png"),Rect2(Vector2(2,2)*(i-1),size),false,Color("897259"))
	if selected:
		draw_style_box(U.Binding.new("primary"), Rect2(Vector2(-4,-4),size+Vector2(8,8)))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = e.position
			_held = false
			_hold_id += 1
			var my := _hold_id
			get_tree().create_timer(0.45).timeout.connect(func(): _hold_check(my))
		else:
			_hold_id += 1
			if _held:
				_held = false
				return
			if e.position.distance_to(_press) < 12:
				U.sfx("pick", -6)
				picked.emit(self)
	elif e is InputEventMouseMotion and e.position.distance_to(_press) > 14:
		_hold_id += 1

## Held without moving: read the card instead of playing it.
func _hold_check(my: int) -> void:
	if my != _hold_id or not is_inside_tree():
		return
	_held = true
	U.sfx("pick", -10)
	inspected.emit(self)

func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:
		_hold_id += 1
		_held = true
	elif what == NOTIFICATION_MOUSE_ENTER and playable:
		create_tween().tween_property(self, "scale", Vector2(1.05, 1.05), 0.08)
	elif what == NOTIFICATION_MOUSE_EXIT:
		create_tween().tween_property(self, "scale", Vector2(1, 1), 0.08)

func _get_drag_data(_pos: Vector2) -> Variant:
	if not draggable or not playable:
		return null
	var prev := Control.new()
	var ghost := duplicate(0)
	ghost.modulate = Color(1, 1, 1, 0.85)
	ghost.position = -size / 2
	ghost.rotation_degrees = -4
	prev.add_child(ghost)
	set_drag_preview(prev)
	picked.emit(self)
	return {"card": index, "zone": zone}
