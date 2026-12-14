extends SceneTree
## Exercise real button and gesture paths without writing a save.
const M = preload("res://game/meta.gd")
const R = preload("res://game/run.gd")
const T = preload("res://game/texts.gd")
const Book = preload("res://game/fieldbook.gd")
var main
var failed := false

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE", "1")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	run_checks.call_deferred()

func settle() -> void:
	for i in 8:
		await process_frame

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func mouse(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = 1 if down else 0
	root.push_input(e, true)

func drag(pos: Vector2, amount: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	root.push_input(move, true)
	mouse(pos, true)
	for i in range(1, 6):
		var e := InputEventMouseMotion.new()
		e.position = pos + amount * i / 5
		e.relative = amount / 5
		e.button_mask = 1
		root.push_input(e, true)
	mouse(pos + amount, false)
	await settle()

func go_back() -> void:
	main._back_ms = -1000
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()

func run_checks() -> void:
	await settle()
	M.d.explain = false
	M.d.lang = "ru"
	for id in T.RULES:
		check(Book.EXAMPLES.has(id), "No example for " + id)
		M.d.rules[id] = "test"
	main._show(main._rules)
	await settle()
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(280, 180)
	touch.pressed = true
	root.push_input(touch, true)
	var swipe := InputEventScreenDrag.new()
	swipe.position = Vector2(150, 182)
	root.push_input(swipe, true)
	touch.pressed = false
	root.push_input(touch, true)
	await settle()
	check(main._rule_index == 1, "page swipe")
	main._rule_menu = true
	main._rules()
	await settle()
	var links = main.screen.find_children("*", "Button", true, false).filter(func(n): return n.text == T.rule_name("hit_part"))
	links[0].pressed.emit()
	await settle()
	await go_back()
	check(main._rule_menu, "back to index")
	await go_back()
	check(main.current == main._hub, "back to hub")
	main.run = R.new()
	main.run.start("execut", 5)
	main.run.take_order(0)
	main.run.advance()
	main._show(main._pack)
	await settle()
	main._read_card(main.screen.find_children("*", "Control", true, false).filter(func(n): return n.get_script() == preload("res://game/card.gd"))[0])
	await settle()
	await go_back()
	check(not is_instance_valid(main._modal_root) and main.current == main._pack, "dismiss card")
	await go_back()
	check(main.current == main._trail, "pack to trail")
	var v = main._column("", 0, 1000)
	var clicks := [0]
	var U = preload("res://game/ui.gd")
	for i in 30:
		v.add_child(U.button(str(i), func(): clicks[0] += 1))
	await settle()
	var sc = v.get_parent().get_parent()
	var reader = sc.get_parent()
	check(reader.bar.visible, "paging controls")
	var point = v.get_child(4).get_global_rect().get_center()
	await drag(point, Vector2(0, -180))
	check(sc.scroll_vertical > 100, "drag over button")
	check(clicks[0] == 0, "drag caused a tap")
	var y = sc.scroll_vertical
	reader.down.pressed.emit()
	check(sc.scroll_vertical > y, "page down")
	reader.up.pressed.emit()
	check(sc.scroll_vertical == y, "page up")
	sc.scroll_vertical = 0
	touch.pressed = true
	touch.position = point
	root.push_input(touch, true)
	swipe.position = point - Vector2(0, 130)
	root.push_input(swipe, true)
	touch.pressed = false
	root.push_input(touch, true)
	await settle()
	check(sc.scroll_vertical >= 125, "touch drag")
	var card = preload("res://game/card.gd").new().setup("sol", 100)
	card.draggable = false
	card.picked.connect(func(_card): clicks[0] += 1)
	v.add_child(card)
	v.move_child(card, 2)
	sc.scroll_vertical = 0
	await settle()
	await drag(card.get_global_rect().get_center(), Vector2(0, -110))
	check(sc.scroll_vertical >= 105 and clicks[0] == 0, "drag over card")
	for player in root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)

