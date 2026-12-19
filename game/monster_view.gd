extends Control
## A painted battle pose with separately targetable parts ordered by data/rig.json.
## Each mark is a button and a drop target. A matching point on the figure is also tappable.
const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const T = preload("res://game/texts.gd")
const U = preload("res://game/ui.gd")

signal target_chosen(t: int)
signal target_inspected(t: int)
signal card_dropped(data: Dictionary, t: int)

var b                         # the battle
var _bg: TextureRect
var _fig: Control
var _fog: TextureRect
var _caption: Control
var _lines: Control
var _points := {}
var _spots := {}              # part index -> a tappable point on the painted body itself
var _plaques := {}            # target index (-1 body) -> Control
var _sprites := {}            # part index -> [TextureRect]
var _body_sprite: TextureRect
var _trophy_row: HBoxContainer
var _preview := {}
var _reactions := {}
var _valid := []              # targets the selected card can hit
var _wobble := 0.0
var _anchor_px := {}          # attachment points from the creature rig
var _mounts: Control
var fig_rect := Rect2()
var compact := false
var reveal_weakness := false
var bottom_pad := 0.0       # the status strip lies over the bottom of the place: plaques keep clear of it
var _nums := {}             # "target/kind" -> the damage number now rising there

func setup(battle, place_art: String) -> void:
	b = battle
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_bg = TextureRect.new()
	_bg.texture = U.tex("res://art/bg/%s.jpg" % place_art)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.modulate = Color(0.88, 0.80, 0.74)
	add_child(_bg)
	_fig = Control.new()
	_fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fig)
	_fog = TextureRect.new()
	_fog.texture = _fog_texture()
	_caption = Control.new()
	_caption.mouse_filter = MOUSE_FILTER_IGNORE
	_caption.draw.connect(_draw_heading)
	add_child(_caption)
	_fog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fog.stretch_mode = TextureRect.STRETCH_SCALE
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fog)
	_lines = Control.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.draw.connect(_draw_lines)
	add_child(_lines)
	_trophy_row = U.hbox(6)
	_trophy_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_trophy_row)
	_build_figure()
	refresh()
	_plaques[-1] = _make_plaque(-1)
	for i in b.parts.size():
		_plaques[i] = _make_plaque(i)
	resized.connect(_layout)
	_layout()

func _fog_texture() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color("260e0900"),Color("260e0900"),Color("260e0988")])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	return gt

func _body_layer(fam: String) -> TextureRect:
	var body := U.image(U.family_portrait(fam),Vector2.ZERO)
	body.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_fig.add_child(body)
	return body

# The creature is painted as a whole. Its detachable parts sit on their
# own target seals, including foreign parts not native to this silhouette.
func _build_figure() -> void:
	var fam: String = b.body.fam
	_body_sprite = _body_layer(fam)
	_body_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var edges := ShaderMaterial.new()
	edges.shader = preload("res://game/painting.gdshader")
	_body_sprite.material = edges
	_body_sprite.add_to_group("coach_avoid")
	if b.body.has("rival"):
		_body_sprite.self_modulate = Color(D.rivals[b.body.rival].tint)
	_mounts = Control.new()
	var mounts := _mounts
	mounts.mouse_filter = MOUSE_FILTER_IGNORE
	_fig.add_child(mounts)
	mounts.draw.connect(func():
		for i in _points:
			var point: Control = _points[i]
			if point.visible:
				var pos := point.position+point.size/2
				U.Trim.seal(mounts,pos,Color("c49c69") if not b.parts[i].silhouette else Color("443933"),b.cyc == i or i in _valid))
	for i in b.parts.size():
		var p: Dictionary = b.parts[i]
		var key: String = p.fam + "_" + p.id
		var spec: Dictionary = D.rig.parts[key]
		var pieces := []
		for suffix in (["_l","_r"] if spec.get("pair",false) else [""]):
			var path := "res://art/parts/%s%s.png" % [key,suffix]
			var sprite := U.image(path,Vector2.ZERO)
			sprite.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_fig.add_child(sprite)
			pieces.append(sprite)
		_sprites[i] = pieces
		if p.get("brand","")!="":
			var brand := U.icon_rect("brand_"+p.brand,16)
			brand.position = Vector2(-4,15)
			pieces[0].add_child(brand)

## Great beasts keep their combat silhouette when mounted in the field guide.
func setup_portrait(boss: Dictionary) -> Control:
	process_mode = Node.PROCESS_MODE_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fig = Control.new()
	_fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fig)
	var shadow := _body_layer(boss.body)
	shadow.modulate = Color("180f0b80")
	_body_sprite = _body_layer(boss.body)
	var fit := func():
		shadow.size = size
		shadow.position = size*Vector2(0.01,0.03)
		_body_sprite.size = size
	resized.connect(fit)
	ready.connect(fit)
	return self

func _layout() -> void:
	if size.x < 40 or size.y < 40:
		return
	_bg.size = size
	_fog.size = size
	_lines.size = size
	var height := size.y - bottom_pad
	var top := 54.0 if compact and height > 300 else 0.0
	_caption.visible = top > 0
	_caption.size = Vector2(size.x, top)
	_caption.queue_redraw()
	var field_h := height - top
	var width := minf(size.x,field_h*1.12)
	var shade: ShaderMaterial = _body_sprite.material
	shade.set_shader_parameter("feather", width < size.x-1)
	fig_rect = Rect2((size.x-width)/2,top,width,field_h)
	_body_sprite.position = fig_rect.position
	_body_sprite.size = fig_rect.size
	_anchor_px[-1] = fig_rect.get_center()
	# Order targets by the original rig, even on mixed-family encounters.
	var source_rect := U.cover_rect(_body_sprite.texture.get_size(),fig_rect)
	var rig: Dictionary = D.rig.bodies[b.body.fam]
	# Points placed by hand on the square combat painting win over the measured body rig.
	var painted: Dictionary = D.rig.get("combat",{}).get(b.body.fam,{})
	var used := {}
	for i in _sprites:
		var part: Dictionary = b.parts[i]
		var spec: Dictionary = D.rig.parts[part.fam+"_"+part.id]
		var at: Array = painted.get(spec.slot,painted.get("chest",[0.5,0.5])) if not painted.is_empty() else rig.get(spec.slot,rig.chest)
		var px := source_rect.position+Vector2(at[0],at[1])*source_rect.size
		# two parts on one slot (a wolf's nape and throat) stand side by side
		var key := "%d/%d" % [int(px.x/12),int(px.y/12)]
		var n: int = used.get(key,0)
		used[key] = n+1
		px.x += (n+1)/2*(1 if n%2==1 else -1)*width*0.07
		_anchor_px[i] = px.clamp(fig_rect.position+Vector2(12,12),fig_rect.end-Vector2(12,12))
	_layout_plaques(_plaque_w())
	# on an upright phone the lower corners belong to plaques: the haul counter sits just above them
	_trophy_row.position = Vector2(8,size.y-bottom_pad-(36 if _caption.visible else (104 if compact else 52)))
	_refresh_trophies()
	_lines.queue_redraw()

func _draw_heading() -> void:
	var w := size.x
	var title: String = T.nm(D.families[b.body.fam])
	if b.body.fam == "leshy":
		title = "Леший" if M.lang() == "ru" else "Leshy"
	_caption.draw_rect(Rect2(0,0,w,54), Color("301917"))
	U.Trim.rule(_caption,51,9,Color("bd8653"))
	_ink(_caption,title,Vector2(w*0.16,26),w*0.298,22,U.BONE)
	_ink(_caption,("Ход %d" if M.lang()=="ru" else "Turn %d") % b.turn,Vector2(w*0.84,26),w*0.28,19,U.GOLD)

func _position_parts(i: int, center: Vector2) -> void:
	var pair: bool = _sprites[i].size()==2
	for k in _sprites[i].size():
		var sprite: TextureRect = _sprites[i][k]
		if sprite.has_meta("falling"):
			continue
		sprite.size = Vector2(14 if pair else 29,30)
		sprite.pivot_offset = sprite.size/2
		sprite.position = center-sprite.pivot_offset
		if pair:
			sprite.position.x += -6 if k==0 else 6
		sprite.set_meta("home",sprite.position)


func _plaque_w() -> float:
	# On a phone held upright the beast fills most of the width: slim plaques leave its claws and face uncovered.
	if compact:
		return clampf(size.x * 0.25, 119.0, 140.0)
	return clampf(size.x * 0.34, 128.0, 172.0)



const ROW_H := 54.0

## Upright phone: up to four plaques in a row over the beast, the lowest parts beside the body label.
func _layout_rows() -> void:
	var order: Array = b.alive_parts()
	var row_h := 48.0 if order.size() >= 4 else ROW_H
	var bottom := size.y - bottom_pad - (row_h + 6.0)
	var bp: Control = _plaques[-1]
	bp.size = Vector2(minf(size.x * 0.4, 210), row_h)
	bp.position = Vector2((size.x - bp.size.x) / 2, bottom)
	order.sort_custom(func(i,j): return _anchor_px[i].y > _anchor_px[j].y)
	var low_n := 0 if order.size() <= 3 else mini(2, order.size() - 3)
	var low: Array = order.slice(0, low_n)
	var high: Array = order.slice(low_n)
	low.sort_custom(func(i,j): return _anchor_px[i].x < _anchor_px[j].x)
	high.sort_custom(func(i,j): return _anchor_px[i].x < _anchor_px[j].x)
	var gap := 6.0
	var span := (size.x - gap * (high.size() + 1)) / maxf(1, high.size())
	span = minf(span, 190.0)
	var x0 := (size.x - span * high.size() - gap * (high.size() - 1)) / 2
	for j in high.size():
		var i: int = high[j]
		var pl: Control = _plaques[i]
		pl.size = Vector2(span, row_h)
		pl.position = Vector2(x0 + j * (span + gap), 3)
		pl.set_meta("side", 0 if pl.position.x + span / 2 < size.x / 2 else 1)
		var point: Control = _points[i]
		point.position = Vector2(pl.position.x + span / 2, pl.position.y + row_h + 7) - point.size / 2
		_position_parts(i, point.position + point.size / 2)
		pl.queue_redraw()
	var flank := (size.x - bp.size.x) / 2 - gap * 2
	for j in low.size():
		var i: int = low[j]
		var pl: Control = _plaques[i]
		var left: bool = (low.size() == 2 and j == 0) or (low.size() == 1 and _anchor_px[i].x < size.x / 2)
		pl.size = Vector2(flank, row_h)
		pl.position = Vector2(gap if left else size.x - flank - gap, bottom)
		pl.set_meta("side", 0 if left else 1)
		var point: Control = _points[i]
		point.position = Vector2(pl.position.x + flank / 2, bottom - 9) - point.size / 2
		_position_parts(i, point.position + point.size / 2)
		pl.queue_redraw()
	for i in _spots:
		if _anchor_px.has(i):
			_spots[i].position = _anchor_px[i]-_spots[i].size/2
	bp.queue_redraw()
	_mounts.queue_redraw()

func _layout_plaques(pw: float) -> void:
	if compact and not _caption.visible:
		_layout_rows()
		return
	var bottom := size.y - bottom_pad - (40 if compact else 60)
	var bp: Control = _plaques[-1]
	bp.size = Vector2(minf(size.x * (0.34 if compact else 0.51), 246), 54)
	bp.position = Vector2((size.x - bp.size.x) / 2, 0 if compact else bottom)
	var order: Array = b.alive_parts()
	order.sort_custom(func(i,j): return _anchor_px[i].y < _anchor_px[j].y)
	var sides := [[], []]
	for i in order:
		var side := 0 if _anchor_px[i].x <= size.x / 2 else 1
		if sides[side].size() > sides[1-side].size():
			side = 1-side
		sides[side].append(i)
	for side in 2:
		var slots: Array = sides[side]
		var top := 61.0 if compact else 4.0
		var step := minf(62 if compact else 72, (bottom-top)/maxf(1,slots.size()))
		var edge := maxf(7, (size.x - pw * 2 - fig_rect.size.x) * 0.5)
		for j in slots.size():
			var i: int = slots[j]
			var pl: Control = _plaques[i]
			var point: Control = _points[i]
			var span := pw
			pl.size = Vector2(span, minf(step-3,56 if compact else 66))
			var y := lerpf(top,bottom-pl.size.y-4,float(j)/maxi(1,slots.size()-1))
			if compact and slots.size()==1:
				y = clampf(_anchor_px[i].y-pl.size.y/2,top,bottom-pl.size.y-4)
			pl.position = Vector2(edge if side == 0 else size.x - span - edge, y)
			pl.set_meta("side", side)
			var near_x := pl.position.x + (span if side == 0 else 0.0)
			var pin_x := near_x+(15 if side==0 else -15)
			point.position = Vector2(pin_x, y + pl.size.y/2) - point.size/2
			_position_parts(i,point.position+point.size/2)
			pl.queue_redraw()
	for i in _spots:
		if _anchor_px.has(i):
			_spots[i].position = _anchor_px[i]-_spots[i].size/2
	bp.queue_redraw()
	_mounts.queue_redraw()

func _target(t: int) -> Control:
	var pl := Control.new()
	pl.mouse_filter = Control.MOUSE_FILTER_STOP
	pl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hold := Timer.new()
	hold.one_shot = true
	hold.wait_time = 0.45
	pl.add_child(hold)
	hold.timeout.connect(func():
		if pl.is_visible_in_tree():
			target_inspected.emit(t))
	pl.gui_input.connect(func(e):
		if e is InputEventMouseMotion and not Rect2(Vector2.ZERO,pl.size).grow(4).has_point(e.position):
			hold.stop()
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				hold.start()
			elif not hold.is_stopped():
				hold.stop()
				if Rect2(Vector2.ZERO,pl.size).has_point(e.position):
					target_chosen.emit(t))
	pl.set_drag_forwarding(Callable(), func(_p, d): return d is Dictionary and d.has("card"), func(_p, d): card_dropped.emit(d, t))
	add_child(pl)
	return pl

func _make_plaque(t: int) -> Control:
	var pl := _target(t)
	pl.draw.connect(_paint_mark.bind(pl,t))
	if t >= 0:
		var point := _target(t)
		point.size = Vector2(42,42)
		_points[t] = point
		var spot := _target(t)
		spot.size = Vector2(46,46)
		_spots[t] = spot
	return pl

func _ink(pl: Control, copy: String, center: Vector2, width: float, fs: int, color: Color) -> void:
	var font := U.font("title")
	while fs > 12 and font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > width:
		fs -= 1
	var at := center + Vector2(-width/2, (font.get_ascent(fs) - font.get_descent(fs))/2)
	pl.draw_string_outline(font, at, copy, HORIZONTAL_ALIGNMENT_CENTER, width, fs, 4, Color("120e0bef"))
	pl.draw_string(font, at, copy, HORIZONTAL_ALIGNMENT_CENTER, width, fs, color)

# Short forms appear only when the full part name would be clipped on a seal.
const SHORT_MARKS := {
	"Нарост из ракушек":"Ракушки", "Лёгкие, полные воды":"Лёгкие", "Waterlogged Lungs":"Lungs",
	"Когтистая кисть":"Кисть", "Nest in the Boughs":"Nest", "Борода из лишайника":"Борода",
	"Могильный колокольчик":"Колокольчик", "Длинные пальцы":"Пальцы", "Вывернутые суставы":"Суставы",
	"Обгорелые крылья":"Крылья", "Венок кувшинок":"Венок", "Костяной гребень":"Гребень",
	"Спинной плавник":"Плавник", "Мельничный пятак":"Пятак", "Кувшин с омутом":"Кувшин",
	"Торфяной панцирь":"Панцирь", "Блуждающий огонь":"Огонёк", "Соломенная кукла":"Кукла",
	"Шишка с хвоей":"Шишка", "Снежная звезда":"Звезда", "Мёрзлый замок":"Замок",
	"Войлочный колпак":"Колпак", "Камень из печи":"Камень", "Узел полотенца":"Полотенце",
	"Солнечный лик":"Лик", "Полотняная фата":"Фата", "Последний сноп":"Сноп",
	"Ночной мотылёк":"Мотылёк", "Фарфоровая маска":"Маска", "Ущербный месяц":"Месяц",
	"Дверное кольцо":"Кольцо", "Долговая книга":"Книга"
}

static func mark_name(full_name: String, width: float) -> String:
	if SHORT_MARKS.has(full_name) and U.font("title").get_string_size(full_name,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x > width:
		return SHORT_MARKS[full_name]
	return full_name

func _paint_mark(pl: Control, t: int) -> void:
	var body := t == -1
	var part: Dictionary = b.body if body else b.parts[t]
	var hidden: bool = not body and part.silhouette
	var acting: bool = b.cyc == t and b.result == ""
	var valid := t in _valid
	var tint := Color("ff9c77") if acting else (U.GOLD if valid else U.BONE)
	var mid := pl.size / 2
	var title := T.t("body") if body else (T.t("silhouette") if hidden else D.part_name(part, M.lang()))
	if body and part.has("rival"):
		title = T.nm(D.rivals[part.rival])
	if hidden:
		title = ("Тень %d" if M.lang()=="ru" else "Shadow %d") % [t+1]
		if not acting and not valid:
			tint = Color("bcb3a6")
	var rising: bool = not hidden and not body and part.fx.get("water",0) > 0
	var health := str(maxi(0,part.hp))
	if body:
		health += "/" + str(part.max)
	if _preview.has(t):
		var damage: String = _preview[t]
		health += " → " + ("?" if damage == "?" else str(maxi(0,part.hp - int(damage))))
	var bg := Color("962c1bf8") if acting else (Color("215875ee") if rising else Color("321b16f5"))
	var mutated: bool = not hidden and part.has("mutation") and not part.regrown
	if mutated and not acting:
		bg = Color("175849ee")
	if part.has("relic") and not acting:
		bg = Color("80521cf2")
	if part.has("signature") and not acting:
		bg = Color("65452cf2")
	var cursed: bool = b.omen_live() and t == b.omen_target()
	if cursed:
		bg = Color("a22243fa") if b.turn == b.DEADLINE else Color("632448fa")
	U.Trim.shield(pl,bg,acting or valid,body)
	if cursed:
		var seal := Vector2(10 if pl.get_meta("side",0) == 0 else pl.size.x-10,mid.y-16)
		pl.draw_circle(seal,14,Color("300d1c"))
		pl.draw_arc(seal,13,0,TAU,32,Color("ffb38b"),2,true)
		_ink(pl,str(b.DEADLINE-b.turn+1),seal,22,18,Color("ffdac2"))
	elif part.has("relic") or mutated:
		var badge := Vector2(pl.size.x-9 if pl.get_meta("side",0) == 0 else 9,mid.y-16)
		pl.draw_circle(badge,11,Color("3c2710"))
		var glyph := "brand_own"
		if mutated:
			glyph = "guard" if part.mutation == "bark" else "herbs"
		pl.draw_texture_rect(U.icon(glyph), Rect2(badge-Vector2(9,9),Vector2(18,18)),false,Color("ffdb88"))
	var width := pl.size.x - 20
	_ink(pl,mark_name(title,width-4),mid + Vector2(0,-10),width-4,18,tint)
	var icon := "eye" if hidden or (body and not reveal_weakness and not M.knows_weak(b.body.fam)) else str(part.weak)
	if b.cover_of(t) >= 0:
		icon = "guard"
	var font := U.font("title")
	var offset: float = font.get_string_size(health,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x/2
	var reaction: String = _reactions.get(t,"")
	var show_icon := not _preview.has(t) or (body and reaction.is_empty())
	if show_icon:
		pl.draw_texture_rect(U.icon(icon), Rect2(mid + Vector2(-offset-16,-2),Vector2(19,19)),false)
	var shift := 12 if show_icon else (0 if reaction.is_empty() else -13)
	_ink(pl,health,mid + Vector2(shift,7),width-18,17,U.GOLD if valid else U.BONE)
	if not reaction.is_empty():
		var good := reaction == "weak"
		var pos := mid + Vector2(minf(offset+9,mid.x-17),6)
		pl.draw_circle(pos,10.5,Color("30543a") if good else Color("8c291d"))
		_ink(pl,"+%d" % (b.WEAK + b.chv("weak_plus")) if good else "!",pos,22,14,U.BONE)
	var after := -1.0
	if _preview.has(t) and _preview[t] != "?":
		after = maxf(0,part.hp-int(_preview[t]))/maxf(1,part.max)
	U.Trim.life(pl,Vector2(17,pl.size.y-6),pl.size.x-34,float(part.hp)/maxf(1,part.max),after,valid)
	if acting:
		var at := Vector2(10 if pl.get_meta("side",0) == 0 else pl.size.x - 10, mid.y+6)
		pl.draw_circle(at,10,Color("761d11"))
		pl.draw_texture_rect(U.icon("blow"),Rect2(at-Vector2(10,10),Vector2(20,20)),false,Color(2,2,2))

func refresh() -> void:
	if b == null:
		return
	_caption.queue_redraw()
	for t in _plaques:
		_refresh_plaque(t)
	for i in _sprites:
		var p: Dictionary = b.parts[i]
		for r in _sprites[i]:
			if p.cut:
				if not r.has_meta("falling"):
					r.visible = false
			else:
				r.visible = true
				r.modulate = Color(0.24, 0.29, 0.32, 0.87) if p.silhouette else Color.WHITE
	_refresh_trophies()
	if fig_rect.size.x > 0:
		_layout_plaques(_plaque_w())
	_lines.queue_redraw()

func _refresh_plaque(t: int) -> void:
	var pl: Control = _plaques[t]
	pl.visible = (b.result == "" or b.body.hp <= 0) if t == -1 else not b.parts[t].cut
	if t >= 0:
		_points[t].visible = pl.visible
		_spots[t].visible = pl.visible and not b.parts[t].silhouette
	pl.modulate = Color.WHITE if _valid.is_empty() or t in _valid else Color(0.68,0.68,0.68)
	pl.queue_redraw()

func _refresh_trophies() -> void:
	if not _plaques.has(-1):
		return
	for c in _trophy_row.get_children():
		_trophy_row.remove_child(c)
		c.queue_free()
	_trophy_row.add_theme_constant_override("separation",3)
	if b.chv("contract") > 0:
		var count := U.title("%d/%d" % [b.trophies.size(),b.parts.size()],17,U.GOLD if b.full_haul() else U.BONE)
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count.mouse_filter = MOUSE_FILTER_IGNORE
		_trophy_row.add_child(U.icon_rect("brand_own",22))
		_trophy_row.add_child(count)
	# Leave the body label clear even when a five-part boss fills the row.
	var spare: float = (size.x * 0.3 if compact else _plaques[-1].position.x) - 12.0 - _trophy_row.get_combined_minimum_size().x
	var slots := maxi(0,int(spare / (21 if compact else 35)))
	for tr in b.trophies.slice(maxi(0,b.trophies.size()-slots)):
		var key: String = tr[0] + "_" + tr[1]
		var path := "res://art/parts/%s.png" % key
		if not ResourceLoader.exists(path):
			path = "res://art/parts/%s_l.png" % key
		var r := U.image(path,Vector2(18,30) if compact else Vector2(32,34))
		_trophy_row.add_child(r)
	_trophy_row.reset_size()

func set_valid(targets: Array, preview := {}, reactions := {}) -> void:
	_reactions = reactions
	_preview = preview
	_valid = targets
	_mounts.queue_redraw()
	for t in _plaques:
		_refresh_plaque(t)

## The cut: the part comes off, falls and goes to the row of trophies.
func animate_cut(i: int) -> void:
	if not _sprites.has(i):
		refresh()
		return
	for r in _sprites[i]:
		r.set_meta("falling", true)
		r.visible = true
		r.modulate = Color(1, 1, 1)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(r, "position:y", r.position.y + size.y * 0.25, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(r, "rotation", randf_range(-0.6, 0.6), 0.7)
		tw.tween_property(r, "modulate:a", 0.0, 0.7).set_delay(0.25)
		tw.chain().tween_callback(func():
			r.remove_meta("falling")
			r.visible = false
			r.position = r.get_meta("home", r.position)
			r.rotation = 0.0
			r.modulate.a = 1.0)
	refresh()

## A blow lands: the struck layer reddens and one number rises from it. Blows on the same target close together
## add up into that number ("−18"), so a combo reads as one large figure rather than a heap of small ones.
func flash(t: int, dmg: int, kind := "hit") -> void:
	var target: Control = _body_sprite if t == -1 else null
	if t >= 0 and _sprites.has(t):
		target = _sprites[t][0]
	if target:
		var tw := create_tween()
		target.modulate = Color(1.0, 0.55, 0.5)
		tw.tween_property(target, "modulate", Color(1, 1, 1) if t == -1 or not b.parts[t].silhouette else Color(0.24, 0.29, 0.32, 0.87), 0.35)
	if dmg <= 0 or not _anchor_px.has(t):
		return
	var key := "%d/%s" % [t, kind]
	var now := Time.get_ticks_msec()
	var old: Dictionary = _nums.get(key, {})
	var total := dmg
	if not old.is_empty() and is_instance_valid(old.label) and now - int(old.at) < 1400:
		total += int(old.total)
		(old.tween as Tween).kill()
		old.label.queue_free()
	var bleed := kind == "bleed"
	var l := U.label("−%d" % total, 40 if not bleed else 28, Color(1.0, 0.90, 0.80) if not bleed else Color(0.95, 0.55, 0.48), HORIZONTAL_ALIGNMENT_CENTER, false)
	l.add_theme_font_override("font", U.font("title"))
	l.add_theme_color_override("font_outline_color", Color(0.25, 0.04, 0.03) if not bleed else Color(0.08, 0.02, 0.02))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 5
	add_child(l)
	l.reset_size()
	# the body's number stands beside the figure, a part's over its own layer; bleeding sits under the body's
	# a part's number rises from its place on the body, the body's from the middle of the figure
	var at: Vector2 = _points[t].position+_points[t].size/2 if t >= 0 else fig_rect.get_center()
	if t >= 0 and not b.parts[t].silhouette and _anchor_px.has(t):
		at = _anchor_px[t] + Vector2(0, -22)
	if t == -1:
		at = Vector2(fig_rect.get_center().x, fig_rect.position.y + fig_rect.size.y * (0.84 if bleed else 0.72))
	l.position = at - Vector2(l.size.x * 0.5, l.size.y * 0.5)
	l.position.x = clampf(l.position.x, 4, size.x - l.size.x - 4)
	# it rises 36 px as it fades: start low enough to stay on the screen (seals of the top row sit near the edge)
	l.position.y = maxf(l.position.y, 42)
	# numbers still rising elsewhere push this one aside, so two blows never print over each other
	for other_key in _nums:
		var other: Dictionary = _nums[other_key]
		if other_key == key or not is_instance_valid(other.label) or now - int(other.at) > 1400:
			continue
		var them: Rect2 = Rect2(other.label.position, other.label.size).grow(4)
		if Rect2(l.position, l.size).intersects(them):
			l.position.x = clampf(them.end.x + 2 if at.x >= them.get_center().x else them.position.x - l.size.x - 2, 4, size.x - l.size.x - 4)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(1.35, 1.35)
	var tw2 := create_tween()
	tw2.tween_property(l, "scale", Vector2(1, 1), 0.15)
	tw2.tween_interval(0.5)
	tw2.set_parallel(true)
	tw2.tween_property(l, "position:y", l.position.y - 36, 0.6)
	tw2.tween_property(l, "modulate:a", 0.0, 0.6)
	tw2.chain().tween_callback(l.queue_free)
	_nums[key] = {"label": l, "total": total, "at": now, "tween": tw2}

func _process(delta: float) -> void:
	_wobble += delta
	# silhouettes are a shape that will not keep still
	for i in _sprites:
		if b.parts[i].silhouette and not b.parts[i].cut:
			for r in _sprites[i]:
				if r.has_meta("home"):
					r.position = r.get_meta("home") + Vector2(sin(_wobble * 2.3 + i) * 2.5, cos(_wobble * 1.7 + i) * 1.5)

	_lines.queue_redraw()

func _draw_lines() -> void:
	for i in _points:
		var point: Control = _points[i]
		if not point.visible:
			continue
		var at := point.position + point.size/2
		var acting: bool = b.cyc == i
		var c := Color("ff6641") if acting else (Color("ffcf68") if i in _valid else Color("ecd9b1"))
		# a thin ink thread from the seal to the place on the body; the spot there can be tapped too
		if _anchor_px.has(i) and not b.parts[i].silhouette:
			var spot: Vector2 = _anchor_px[i]
			var dir := (spot - at)
			if dir.length() > 30:
				var from := at + dir.normalized()*19
				var to := spot - dir.normalized()*7
				_lines.draw_line(from, to, Color(0.08,0.05,0.03,0.55), 3.4, true)
				_lines.draw_line(from, to, Color(c, 0.75 if acting or i in _valid else 0.45), 1.4, true)
			_lines.draw_circle(spot, 6.5, Color(0.08,0.05,0.03,0.7), true, -1, true)
			_lines.draw_circle(spot, 4.5, Color(c, 0.95), true, -1, true)
			if acting or i in _valid:
				var ph := fmod(_wobble*0.9+0.5,1.0)
				_lines.draw_arc(spot, 8 + 8*ph, 0, TAU, 28, Color(c,1-ph), 2.0, true)
		_lines.draw_arc(at, 17, 0, TAU, 36, c, 1.6, true)
		if b.parts[i].silhouette:
			_ink(_lines,"?",at,22,21,c)
		if acting or i in _valid:
			var phase := fmod(_wobble*0.9,1.0)
			_lines.draw_arc(at, 19 + 9*phase, 0, TAU, 36, Color(c,1-phase), 2.4, true)
