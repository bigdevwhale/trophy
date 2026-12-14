extends "res://tests/paths.gd"
## Exercise scenic screens without touching a device save.
const T = preload("res://game/texts.gd")
const U = preload("res://game/ui.gd")
const P = preload("res://game/panorama.gd")

func ensure_art() -> void:
	for id in D.events:
		check(main.ROAD_SCENES.has(id),"missing event "+id)
		var scene: String = main.ROAD_SCENES[id][0]
		check(ResourceLoader.exists("res://art/bg/"+scene+".jpg"),scene)
	for id in D.clues.places:
		check(main.SITE_ART.has(id),"missing site "+id)
	for id in D.clues.clues:
		var clue: Dictionary = D.clues.clues[id]
		check(clue.has("points"),"missing points "+id)

func fits_buttons() -> void:
	for btn in main.screen.find_children("*","Button",true,false):
		var bounds: Rect2 = btn.get_global_rect()
		if btn.is_visible_in_tree():
			check(bounds.position.x>=-1 and bounds.end.x<=main.size.x+1,"offscreen "+btn.text)

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.prologue = true
	M.d.explain = false
	M.d.runs = 5
	ensure_art()
	for language in ["ru","en"]:
		M.d.lang = language
		var ru: bool = language=="ru"
		var r := crossing(5)
		r.seed = 5
		r.gold = 131
		main.run = r
		main._route()
		await settle("fork-"+language)
		fits_buttons()
		check(r.road_omen()=="frost" and r.ferry_price()==37,"phone scenario")
		press(T.omen_name("frost")+"  ›")
		await settle("curse-"+language)
		check(r.node()=="fork" and r.gold==131,"read without choosing")
		main._dismiss_modal()
		press("По большой дороге" if ru else "Take the high road")
		await settle()
		check(r.node()=="road","high road")
		r.event="cart"
		main._route()
		await settle("cart-"+language)
		press(T.nm(D.events.cart.choices[0]))
		await settle("outcome-"+language)
		var balance := r.gold
		main.run = restore(r)
		main._route()
		await settle()
		check(main.run.gold==balance and main.run.road_outcome.has("choice"),"outcome restore")
		r = crossing(11)
		r.gold = 0
		r.seed = 0
		main.run = r
		main._route()
		await settle("poor-"+language)
		fits_buttons()
		for btn in main.screen.find_children("*","Button",true,false):
			if btn.text==("Переправа" if ru else "Ferry"):
				check(btn.disabled,"unaffordable ferry disabled")
		r.gold = r.ferry_price()
		main._route()
		await settle()
		press("Переправа" if ru else "Ferry")
		await settle()
		check(r.gold==0 and r.step==14,"ferry paid once")
		r.guest_seen = true
		r.take_order(0)
		r.advance()
		r.visit(0)
		main._show(main._trail)
		main._predict()
		await settle("suspects-"+language)
		fits_buttons()
		press(("Сверить улики · %d" if ru else "Review clues · %d") % r.order.found.size())
		await settle("notes-"+language)
		main._dismiss_modal()
		await settle()
		check(main._modal_root != null,"clues return to prediction")
		main._dismiss_modal()
		main._show(main._settings)
		await settle("settings-"+language)
		main._years = 4
		main._difficulty(8)
		await settle("years-"+language)
		main._dismiss_modal()
		r.trophies.append({"fam":"wolf","pid":"jaw","brand":""})
		main._ending()
		await settle("endings-"+language)
		fits_buttons()
		press(T.L(D.story.ending_opts.give))
		await settle()
		check(main._modal_root!=null and M.d.endings.is_empty(),"ending needs confirmation")
		main._dismiss_modal()
		if not ru:
			continue
		for id in D.encounters:
			r.order.encounter = id
			r.order.meet_at = 0
			main._show(main._meet)
			await settle("site-"+id)
			fits_buttons()
		var risky := crossing(5)
		risky.travel("detour")
		main.run = risky
		main._route()
		main._order_bonuses(risky.order)
		await settle("prize-info")
		main._dismiss_modal()
		main._notebook()
		await settle("lessons")
		main._dismiss_modal()
	main.title()
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.35).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
