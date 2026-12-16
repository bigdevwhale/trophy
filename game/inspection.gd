extends Control
## A single field guide leaf. Only the paper between the painted top and foot stretches.
const T = preload("res://game/texts.gd")
const D = preload("res://game/data.gd")
const U = preload("res://game/ui.gd")
const Glossary = preload("res://game/glossary.gd")
const M = preload("res://game/meta.gd")
const LEAF = preload("res://art/ui/bestiary_leaf.png")
const GOLD := Color("f6ce86")
const CREAM := Color("fff1d2")
const RED := Color("802b1a")
const GREEN := Color("1e4c40")

var data: Dictionary
var _head: float
var _text := []
var _rows := []
var _bar := Rect2()
var _portrait := Vector2.ZERO
var _radius := 0.0
var _reveal := 1.0
var _opening: Tween

static func card_page(card, bonus: int, context := {}) -> Dictionary:
	var d := D.card(card.id)
	var ru := M.lang()=="ru"
	var rows := []
	for effect in T.Effects.describe(d,context):
		var beneficial: bool = effect.icon in ["@shield","@herbs","@prayer","satchel","@feather","@candle"]
		if rows.is_empty() and d.has("dmg") and not d.has("prayer") and d.get("hits",1)==1 and d.get("target","")!="all":
			effect.label = ("Базовый урон · %d" if ru else "Base damage · %d") % T.Effects.damage(d)
		rows.append(row("@claw" if effect.icon in D.MATS else effect.icon,effect.label,effect.body,GREEN if beneficial else RED))
	var material := T.Effects.material_for(d,context)
	if material != "":
		var blocked: bool = material == "fire" and context.get("no_fire",0) != 0
		var title := ("Материал · " if ru else "Material · ") + T.mat(material)
		var detail := T.material_help(material,bonus,blocked)
		rows.append(row(material,title,detail,GREEN))
	var cost := ("Цена · %d" if ru else "Cost · %d") % card.cost
	if d.has("unplayable"):
		cost = "Проклятие" if ru else "Curse"
	elif context.get("belt",false) or d.get("pool","")=="belt":
		cost = "Пояс · бесплатно" if ru else "Belt · free"
	return {"title":T.card_name(card.id),"art":[card.engraving],"kicker":cost,"subtitle":T.Effects.scope(d),"rows":rows,"card":true}

static func part_art(family: String, part: String) -> Array:
	var base := "res://art/parts/%s_%s" % [family,part]
	if ResourceLoader.exists(base+".png"):
		return [U.tex(base+".png")]
	return [U.tex(base+"_l.png"),U.tex(base+"_r.png")]

static func row(icon: String, label: String, body: String, color := RED) -> Dictionary:
	return {"icon":icon, "label":label, "body":body, "color":color}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func setup(page: Dictionary) -> void:
	data = page
	# Honour sprite coverage when drawing a trophy on the leaf.
	var images: Array = page.get("art", [])
	var path: String = images[0].resource_path if not images.is_empty() and images[0] else ""
	material = U.part_material() if U.uses_sheet(path) else null
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if page.get("card",false) or path.begins_with("res://art/combat/") else TEXTURE_FILTER_PARENT_NODE
	_bar = Rect2()
	_reveal = 0.0
	if _opening:
		_opening.kill()
	_opening = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_opening.tween_method(func(t: float):
		_reveal = t
		queue_redraw(),0.0,1.0,0.26)

func fit(area: Vector2) -> void:
	var w := minf(area.x-24,510)
	for fs in range(20,12,-1):
		_layout(w,fs)
		if size.y <= area.y-24:
			break
	pivot_offset = size/2
	for node in get_children():
		if node is Glossary.Glyph:
			node.free()
	for item in _text:
		var paragraph: TextParagraph = item[0]
		if not paragraph.has_meta("terms"):
			continue
		var keys: Array = paragraph.get_meta("terms")
		for i in paragraph.get_line_count():
			for index in paragraph.get_line_objects(i):
				var bounds := paragraph.get_line_object_rect(i,index)
				var icon := Glossary.glyph(self,keys[index])
				icon.size = bounds.size
				icon.position = (item[1]+bounds.position).round()
	queue_redraw()

func _paragraph(copy: String, font: String, fs: int, width: float, center := false) -> TextParagraph:
	var p := TextParagraph.new()
	p.width = width
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	if center:
		p.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var face := U.font(font)
	var spans := Glossary.matches(copy) if not center and fs <= 20 else []
	if spans.is_empty() or (font=="title" and spans.size()==1 and spans[0][1]-spans[0][0]==copy.length()):
		p.add_string(copy,face,fs)
		return p
	var cursor := 0
	var keys := []
	for span in spans:
		var before := copy.substr(cursor,span[0]-cursor)
		if span[3] and before.ends_with(" ") and before.left(-1).right(1).is_valid_int():
			before = before.left(-1)+"\u00a0"
		if before != "":
			p.add_string(before,face,fs)
		p.add_object(keys.size(),Vector2.ONE*(fs+2),INLINE_ALIGNMENT_CENTER)
		keys.append(span[2])
		if span[3]:
			cursor = span[1]
		else:
			p.add_string("\u00a0",face,fs)
			cursor = span[0]
	if cursor < copy.length():
		p.add_string(copy.substr(cursor),face,fs)
	p.set_meta("terms",keys)
	return p

func _put(p: TextParagraph, x: float, y: float, ink: Color, shadow := false) -> float:
	_text.append([p,Vector2(roundf(x),roundf(y)),ink,shadow])
	return ceilf(p.get_size().y)

func _layout(w: float, fs: int) -> void:
	_text.clear()
	_rows.clear()
	_bar = Rect2()
	_head = clampf(w*0.425,154,184) - (20-fs)*4
	var edge := w * 0.078
	var left := w*0.405
	var space := w-edge-left
	var kicker := _paragraph(data.get("kicker","").to_upper(),"title",maxi(fs-5,13),space)
	var title := _paragraph(data.title,"title",fs+11,space)
	var subtitle := _paragraph(data.get("subtitle",""),"title",fs-1,space)
	var meter := data.has("hp")
	var h := kicker.get_size().y + title.get_size().y + subtitle.get_size().y + (16 if meter else 3)
	_head = maxf(_head,h+49)
	_radius = minf(_head*0.346,w*0.149)
	_portrait = Vector2(w*0.216,_head*0.465)
	var y := (_head*0.92-h)/2
	y += _put(kicker,left,y,GOLD,true)
	y += _put(title,left,y,CREAM,true)
	if meter:
		_bar = Rect2(left,y+4,space,7)
		y += 15
	_put(subtitle,left,y,CREAM,true)
	var gap := maxf(5,fs-9)
	var indent := 2.45 * fs
	var line_width := w-2*edge-indent
	y = _head+gap
	for r in data.rows:
		var start := y
		var text_height := 0.0
		var label: TextParagraph
		if not r.label.is_empty():
			label = _paragraph(r.label,"title",fs,line_width)
			text_height = label.get_size().y
		var body := _paragraph(r.body,"hand",fs,line_width)
		if not r.body.is_empty():
			text_height += body.get_size().y
		var row_h := maxf(text_height,fs*2.15)
		y += (row_h-text_height)*0.5
		if label:
			y += _put(label,edge+indent,y,r.color)
		if not r.body.is_empty():
			_put(body,edge+indent,y,U.INK)
		_rows.append([r.icon,Vector2(edge+fs*0.86,start+row_h/2),fs*1.72,start-gap])
		y = start+row_h+gap*2
	var footer := data.get("footer","Закрыть" if M.lang()=="ru" else "Close") as String
	_put(_paragraph("‹   "+footer+"   ›","title",maxi(16,fs-2),w,true),0,y+1,RED)
	size = Vector2(w,ceilf(y+fs+36))

func _picture(texture: Texture2D, center: Vector2, edge: float, tint := Color.WHITE, angle := 0.0) -> void:
	if not texture:
		return
	var scaled := texture.get_size()*edge/maxf(texture.get_width(),texture.get_height())
	draw_set_transform(center,angle)
	var dst := Rect2(-scaled/2,scaled)
	draw_texture_rect(texture,Rect2(dst.position+Vector2(1,2),scaled),false,Color("1d100a55"))
	draw_texture_rect(texture,dst,false,tint)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if data.is_empty() or size.y <= 0:
		return
	var src := LEAF.get_size()
	var foot := 58.0
	draw_texture_rect_region(LEAF,Rect2(0,0,size.x,_head),Rect2(0,0,src.x,src.y*0.35))
	draw_texture_rect_region(LEAF,Rect2(0,_head,size.x,size.y-_head-foot),Rect2(0,src.y*0.35,src.x,src.y*0.52))
	draw_texture_rect_region(LEAF,Rect2(0,size.y-foot,size.x,foot),Rect2(0,src.y*0.87,src.x,src.y*0.13))
	var c := _portrait
	var rad := _radius
	var brass := Color("c49450")
	draw_circle(c,rad,Color("152523d9"))
	var art: Array = data.art
	var scale_in := 0.84+0.16*_reveal
	if art.size()==2:
		for i in 2:
			var side := i*2-1
			_picture(art[i],c+Vector2(side*rad*0.34,0),rad*1.73*scale_in,Color(1.38,1.32,1.25),side*0.35)
	elif not art.is_empty() and art[0]:
		if data.get("card",false) or art[0].resource_path.begins_with("res://art/combat/"):
			U.draw_medallion(self,art[0],c,rad*scale_in)
		else:
			_picture(art[0],c,rad*1.66*scale_in,Color(1.3,1.26,1.18))
	draw_arc(c,rad,0,TAU,80,brass,1.4,true)
	draw_arc(c,rad+4,0,TAU,80,Color("d4ad6b99"),0.8,true)
	for j in 24:
		var dir := Vector2.UP.rotated(TAU*j/24)
		draw_line(c+dir*(rad+1),c+dir*(rad+(8 if j%6==0 else 4)),brass,1.3,true)
		if j%6 == 0:
			draw_circle(c+dir*(rad+7),2,GOLD)
	if _bar.size.x > 0:
		draw_rect(_bar.grow(1),Color("a98b56"))
		draw_rect(_bar,Color("210f0e"))
		var fill := _bar
		fill.size.x *= clampf(float(data.hp)/maxf(1,data.maximum),0,1)*_reveal
		draw_rect(fill,Color("c44931"))
		draw_line(fill.position,fill.position+Vector2(fill.size.x,0),Color("f9a16d"),1)
	for i in _rows.size():
		var r: Array = _rows[i]
		var point: Vector2 = r[1]
		if i > 0:
			draw_line(Vector2(point.x-r[2]*0.4,r[3]),Vector2(size.x*0.915,r[3]),Color("90653a75"),1,true)
		var symbol: String = r[0]
		if data.get("card",false) and symbol in D.MATS:
			symbol = "@" + symbol
		_picture(U.icon(symbol),point,r[2])
	for t in _text:
		if t[3]:
			t[0].draw_outline(get_canvas_item(),t[1],4,Color("09100cf1"))
		t[0].draw(get_canvas_item(),t[1],t[2])

