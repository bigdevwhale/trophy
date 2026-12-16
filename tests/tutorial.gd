extends "res://tests/usability.gd"
## Follow both tutorial entrances with real button presses and the same controls as battle.
const T = preload("res://game/texts.gd")
const D = preload("res://game/data.gd")
const Card = preload("res://game/card.gd")
var view
var shots := OS.has_environment("TROPHY_LESSON_SHOTS")

func snapshot(label: String) -> void:
	await settle()
	if is_instance_valid(view) and view.b.result == "":
		check(view.hint.get_line_count() <= 2, "hint too long at "+label+" "+view.hint.text)
		check(not view.coach.busy(),"no blocking sheet at "+label)
	if shots:
		await create_timer(0.9 if label == "6-turn" else 0.35).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/lesson-%d-%s-%s.png" % [root.size.x,M.lang(),label])

func button(copy: String) -> Button:
	for n in main.screen.find_children("*","Button",true,false):
		if n.is_visible_in_tree() and not n.disabled and n.text.begins_with(copy):
			return n
	return null

func press(copy: String) -> void:
	var node := button(copy)
	if not node:
		push_error("Missing "+copy)
		quit(1)
		await process_frame
		return
	check(main.get_global_rect().grow(1).encloses(node.get_global_rect()),"offscreen "+copy)
	await tap(node)

func pick(id: String) -> void:
	for card in view.hand_box.get_children():
		if card.id == id:
			await tap(card)
			return
	check(false, "Missing card "+id)

func guide() -> void:
	await create_timer(0.62).timeout
	await snapshot("3-power")
	var power: int = view.b.h.power
	await tap(view.end_btn)
	await pick("udar")
	check(view.b.turn == 1 and view.b.played == 0 and view._sel == -1,"early end and wrong card")
	await pick("sol")
	check(view._sel == 0,"first tap selects salt")
	await snapshot("3-aim")
	await tap(view.mv._plaques[-1])
	check(view._sel == 0 and view.b.h.power == power and view.b.body.hp == 34,"wrong target preserves choice")
	await tap(view.mv._plaques[0])
	check(view.b.parts[0].hp == 4 and view.b.h.power == power-1,"salt on arms")
	await snapshot("4-guard")
	var dodge = view.hand_box.get_child(1)
	check(dodge._big(D.card("uklon"),dodge._context)[0]=="3","actual pond guard on card")
	await pick("uklon")
	check(view.b.h.block==3 and view.b.threat_preview().loss==1,"forecast after guard")
	await snapshot("5-strike")
	await pick("udar")
	await snapshot("5-aim")
	await tap(view.mv._plaques[0])
	check(view.b.trophies.size()==1 and view.b.h.power==power-3,"guaranteed first trophy")
	await snapshot("6-free")

func finish_fight(both: bool) -> void:
	for i in 45:
		if view.b.result != "":
			break
		var target := 1 if both and view.b.alive(1) else -1
		var chosen := -1
		for j in view.b.hand.size():
			if view.b.can_play(j,target):
				chosen = j
				break
		if chosen < 0:
			view._end_turn()
			if view.b.turn == 2:
				await snapshot("6-turn")
		else:
			view._on_pick(view.hand_box.get_child(chosen))
			view._on_target(target)
		await settle()
	check(view.b.result == "win" and view.b.full_haul() == both,"free play victory")
	await snapshot("won")

func test() -> void:
	await settle()
	for ru in [true,false]:
		M.d = M.defaults()
		M.d.lang = "ru" if ru else "en"
		M.d.prologue = not ru
		main.title()
		await settle()
		var previous := M.d.duplicate(true)
		if ru:
			await press(T.t("begin"))
			await press(T.t("next"))
			await press(T.t("next"))
		else:
			await press("Tutorial")
		await snapshot("1-well")
		await press(T.nm(D.clues.places.well))
		await snapshot("1-guess")
		check(button(T.t("to_pack")) == null,"cannot accidentally skip guess")
		await press(T.nm(D.families["drowned" if ru else "witch"]))
		check(main._tut.has("guess"),"guess available without scrolling")
		await snapshot("1-answer")
		await press(T.t("to_pack"))
		await snapshot("2-salt")
		for n in main.screen.find_children("*","Control",true,false):
			if n is Card and n.id=="sol":
				await tap(n)
				break
		await snapshot("2-bag")
		await press(T.t("to_fight"))
		view = main.bview
		check(view.b.h.power == (4 if ru else 3),"guess bonus")
		await guide()
		if ru:
			for i in 16:
				if view.b.result != "":
					break
				view._end_turn()
				await settle()
			check(view.b.result == "lose","deliberate loss")
			await snapshot("retry")
			await press("Повторить бой")
			view = main.bview
			check(view.b.h.power==4 and view.b.h.hp==30,"retry retains clue and restores health")
			await guide()
		await finish_fight(ru)
		await press("К Скупщику" if ru else "Meet the Buyer")
		if ru:
			await press(T.t("next"))
		await snapshot("7-buyer")
		await press(T.t("sell") if ru else T.t("keep"))
		if ru:
			await press(T.t("next"))
			await press(T.t("next"))
			check(M.d.prologue and M.d.first_offer=="sold" and M.d.sold_total==1 and M.d.first_bonus==R.FULL_PAY,"offer saved once")
		else:
			check(M.d == previous,"practice preserves profile")
		await snapshot("summary")
		await press(T.t("to_hub") if ru else "Title screen")
		check(main.current == (main._hub if ru else main._title),"next screen")
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(int(failed))
