extends SceneTree
## TROPHY_NOSAVE=1 godot --headless --path . --resolution 540x1170 -s tests/usability.gd
const M = preload("res://game/meta.gd")
const R = preload("res://game/run.gd")
const D = preload("res://game/data.gd")
const T = preload("res://game/texts.gd")
var main
var failed := false

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE", "1")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	test.call_deferred()

func settle() -> void:
	for i in 6:
		await process_frame

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func tap(control: Control, offset := Vector2.ZERO) -> void:
	var pos := control.get_global_rect().get_center() if offset == Vector2.ZERO else control.global_position + offset
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = 1 if down else 0
		root.push_input(e, true)
	await settle()

# Use the full touch path, including the mouse click Godot synthesizes on phones.
func touch(control: Control) -> void:
	var pos := root.get_final_transform() * control.get_global_rect().get_center()
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = pos
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
	await settle()

func hold(control: Control) -> void:
	var pos := control.get_global_rect().get_center()
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = pos
		click.global_position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = 1 if down else 0
		click.pressed = down
		root.push_input(click,true)
		if down:
			await create_timer(0.65).timeout
	await settle()

func test() -> void:
	await settle()
	for lang in ["ru", "en"]:
		M.d.lang = lang
		main._pro_fight(["udar", "udar", "udar", "tesak", "tesak", "uklon", "uklon", "uklon", "krug", "sol", "sol", "sol"])
		await settle()
		var view = main.bview
		while view.coach.busy():
			view.coach.next()
		var hand = view.hand_box
		check(hand.get_child(0).id == "sol", "tutorial opens with salt")
		hand.get_child(0).picked.emit(hand.get_child(0))
		await settle()
		check(view.mv._preview.get(0) == "8", "arms preview")
		check(view.mv._reactions.get(0) == "weak", "salt bonus")
		var reactions := {}
		var iron = view.b.damage_preview(1,false,true,reactions)
		check(iron.get(0) == "6" and not reactions.has(0), "iron stays neutral")
		view.b.parts[0].silhouette = true
		var hidden = view.b.damage_preview(0,false,true,reactions)
		check(hidden.get(0) == "?" and not reactions.has(0), "hidden weakness stays hidden")
		var leaf = view.coach._leaf
		view._inspect_target(0)
		await settle()
		check(leaf.visible and leaf.data.title == ("Тень 1" if lang=="ru" else "Shadow 1"), "unknown part title")
		check(leaf.data.art == [preload("res://game/ui.gd").icon("eye")], "unknown part art")
		check(not leaf.data.rows.any(func(row): return row.icon in ["salt","candle","satchel"]), "hidden traits")
		view.coach.next()
		await settle()
		view.b.parts[0].silhouette = false
		await hold(view.end_btn)
		check(view.coach.busy() and view.b.turn == 1, "holding seal must not end turn")
		view.coach.next()
		await settle()
		check(not view.end_btn.disabled,"seal re-enabled")
		await hold(view.mv._points[0])
		check(view.coach.busy() and view.b.hand.size() == 5, "reading target preserves card")
		check(leaf.is_visible_in_tree() and leaf.data.hp == 12 and leaf.data.art.size() == 2, "illustrated arms")
		check(leaf.data.rows[0].body.contains("4"), "predicted strength after salt")
		check(main.get_global_rect().grow(1).encloses(leaf.get_global_rect()), "inspection fits")
		view.coach.next()
		await settle()
		var bar = view.status
		await touch(bar.get_child(0))
		check(view.coach.busy() and view.coach._text.text.contains("26"),"health forecast")
		await touch(bar.get_child(2))
		check(view.coach.busy() and view.coach._text.text.contains("2") and view.coach._text.text.contains("1"),"remaining power after paying")
		await touch(view.threat)
		check(view.coach.busy() and view.coach._text.text.contains("30 → 26"),"quick loss preview")
		check(not view.coach._note.get_global_rect().intersects(bar.get_global_rect()),"brief leaves bar tappable")
		await touch(view.coach._note)
		check(leaf.is_visible_in_tree() and leaf.data.hp == 26,"forecast details")
		view.handle_back()
		await settle()
		await touch(bar.get_child(1))
		await touch(bar.get_child(1))
		check(not view.coach.busy(),"second tap closes brief")
		check(view.b.h.power == 3 and view.b.hand.size() == 5 and view.mv._preview.get(0) == "8","reading costs nothing")
		for stat in view.status.get_children() + [view.threat,view.hint]:
			await tap(stat)
			check(view.coach.busy(), "tap for battle details")
			while view.coach.busy():
				view.coach.next()
			await settle()
			check(view.mv._preview.get(0) == "8", "details keep selected card")
		check(not hand.get_child(0).get_global_rect().intersects(view.hint.get_global_rect()), "card overlaps hint")
		hand.get_child(0).picked.emit(hand.get_child(0))
		check(view.mv._preview.is_empty() and view.b.hand.size() == 5, "cancel")
		hand.get_child(0).picked.emit(hand.get_child(0))
		view.mv.target_chosen.emit(0)
		await settle()
		check(view.b.parts[0].hp == 4 and view.mv._preview.is_empty(), "salt hit")
		while view.coach.busy():
			view.coach.next()
		hand.get_child(1).picked.emit(hand.get_child(1))
		check(view.b.h.block == 3 and view.b.threat_preview().loss == 1, "pond guard")
		view._end_turn()
		check(view.b.turn == 1 and view.b.h.power == 1,"first trophy still required")
		hand.get_child(0).picked.emit(hand.get_child(0))
		view.mv.target_chosen.emit(0)
		check(view.b.trophies.size() == 1,"first trophy")
		var forecast: int = view.b.threat_preview().loss
		view._end_turn()
		check(view.b.turn == 2 and view.b.h.hp == 30-forecast, "incoming damage")
		await settle()
		if view.portrait:
			await tap(view.jlast_box)
		else:
			view._show_log()
		await settle()
		check(view._log_over != null, "journal opens")
		if not view._log_over:
			continue
		check(view._pages.size() == 2 and view._page_index == 0, "last active journal turn")
		var logs = view._log_over.find_children("*", "RichTextLabel", true, false)
		check(logs.size() == 1 and logs[0].get_parsed_text().length() > 0, "journal")
		check("+3" in logs[0].get_parsed_text(),"journal records weakness")
		await tap(logs[0],Vector2(45,16))
		check(view.coach.busy(),"journal entry opens")
		view.handle_back()
		check(view._log_over != null and not view.coach.busy(),"entry back keeps journal")
		view.handle_back()
	M.d.explain = false
	main.run = R.new()
	main.run.start("execut", 7)
	main.run.take_order(0)
	main.run.charms.append("dowsing")
	main._trail()
	for i in 4:
		await settle()
		var pins = main.screen.get_children().filter(func(n): return n is Button and n.flat and n.text == "")
		if pins.is_empty():
			check(false, "missing pin %d" % i)
			break
		pins[0].pressed.emit()
	check(main.run.visited() == 4, "fourth clue")
	main._pack()
	await settle()
	var scroll = main.screen.get_meta("pack_scroll")
	scroll.scroll_vertical = 160
	var pos: int = scroll.scroll_vertical
	var clues = main.screen.find_children("*","Button",true,false).filter(func(c): return "Clues" in c.text)
	check(not clues.is_empty(), "clue link")
	if not clues.is_empty():
		clues[0].pressed.emit()
		await settle()
		check(is_instance_valid(main._modal_root), "clue book over the cards")
		main._dismiss_modal()
		await settle()
		check(scroll.scroll_vertical == pos,"clue book lost scroll position")
	var books = main.screen.find_children("*","Button",true,false).filter(func(c): return "Bestiary" in c.text)
	check(not books.is_empty(), "bestiary link while packing")
	if not books.is_empty():
		# A real tap on the word "weaknesses": a glossary term in the label must not swallow it.
		var spot: Control = books[0]
		for caption in books[0].get_children():
			if "_slots" in caption and not caption._slots.is_empty():
				spot = caption._slots[0][1]
		await tap(spot)
		check(is_instance_valid(main._modal_root), "bestiary opens over the cards")
		check(not is_instance_valid(main._term_tip) or not main._term_tip.visible, "bestiary tap opened a term tip")
		var lines = main._modal_root.find_children("*","Label",true,false).map(func(l): return l.text)
		check(lines.any(func(t): return "Others in the district" in t or "The clues point here" in t), "bestiary groups suspects")
		for fam in main.run.families_open():
			check(lines.any(func(t): return T.nm(D.families[fam]) in t), "suspect %s listed" % fam)
		var known: Array = main.run.families_open().filter(func(f): return M.knows_weak(f))
		if not known.is_empty():
			check(lines.any(func(t): return T.mat(D.families[known[0]].weak).capitalize() in t), "known weakness shown")
		main._dismiss_modal()
		await settle()
		check(scroll.scroll_vertical == pos,"bestiary lost scroll position")
		# The guess heads the list, before the families the clues point to.
		var guess: String = main.run.families_open().back()
		main.run.predict(guess)
		main._pack_bestiary()
		await settle()
		var order = main._modal_root.find_children("*","Label",true,false).map(func(l): return l.text)
		var at := func(words: String) -> int: return order.find_custom(func(t): return words in t)
		check(at.call("Your guess") >= 0 and at.call("Your guess") < at.call(T.nm(D.families[guess])), "guess heads the bestiary")
		for fam in main.run.families_open():
			if fam != guess:
				check(at.call(T.nm(D.families[fam])) > at.call(T.nm(D.families[guess])), "%s listed after the guess" % fam)
		for label in main._modal_root.find_children("*","Label",true,false):
			if label.is_visible_in_tree() and label.get_global_rect().end.x > main.size.x + 1:
				check(false, "bestiary text runs off the screen: " + label.text)
				break
		main.run.predict("")
		main._dismiss_modal()
		await settle()
	main._cycle(main.run.bag[0], "bag")
	await settle()
	check(main.screen.get_meta("pack_scroll").scroll_vertical == pos, "pack lost scroll position")
	for player in root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
