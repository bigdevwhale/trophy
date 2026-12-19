extends SceneTree
## Screen regressions at phone sizes. Uses in-memory runs only.
const M = preload("res://game/meta.gd")
const R = preload("res://game/run.gd")
const T = preload("res://game/texts.gd")
const Card = preload("res://game/card.gd")
const Reader = preload("res://game/reader.gd")
var main
var failed := false

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE","1")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	verify.call_deferred()

func settle() -> void:
	for i in 12:
		await process_frame

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func controls(root_node: Node, type: String) -> Array:
	return root_node.find_children("*",type,true,false).filter(func(n): return n.is_visible_in_tree())

func press(text: String) -> void:
	for b in controls(main.screen,"Button"):
		if b.text == text and not b.disabled:
			b.pressed.emit()
			await settle()
			return
	check(false,"Missing " + text)

func fits(host: Node, label: String) -> void:
	var bounds: Rect2 = main.get_global_rect().grow(2)
	print(label, " ", bounds)
	for button in controls(host,"Button"):
		check(bounds.encloses(button.get_global_rect()),label + " offscreen " + button.text + " " + str(button.get_global_rect()))
	for node in controls(host,"Control"):
		if node is Reader and node.bar.visible:
			check(false,label+" overflow "+str(node.scroll.get_v_scroll_bar().max_value)+" in "+str(node.size))

func verify() -> void:
	await settle()
	for lang in ["ru","en"]:
		M.d.lang = lang
		M.d.prologue = true
		M.d.explain = true
		M.d.runs = 0
		M.d.wall = []
		main.hub()
		await settle()
		fits(main.screen,"first hub")
		await press(T.t("hunt"))
		await press(T.t("hunt"))
		main.run.result = "lost"
		main._run_end()
		await settle()
		await press(T.t("next"))
		await press(T.t("to_hub"))
		fits(main.screen,"first loss")
		M.d.wall = [["drowned","arms","miller"]]
		M.d.runs = 2
		main.hub()
		await settle()
		fits(main.screen,"return with trophies")
		await press(T.t("hunt"))
		check(main.current == main._classes,"can start another run")
		main.run = R.new()
		main.run.start("execut",7)
		main.run.take_order(0)
		main._show(main._pack)
		await settle()
		fits(main.screen,"bag")
		var spare := main.run.arsenal.duplicate() as Array
		for c in main.run.bag + main.run.reserve:
			spare.erase(c)
		var incoming: String = spare[0]
		var count: int = main.run.bag.count(incoming)
		main._swap_card(incoming)
		await settle()
		for c in controls(main._modal_root,"Control"):
			if c is Card:
				c.picked.emit(c)
				break
		await settle()
		# the comparison opens; the swap happens from its button
		for b in controls(main._modal_root,"Button"):
			if b.text == ("Заменить" if M.d.lang == "ru" else "Swap"):
				b.pressed.emit()
				break
		await settle()
		check(main.run.bag.count(incoming) == count+1 and main.run.bag.size()==12,"swap in full bag")
		main.run.step = 4
		main.run.gold = 200
		main.run.hp = 18
		main.run.trophies = [{"fam":"wolf","pid":"jaw","brand":""},{"fam":"drowned","pid":"arms","brand":""}]
		for place in ["buyer","healer","tavern","shop"]:
			main._buyer_index = 0
			main._open = place
			main._shop_charms = false
			main._show(main._village)
			await settle()
			fits(main._modal_root,place)
			if place == "buyer":
				await press("→")
				check(main._buyer_index==1,"switch trophy")
			if place == "shop":
				for c in controls(main._modal_root,"Control"):
					if c is Card:
						c.picked.emit(c)
						break
				await settle()
				fits(main._modal_root,"card detail")
				main._dismiss_modal()
				await settle()
				await press("Оберег" if lang=="ru" else "Charm")
				fits(main._modal_root,"shop charm")
				var cost: int = main.run.charm_price()
				await press("Купить оберег" if lang=="ru" else "Buy the charm")
				check(main.run.gold==200-cost and main.run.charms.size()==1,"purchase exactly once")
		main._open = ""
		main._close_modal()
		main.title()
		await settle()
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)

