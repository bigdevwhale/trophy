extends Control
## An illustrated card with a cost diamond and two lines of live effects.
## Emits picked when tapped; can be dragged onto a target (drag data: {"card": index, "zone": zone}).

const D = preload("res://game/data.gd")
const T = preload("res://game/texts.gd")
const U = preload("res://game/ui.gd")

signal picked(card)
signal inspected(card)

# Equal cells in the painted sheets. All derived cards keep their family
# or workshop illustration, while stats and tooltip text stay data driven.
const SHEETS := {
	"vows": ["shepot","chernaya_krov","terpenie","stoyka"],
	"cards-art": ["sol","uklon","fakel","metka","krug"],
	"deck-art": ["udar","bolt","kol","blood","zamah","gvozd","kapkan","silok","oil","yad","igla","eye","svecha","molitva","shield","koster"],
	"deck0": ["tesak","plashch","fonar","podrub","kazn","krovopusk","kolun",null,"serp","shchit","maslo_sol","maslo_ser","maslo_zhel","maslo_os","bomba","rastvor"],
	"deck1": ["kislota","vial_sol","vial_ser","vial_zhel","vial_os","vial_ogon","samostrel","solyanoy_kapkan","osinoviy_kol","primanka","zasada","porcha","dogovor","krov_udar","shov","zhertva"],
	"deck2": [null,null,"zaplata","prigovor","post","kropilo","anafema",null,"obet","plet","set_serebr","voda_svyat","strela_ogon","klin","rogatina","kremen"],
	"deck3": ["volchiy_kapkan","chesnok","oborona","dorozhka","tr","fg","br","curse"]
}

static func _painting(key: String) -> AtlasTexture:
	var tile := AtlasTexture.new()
	for sheet in SHEETS:
		var i: int = SHEETS[sheet].find(key)
		if i < 0:
			continue
		var cols := 5 if sheet == "cards-art" else (2 if sheet == "vows" else 4)
		var rows := 1 if cols == 5 else (2 if sheet == "deck3" else cols)
		tile.atlas = U.tex("res://art/amber/%s.png" % sheet)
		var cell := tile.atlas.get_size() / Vector2(cols,rows)
		tile.region = Rect2(Vector2(i % cols, floori(float(i)/cols))*cell, cell).grow(-3)
		tile.filter_clip = true
		return tile
	# A raw trophy shows its owner. Crafted and brewed versions use their station.
	var prefix := key.get_slice("_",0)
	if prefix == "tr":
		tile.atlas = U.tex("res://art/combat/%s.png" % key.get_slice("_",1))
		tile.region = Rect2(Vector2.ZERO,tile.atlas.get_size())
		return tile
	return _painting(prefix if prefix in ["fg","br"] else "curse")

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
var model: Dictionary
var motion: Tween
var _context := {}
var _press := Vector2.ZERO
var _held := false
var _hold_id := 0

func setup(card_id: String, w := 150.0, c := -1, caption := "", context := {}) -> Control:
	id = card_id
	_context = context
	var d := D.card(id)
	cost = int(d.get("cost", 0)) if c < 0 else c
	custom_minimum_size = Vector2(w, w * 1.4)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = size / 2
	engraving = _painting(id)
	var picture := TextureRect.new()
	picture.name = "Painting"
	picture.texture = engraving
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.position = Vector2(2,2)
	picture.size = Vector2(w-4,w*0.8)
	if id == "anafema":
		# Keep the raised hand clear of the cost and the top crop.
		picture.size.y = w * 0.94
	add_child(picture)
	U.wash(picture,PackedColorArray([Color("21121300"),Color("211213ff")]),PackedFloat32Array([0.45,0.96]))
	var big := _big(d,context)
	if big[0] != "":
		var bl := U.title(big[0],roundi(w/(4.7 if big[0].length()>2 else 3.8)),Color("ffdaa2") if big[1].r > big[1].b else Color("bde4ee"))
		bl.add_theme_color_override("font_outline_color", Color("241416"))
		bl.add_theme_constant_override("outline_size", maxi(4, int(w / 23)))
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.position = Vector2(w * 0.02, w * 0.32)
		bl.size = Vector2(w * 0.42, w * 0.29)
		add_child(bl)
	_caption(T.card_name(id), w, Rect2(0.04,0.55,0.92,0.40), 0.195)
	if caption != "":
		_caption(caption,w,Rect2(0.07,0.965,0.86,0.385),0.14)
	else:
		_effects(d,w,context)
	var seal := Control.new()
	seal.mouse_filter = MOUSE_FILTER_IGNORE
	seal.position = Vector2(w*0.69-2 if id == "anafema" else 2,2)
	seal.size = Vector2.ONE * (w * 0.31)
	var diamond := ColorRect.new()
	diamond.color = Color("ffe6bb")
	diamond.draw.connect(func():
		diamond.draw_rect(Rect2(Vector2.ZERO,diamond.size),Color("692912"),false,1.3,true)
		diamond.draw_rect(Rect2(Vector2.ZERO,diamond.size).grow(-2),Color("bd783d"),false,0.9,true))
	diamond.mouse_filter = MOUSE_FILTER_IGNORE
	diamond.size = seal.size * 0.69
	diamond.pivot_offset = diamond.size/2
	diamond.position = (seal.size-diamond.size)/2
	diamond.rotation = PI/4
	seal.add_child(diamond)
	var cl := U.title(str(cost) if not d.get("unplayable",0) else "–",roundi(w*0.20),U.INK)
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal.add_child(U.full(cl))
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
		return [str(T.Effects.guard(d,context)), Color(0.16, 0.24, 0.30)]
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
		var edge := roundf(w * 0.165)
		var suffix := "…" if more > 0 else ""
		var fs := maxi(10,roundi(w * (0.18 if count==1 else 0.15)))
		var width := floorf(w*0.90-edge-2)
		while fs > 8 and face.get_string_size(text+suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > width:
			fs -= 1
		var label := U.title(text+suffix,fs,U.BONE if i==0 else U.GOLD)
		# The row has its own interactive glyph. A second inline icon clips the value.
		label.literal = true
		label.add_theme_font_override("font",face)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var tw := minf(width,ceilf(face.get_string_size(text+suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+1)
		var mid := w * (1.154 + (i-(count-1)*0.5)*0.197)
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
	var l := U.label(copy, fs, U.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	l.literal = area.position.y < 0.9
	l.add_theme_color_override("font_outline_color", Color("211213"))
	l.add_theme_constant_override("outline_size", 3)
	l.position = area.position * w
	l.size = area.size * w
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", -2)
	add_child(l)
	var face := U.font("title" if l.literal else "body")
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
	if not l.literal:
		l.max_lines_visible = lines
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS



func set_state(sel: bool, can: bool) -> void:
	selected = sel
	playable = can
	# Dim only the painting. A card the player cannot afford still needs legible rules.
	get_node("Painting").modulate = Color.WHITE if can else Color(0.58,0.54,0.52)
	queue_redraw()

## A brief reveal in the reward row. Containers keep ownership of position.
func reveal(delay: float) -> void:
	modulate.a = 0
	motion = create_tween().set_parallel()
	motion.tween_property(self,"modulate:a",1.0,0.12).set_delay(delay)
	motion.tween_property(self,"scale",Vector2.ONE,0.28).from(Vector2(0.08,0.87)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
	motion.tween_property(self,"rotation",0.0,0.24).from(-0.09).set_delay(delay)

func show_stack(count: int, matches: bool) -> void:
	stack_size = count
	suggested = matches
	var badge_x := 3.0 if id == "anafema" else size.x-30.0
	if matches:
		get_child(0).self_modulate = Color(1.19,1.12,1.02)
		var pin := PanelContainer.new()
		pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pin.add_theme_stylebox_override("panel", U.Binding.new("tag","normal", Vector4(4,3,4,3)))
		pin.add_child(U.icon_rect(D.card(id).get("mat","eye"),21))
		pin.position = Vector2(badge_x,3)
		add_child(pin)
	if count > 1:
		var tag := PanelContainer.new()
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_stylebox_override("panel", U.Binding.new("tag","normal", Vector4(4,0,4,0)))
		tag.add_child(U.title("×%d" % count,16,U.BONE))
		tag.reset_size()
		tag.position = Vector2(3 if id == "anafema" else size.x-tag.size.x-3,32 if matches else 3)
		add_child(tag)
	queue_redraw()

func _draw() -> void:
	for i in range(mini(3,stack_size),1,-1):
		draw_texture_rect(U.tex("res://art/ui/card.png"),Rect2(Vector2(2,2)*(i-1),size),false,Color("897259"))
	if selected:
		draw_rect(Rect2(Vector2.ZERO,size).grow(2), Color("ffcd82"), true)
	draw_rect(Rect2(Vector2.ZERO,size),Color("211213"))
	draw_rect(Rect2(Vector2.ZERO,size).grow(-0.75), Color("edc599") if playable else Color("927f6c"), false,1.5)
	var trim := Color("e6af6b") if playable else Color("927f6c")
	U.Trim.rule(self,size.x*0.959,size.x*0.09,Color(trim,0.70))
	for side in [0,1]:
		var start := Vector2(size.x*side,size.y)
		var dx := 1.0 if side==0 else -1.0
		draw_colored_polygon(PackedVector2Array([start,start+Vector2(0,-size.x*0.13),start+Vector2(size.x*0.13*dx,0)]),trim)
		U.Trim.lozenge(self,start+Vector2(0.048*dx,-0.048)*size.x,Vector2.ONE*size.x*0.03,U.RUST)
	if selected:
		var pos := Vector2(size.x/2,size.y)
		draw_colored_polygon(PackedVector2Array([pos+Vector2(-10,-5),pos+Vector2(10,-5),pos+Vector2(10,9),pos+Vector2(0,4),pos+Vector2(-10,9)]), U.RED)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = e.position
			if not U.in_long_list(self):
				U.sfx("pick", -6)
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
				if U.in_long_list(self):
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
	elif selected or (motion and motion.is_running()):
		return
	elif what == NOTIFICATION_MOUSE_ENTER and playable:
		create_tween().tween_property(self, "scale", Vector2(1.05, 1.05), 0.08)
	elif what == NOTIFICATION_MOUSE_EXIT:
		create_tween().tween_property(self, "scale", Vector2(1, 1), 0.08)

func _get_drag_data(_pos: Vector2) -> Variant:
	if not draggable or not playable or has_node("CardBack"):
		return null
	_hold_id += 1
	_held = true
	var prev := Control.new()
	var ghost := new().setup(id,size.x,cost,"",_context)
	ghost.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	ghost.modulate = Color(1, 1, 1, 0.85)
	ghost.position = -size / 2
	ghost.rotation_degrees = -4
	prev.add_child(ghost)
	set_drag_preview(prev)
	if not selected:
		picked.emit(self)
	return {"card": index, "zone": zone, "model": model}
