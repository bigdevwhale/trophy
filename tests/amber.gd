extends "res://tests/paths.gd"
## Capture the illustrated screens without touching player saves.
func capture(page: String) -> void:
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var folder := "res://build/amber/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		check(root.get_texture().get_image().save_png(folder + str(root.size.x) + "-" + page + ".png") == OK, page)

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.explain = false
	M.d.prologue = true
	M.d.runs = 4
	M.d.lang = "ru"
	M.d.run = {}
	var ui = preload("res://game/ui.gd")
	for place in D.places.values():
		check_plate(ui,"res://art/bg/"+place.art+".jpg")
	for page in D.story.prologue.road + D.story.lairs.values() + [D.story.death]:
		var path := "res://art/bg/%s" % page[0]
		check_plate(ui,path+(".jpg" if ResourceLoader.exists(path+".jpg") else ".png"))
	check_plate(ui,"res://art/amber/table.png")
	main.title()
	await capture("title")
	main.prologue()
	await capture("opening")
	main.story([D.story.prologue.road[5]],func(): pass)
	await capture("driver")
	main._pro_trail()
	await capture("district")
	main._family_index = 0
	main._show(main._bestiary)
	await capture("unknown")
	for id in main._book_families():
		M.know_weak(id)
		for part in D.families[id].parts:
			M.know_part(id,part)
	main._show(main._family_gallery)
	await capture("families")
	var seen := 0
	for pic in main.screen.find_children("*","TextureRect",true,false):
		if pic.texture and pic.texture.resource_path.begins_with("res://art/combat/"):
			seen += 1
			check(pic.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED,"gallery crop")
	check(seen==main._book_families().size(),"every family uses its battle painting")
	main._family_index = main._book_families().find("leshy")
	main._show(main._bestiary)
	await capture("entry")
	main._enlarge_family("leshy")
	await capture("enlarged")
	main._dismiss_modal()
	main.hub()
	await capture("hub")
	M.d.years = 3
	main._show(main._classes)
	await capture("classes")
	var r := R.new()
	r.start("trap",6)
	r.gold = 80
	r.hp = 26
	r.trophies = [{"fam":"wolf","pid":"jaw","brand":""},{"fam":"drowned","pid":"arms","brand":""}]
	r.order = {}
	main.run = r
	r.step = 6
	r.make_orders()
	check(not r.orders.is_empty(), "orders generated")
	while not r.orders.is_empty() and r.orders.size() < 4:
		r.orders.append(r.orders[0].duplicate(true))
	main._show(main._board)
	await capture("orders")
	var tabs := 0
	for node in main.screen.find_children("*","PanelContainer",true,false):
		if node.accessibility_name != "":
			tabs += 1
			var bounds: Rect2 = node.get_global_rect()
			check(bounds.position.x >= 0 and bounds.end.x <= main.size.x+1,"order tab clipped")
	check(tabs == r.orders.size(),"all order tabs")
	for step in [4,10,18]:
		r.step = step
		main._show(main._village)
		await capture(r.region())
		check_village()
	var m := {"body":D.make_body("leshy","old"),"parts":[]}
	for id in ["horns","nest","bark","roots"]:
		m.parts.append(D.make_part("leshy",id))
	var deck := ["sol","uklon","fakel","metka","krug","anafema","bolt","udar","sol","uklon","udar","sol"]
	var b := B.new()
	b.setup({"cls":"trap","monster":m,"bag":deck,"draw":deck.slice(0,5),"hp":26,"max_hp":33,"seed":3,"place":"forest"})
	main._battle_screen(b,{"place":"forest"},func(_result):pass)
	main.bview.coach.stop()
	await create_timer(0.70).timeout
	main.bview._on_pick(main.bview.hand_box.get_child(2))
	await create_timer(0.22).timeout
	await capture("leshy")
	var mv = main.bview.mv
	if main.portrait:
		var hint: Label = main.bview.hint
		check(hint.get_visible_line_count() == hint.get_line_count(),"show the whole card prompt")
	for family in D.families:
		for part in D.families[family].parts.values():
			for lang in ["ru","en"]:
				var full_name := D.name_of(part,lang)
				var caption := preload("res://game/monster_view.gd").mark_name(full_name,95)
				var width := ui.font("title").get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
				check(width <= 95,"target name clipped "+full_name)
	check(mv._body_sprite.stretch_mode==TextureRect.STRETCH_KEEP_ASPECT_COVERED,"battle crop")
	for index in mv._anchor_px:
		check(mv.fig_rect.has_point(mv._anchor_px[index]),"target outside painting")
	var old_hp: int = b.parts[0].hp
	main.bview.mv.target_chosen.emit(0)
	check(b.parts[0].hp < old_hp, "target hit")
	await settle()
	main._clear()
	var priest := preload("res://game/card.gd").new().setup("anafema",280)
	main.screen.add_child(priest)
	priest.position = (main.size-priest.size)/2
	await capture("anafema")
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("Illustration checks ", "FAILED" if failed else "OK")
	quit(1 if failed else 0)

func check_plate(ui, path: String) -> void:
	check(ui.scene_art(path,false) == path,"wide scene "+path)
	var narrow: String = ui.scene_art(path,true)
	var tex: Texture2D = ui.tex(narrow)
	check(narrow != path and tex != null and tex.get_height() >= 1200 and tex.get_height() > tex.get_width(),"portrait scene "+path)

func check_village() -> void:
	var buttons := []
	var signs := {}
	for button in main.screen.get_children():
		if button is Button:
			for child in button.get_children():
				if child is TextureRect and child.texture and child.texture.resource_path.begins_with("res://art/amber/etch-"):
					signs[child.texture.resource_path] = true
					check(button.get_global_rect().encloses(child.get_global_rect()),"mark fits on board")
				check(child.mouse_filter==Control.MOUSE_FILTER_IGNORE,"sign lets taps through")
			check(main.get_global_rect().grow(1).encloses(button.get_global_rect()),"village bounds " + button.text)
			for other in buttons:
				check(not other.get_global_rect().intersects(button.get_global_rect()),"village overlap " + button.text)
			buttons.append(button)
	check(buttons.size() >= 5,"village actions")
	check(signs.size()==4,"four distinct village signs")

