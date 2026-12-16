extends SceneTree
## Run with a window so Godot actually changes the viewport geometry.
const M = preload("res://game/meta.gd")
const Card = preload("res://game/card.gd")
var main
var failed := false

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE", "1")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	verify.call_deferred()

func settle() -> void:
	for frame in 10:
		await process_frame

func check(passed: bool, message: String) -> void:
	if not passed:
		push_error(message)
		failed = true

func rotate(tall: bool) -> void:
	root.size = Vector2i(460, 850) if tall else Vector2i(1040, 585)
	await settle()
	check(main.portrait == tall, "orientation")

func check_menu() -> void:
	var bounds = main.get_global_rect().grow(1)
	for button in main.screen.find_children("*","Button",true,false):
		if button.is_visible_in_tree():
			check(bounds.encloses(button.get_global_rect()),"offscreen %s %s in %s" % [button.text, button.get_global_rect(), bounds])

func snapshot(label: String) -> void:
	if not OS.has_environment("TROPHY_ROTATE_SHOTS"):
		return
	await RenderingServer.frame_post_draw
	var dir := "res://build/hunters/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	root.get_texture().get_image().save_png(dir + label + ".png")

func tap(item: Control) -> void:
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		item.gui_input.emit(click)
	await settle()

func check_hunters() -> void:
	root.size = Vector2i(486,1053)
	await settle()
	main._show(main._classes)
	await settle()
	for id in ["execut","alch","trap","bind","inq"]:
		var path := "res://art/hunters/%s.png" % id
		var matches = main.screen.find_children("*","TextureRect",true,false).filter(func(pic):
			return pic.texture and pic.texture.resource_path == path)
		check(not matches.is_empty(),"missing hunter " + id)
		if matches.is_empty():
			continue
		await tap(matches[0].get_parent())
		await snapshot(id)
		var skills = main.screen.find_children("*","Label",true,false)
		for skill in preload("res://game/data.gd").classes[id].skills:
			check(skills.any(func(label): return label.text == skill.name[0]),"skill heading " + id)
		check(skills.all(func(label): return not label.text.contains("{")),"unresolved stat " + id)
		var hero = main.screen.find_children("*","TextureRect",true,false).filter(func(pic):
			return pic.texture and pic.texture.resource_path == path and pic.size.y > 100)
		check(hero.size() == 1,"selected portrait " + id)
		if id == "alch" and hero.size() == 1:
			await tap(hero[0])
			await rotate(false)
			check(is_instance_valid(main._modal_root),"enlarged portrait lost")
			await snapshot("zoom")
			main._dismiss_modal()
			await settle()
			check(main._class_index == 1,"hunter changed on rotation")
			await snapshot("wide")
			root.size = Vector2i(486,1053)
			await settle()
	M.d.lang = "en"
	main._choose_hunter(3)
	await settle()
	await snapshot("english")
	M.d.lang = "ru"
	main._pro_trail()
	await settle()
	await snapshot("well")
	await press("Колодец")
	await snapshot("well-found")
	check(main._tut.get("found",false),"well inspected")

func press(copy: String) -> void:
	for button in main.screen.find_children("*","Button",true,false):
		if button.text == copy and button.is_visible_in_tree():
			button.pressed.emit()
			await settle()
			return
	check(false, "Missing " + copy)

func verify() -> void:
	await settle()
	M.d.lang = "ru"
	M.d.explain = false
	main.title()
	await rotate(true)
	check_menu()
	await snapshot("title")
	# Android can report a second size after the navigation bar disappears.
	root.size = Vector2i(460, 745)
	await settle()
	check_menu()
	await rotate(false)
	check_menu()
	await snapshot("landscape")
	main._show(main._family_gallery)
	await rotate(true)
	var grid = main.screen.find_children("*","GridContainer",true,false)[0]
	check(grid.size.x <= main.size.x and grid.size.y <= main.size.y,"gallery size %s in %s" % [grid.size,main.size])
	await snapshot("gallery")
	await check_hunters()
	main.title()
	await rotate(true)
	await settle()
	await press("Обучение")
	await rotate(false)
	await press("Колодец")
	await press("Утопленники")
	await press("Собирать сумку")
	for c in main.screen.find_children("*","Control",true,false):
		if c is Card and c.id == "sol":
			c.picked.emit(c)
			break
	await settle()
	await rotate(true)
	await press(preload("res://game/texts.gd").t("to_fight"))
	var fight = main.bview
	if fight == null:
		quit(1)
		return
	while fight.coach.busy():
		fight.coach.next()
	var first = fight.hand_box.get_child(0)
	first.picked.emit(first)
	await settle()
	fight._inspect_target(0)
	await settle()
	for tall in [false,true]:
		await rotate(tall)
		await snapshot("fight-tall" if tall else "fight-wide")
		var leaf = fight.coach._leaf
		check(leaf.is_visible_in_tree() and main.get_global_rect().grow(1).encloses(leaf.get_global_rect()),"inspection survives rotation")
		check(main.bview == fight and fight.portrait == tall,"battle survives rotation")
		check(fight.mv._preview.get(0) == "8" and fight.b.turn == 1, "selection lost")
		for target in fight.mv._points.values():
			check(fight.mv.get_global_rect().encloses(target.get_global_rect()),"marker offscreen")
	fight.handle_back()
	await settle()
	check(not fight.coach.busy() and fight.mv._preview.get(0) == "8", "back keeps selected card")
	var point = fight.mv._points[0]
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = point.get_global_rect().get_center()
		click.global_position = click.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click,true)
	await settle()
	check(fight.b.parts[0].hp == 4, "tap on figure")
	fight.b.result = "win"
	fight._check_end()
	for tall in [false,true]:
		await rotate(tall)
		var buttons: Array = fight._over.find_children("*","Button",true,false)
		check(buttons.size()==1 and main.get_global_rect().grow(1).encloses(buttons[0].get_global_rect()),"result action on screen")
		check(main.bview == fight and fight.b.result=="win","result survives rotation")
	main._show(main._rules)
	await settle()
	await press("Проверить себя")
	await press("5")
	await press("8")
	await create_timer(0.8).timeout
	check(main.screen.find_child("Example", true, false).visible, "exercise replay")
	main.title()
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
