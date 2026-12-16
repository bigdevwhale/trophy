extends SceneTree
## godot --headless --path . -s tools/launcher.gd
## Keep the app artwork separate from the hunter's in-game jaw crest.
const OUT := "res://art/launcher/"
const SIDE := 432

func _initialize() -> void:
	var source := Image.load_from_file("res://tools/launcher-raven.png")
	if source == null or source.detect_alpha() == Image.ALPHA_NONE:
		push_error("Expected a transparent raven")
		quit(1)
		return
	source.convert(Image.FORMAT_RGBA8)
	source = source.get_region(source.get_used_rect())
	source.fix_alpha_edges()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# Keep the beak and feather tips inside Android's 66 dp safe circle.
	var fg := layer(source,SIDE,250)
	var bg := backing(SIDE,144.0,false)
	var mono := fg.duplicate() as Image
	var radius := 0.0
	for y in SIDE:
		for x in SIDE:
			var p := fg.get_pixel(x,y)
			if p.a > 0.1:
				radius = maxf(radius,Vector2(x+0.5,y+0.5).distance_to(Vector2.ONE*216))
			# Themed icons use alpha only. Cut out the eye and the ribbon.
			var accent := maxf(p.get_luminance(), p.r - p.g)
			mono.set_pixel(x,y,Color(1,1,1,p.a*(1.0-smoothstep(0.29,0.48,accent))))
	print("Adaptive artwork radius ",radius," px, maximum 132 px")
	if radius > 132.0:
		quit(1)
		return
	var main := backing(512,256.0,true)
	var art := layer(source,512,452)
	main.blend_rect(art,Rect2i(Vector2i.ZERO,art.get_size()),Vector2i.ZERO)
	var images := {"trophy":main,"foreground":fg,"background":bg,"monochrome":mono}
	for key in images:
		if images[key].save_png(OUT + key + ".png") != OK:
			quit(1)
			return
	quit(0)

func layer(source: Image, size: int, extent: int) -> Image:
	var target := Image.create_empty(size,size,false,Image.FORMAT_RGBA8)
	var mark := source.duplicate() as Image
	var scaled := Vector2(source.get_size()) * (float(extent)/maxi(source.get_width(),source.get_height()))
	mark.resize(roundi(scaled.x),roundi(scaled.y),Image.INTERPOLATE_LANCZOS)
	target.blit_rect(mark,Rect2i(Vector2i.ZERO,mark.get_size()),(target.get_size()-mark.get_size())/2)
	return target

func backing(size: int, radius: float, rounded: bool) -> Image:
	var bg := Image.create_empty(size,size,false,Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var pos := Vector2(x+0.5,y+0.5)-Vector2.ONE*size*0.5
			var d := (pos/radius+Vector2(0,0.18)).length()
			var color := Color("f7dfb3").lerp(Color("dfa761"),smoothstep(0.20,1.25,d))
			if rounded:
				var corner := (pos.abs()-Vector2.ONE*size*0.30).max(Vector2.ZERO)
				color.a = clampf(size*0.20-corner.length()+0.5,0,1)
			bg.set_pixel(x,y,color)
	return bg
