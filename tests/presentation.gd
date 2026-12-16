extends "res://tests/wilds.gd"
## Supplemental screenshot pass for branches outside the main story walk.
const U = preload("res://game/ui.gd")

func capture(label: String) -> void:
	await settle("ui-"+label)
	for btn in main.screen.find_children("*","Button",true,false):
		if not btn.is_visible_in_tree():
			continue
		var area: Rect2 = btn.get_global_rect()
		var p = btn.get_parent()
		while p and not p is ScrollContainer:
			p = p.get_parent()
		if not p:
			check(main.get_global_rect().grow(4).encloses(area),label+" off screen "+btn.text)

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.lang = "ru"
	M.d.prologue = true
	M.d.explain = false
	M.d.runs = 4
	main._back()
	await capture("exit")
	main._dismiss_modal()
	main._show(main._classes)
	await capture("hunters")
	press("Охота дня  ·  Рекорд 0")
	await capture("daily")
	main._dismiss_modal()
	main._class_index = 4
	main._classes()
	await capture("locked")
	var r := R.new()
	r.start("execut",6)
	r.step = 4
	r.hunts = 2
	r.gold = 89
	r.hp -= 14
	r.order = {}
	main.run = r
	main._show(main._village)
	for key in ["hp","coins","deck","loot","charm"]:
		main._resource_info(key,"12")
		await capture(key)
		main._dismiss_modal()
	r.trophies.append({"fam":"drowned","pid":"arms","brand":""})
	r.charms.append(D.charms.keys()[0])
	for key in ["loot","charm"]:
		main._resource_info(key,"1")
		await capture(key+"-full")
		main._dismiss_modal()
	for place in ["healer","tavern","shop","buyer"]:
		main._open = place
		main._village()
		await capture(place)
	main._shop_charms = true
	main._open = "shop"
	main._village()
	await capture("shop-charm")
	r.gold = 0
	for place in ["healer","tavern","shop"]:
		main._open = place
		main._village()
		await capture(place+"-poor")
	r.hp = r.max_hp
	main._open = "healer"
	main._village()
	await capture("full-hp")
	main._dismiss_modal()
	main._trophy_info("drowned","arms")
	await capture("trophy")
	main._material_info("salt")
	await capture("material")
	main._bestiary_part("drowned","arms")
	await capture("part")
	main._rival_info(D.rivals.keys()[0])
	await capture("rival")
	main._job_rules("watch")
	await capture("watch")
	main._job_rules("chase")
	await capture("chase")
	r.pact = "bone"
	main._pact_details()
	await capture("pact")
	main._show(main._family_gallery)
	await capture("families")
	main._enlarge_family("drowned")
	await capture("portrait")
	main._rule_menu = true
	main._show(main._rules)
	await capture("contents")
	main._rule_menu = false
	main._rule_index = 0
	main._rules()
	await settle()
	press("Проверить себя")
	await capture("quiz")
	main._rule_index = 1
	main._rules()
	await capture("example")
	main._battle_screen(fight(),{"place":"pond"},func(_result):pass)
	var view = main.bview
	view.coach.stop()
	await settle()
	view._brief(view._score_cell(0))
	await capture("brief")
	view.coach.stop()
	view._forecast_page()
	await capture("forecast")
	view.coach.stop()
	view._inspect_target(-1)
	await capture("body")
	view.coach.stop()
	view._inspect_target(0)
	await capture("target")
	view.coach.stop()
	for card in view.find_children("*","Control",true,false):
		if card.get_script()==preload("res://game/card.gd") and card.zone=="hand":
			view._inspect_card(card)
			await capture("card")
			view.coach.stop()
			break
	main._back()
	await capture("pause")
	main._dismiss_modal()
	main._last_entries = view._entries
	main._last_turn = view._pages[-1]
	main._final_log()
	await capture("last-turn")
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
