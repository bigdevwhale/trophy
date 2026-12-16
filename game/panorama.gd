extends Control
## An illustrated chapter heading or a single, full-width choice.
const U = preload("res://game/ui.gd")
const LIGHT := {
	"road": Vector3(1.33,1.05,0.79), "ferry":Vector3(0.93,0.99,1.03),
	"frost":Vector3(0.69,1.14,1.57), "knell":Vector3(1.36,0.82,0.66),
	"hunger":Vector3(0.94,0.81,0.69)
}
var motif := ""
var accent := U.GOLD
var action: Button
var captioned := false

func setup(scene: String, height: float, title := "", kicker := "", cb := Callable(), theme_id := "", focus := Vector2(0.5,0.5)) -> Control:
	motif = theme_id
	captioned = not title.is_empty()
	custom_minimum_size.y = height
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if motif in ["knell","hunger","frost"]:
		accent = Color("ffc19c")
	elif motif == "ferry":
		accent = Color("bdded9")
	var path := "res://art/bg/"+("sc_river_ferry" if motif=="ferry" else scene)
	var pic := U.image(path+(".jpg" if ResourceLoader.exists(path+".jpg") else ".png"),Vector2.ZERO)
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/panorama.gdshader")
	mat.set_shader_parameter("focus",Vector2(0.5,0.45) if motif=="ferry" else focus)
	mat.set_shader_parameter("light",LIGHT.get(motif,Vector3.ONE))
	mat.set_shader_parameter("shade",0.66 if motif=="ferry" or scene=="sc_testimony" else (0.85 if captioned else 0.14))
	pic.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.material = mat
	add_child(U.full(pic))
	var ornament := U.full(Control.new())
	ornament.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ornament)
	ornament.draw.connect(_frame.bind(ornament))
	# The shader uses the same uniform cover scale on initial layout and on rotation.
	var fit := func():
		if pic.size.y > 0 and pic.size.x > 0:
			var aspect := pic.size.aspect() / pic.texture.get_size().aspect()
			mat.set_shader_parameter("crop",Vector2(minf(aspect,1),minf(1/aspect,1)))
			ornament.queue_redraw()
	pic.resized.connect(fit)
	fit.call()
	if kicker != "":
		var tag := U.shade()
		tag.add_theme_stylebox_override("panel",U.Binding.new("tag","normal",Vector4(14,4,14,4)))
		tag.add_child(U.title(kicker,16,accent))
		tag.position = Vector2(9,8)
		tag.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(tag)
		tag.reset_size()
	if cb.is_valid():
		action = U.button(title,cb,22)
		action.alignment = HORIZONTAL_ALIGNMENT_LEFT
		action.add_theme_font_override("font",U.font("title"))
		for state in ["normal","hover","pressed","disabled"]:
			var style := StyleBoxEmpty.new()
			style.content_margin_top = height-49
			style.content_margin_left = 20
			style.content_margin_right = 44
			action.add_theme_stylebox_override(state,style)
		add_child(U.full(action))
		action.button_down.connect(func(): pic.modulate = Color(1.4,1.34,1.1))
		action.button_up.connect(func(): pic.modulate = Color.WHITE)
		resized.connect(_fit_title.bind(action,title,66,24))
	elif captioned:
		var heading := U.title(title,25,U.BONE,HORIZONTAL_ALIGNMENT_LEFT)
		heading.set_anchors_preset(PRESET_BOTTOM_WIDE)
		heading.offset_left = 18
		heading.offset_top = -46
		heading.offset_right = -12
		add_child(heading)
		resized.connect(_fit_title.bind(heading,title,33,25))
	return self

func _fit_title(label: Control, text: String, margin: int, maximum: int) -> void:
	var font := label.get_theme_font("font")
	var fs := maximum
	while fs>15 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>size.x-margin:
		fs -= 1
	label.add_theme_font_size_override("font_size",fs)

func _frame(layer: Control) -> void:
	var s := layer.size
	if motif in ["frost","knell"]:
		var moon := Vector2(s.x*0.76,s.y*0.27)
		var r := minf(16,s.y*0.115)
		var sky := Color("e0f6ff") if motif=="frost" else Color("ffc288")
		for i in 12:
			layer.draw_circle(moon,r*(1.1+i*0.19),Color(sky,0.035))
		layer.draw_circle(moon,r,Color(sky,0.87),true,-1,true)
		for i in 26:
			var point := Vector2(fposmod(i*187.4,s.x),fposmod(i*31.7,s.y*0.61))
			layer.draw_circle(point,0.9,Color(sky,0.63))
	var rim := Rect2(Vector2(4,4),s-Vector2(8,8))
	layer.draw_rect(rim,Color(accent,0.69),false,1,true)
	for x in [0,1]:
		for y in [0,1]:
			var d := Vector2(1-2*x,1-2*y)
			var p := Vector2(s.x*x,s.y*y)+d*4
			layer.draw_polyline([p+Vector2(d.x*23,0),p,p+Vector2(0,d.y*20)],accent,2,true)
			layer.draw_colored_polygon([p+d*Vector2(1,7),p+d*Vector2(7,1),p+d*Vector2(5,5)],accent)
	if action:
		var tip := s-Vector2(20,25)
		layer.draw_polyline([tip-Vector2(7,7),tip,tip+Vector2(-7,7)],accent,2.4,true)

