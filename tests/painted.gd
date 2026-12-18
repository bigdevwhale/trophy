extends "res://tests/wilds.gd"
## Verify the combat atlas and the Buyer's preview-only tabs with an in-memory run.
const Bot = preload("res://game/bot.gd")
const Card = preload("res://game/card.gd")

func buyer_cards() -> Array:
	return main._modal_root.find_children("*","Control",true,false).filter(func(c): return c is Card)

func check_cards(ids: Array) -> void:
	var cards := buyer_cards()
	check(cards.map(func(c): return c.id)==ids,"buyer shows "+str(ids))
	for card in cards:
		check(not card.draggable and main.get_global_rect().encloses(card.get_global_rect()),"readable preview")

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.explain = false
	M.d.prologue = true
	M.d.runs = 4
	M.d.lang = "ru"
	var r := R.new()
	r.start("execut",9)
	r.step = 4
	r.gold = 88
	r.order = {}
	r.trophies = [{"fam":"drowned","pid":"arms","brand":""},{"fam":"wolf","pid":"jaw","brand":""}]
	main.run = r
	main._open = "buyer"
	main._show(main._village)
	await settle("trade-in")
	for tab in ["Сделать карту","Продажа"]:
		press(tab)
		await settle("trade-"+str(main._buyer_mode))
		check(r.gold==88 and r.trophies.size()==2,"preview without spending")
	press("→")
	await settle("trade-next")
	press("Сделать карту")
	await settle("trade-compare")
	check_cards(["tr_wolf_jaw","fg_wolf_jaw"])
	buyer_cards()[1].picked.emit(buyer_cards()[1])
	await settle()
	main._dismiss_modal()
	await settle()
	check_cards(["tr_wolf_jaw","fg_wolf_jaw"])
	check(r.gold==88 and r.trophies.size()==2,"inspection keeps both offers")
	press("Выковать")
	await settle("trade-result")
	check_cards(["fg_wolf_jaw"])
	check(r.trophies.size()==1 and r.gold==78 and r.arsenal.has("fg_wolf_jaw"),"craft selected item once")
	press("К остальным трофеям")
	await settle()
	press("Сделать карту")
	await settle()
	press("Взять бесплатно")
	await settle("trade-empty")
	check_cards(["tr_drowned_arms"])
	check(r.trophies.is_empty() and r.gold==78 and r.arsenal.has("tr_drowned_arms"),"take raw")
	M.d.lang = "en"
	for cls in ["execut","alch","bind","trap","inq"]:
		var trade := R.new()
		trade.start(cls,9)
		trade.step = 4
		trade.trophies = [{"fam":"drowned","pid":"arms","brand":""}]
		trade.gold = trade.process_price()-1
		main.run = trade
		main._open = "buyer"
		main._buyer_mode = "cards"
		main._show(main._village)
		await settle()
		var options := {}
		for button in main._modal_root.find_children("*","Button",true,false):
			options[button.text] = not button.disabled
		check(options.get("Take for free",false),cls+" free option")
		check(options.has("Forge") == (cls=="execut") and options.has("Brew") == (cls=="alch"),cls+" workshop")
		check(not options.get("Forge",false) and not options.get("Brew",false),"short of coins")
		check(options.has("Stitch") == (cls=="bind"),cls+" belt tab")
		trade.gold = trade.process_price()
		if cls in ["trap","inq"]:
			check(trade.process(0)=="" and trade.trophies.size()==1,"no workshop for "+cls)
			continue
		var before := trade.max_hp
		var expected := trade.workshop_card("drowned","arms")
		main._village()
		await settle()
		if cls=="bind":
			press("Stitch")
			await settle()
			press("Sew on")
			check(trade.sewn.has(expected) and not trade.arsenal.has(expected) and trade.max_hp==before-2,"belt only")
		else:
			press("Forge" if cls=="execut" else "Brew")
			check(trade.arsenal.has(expected) and trade.max_hp==before,"preview matches result")
		await settle()
		check_cards([expected])
		check(trade.gold==0 and trade.trophies.is_empty(),cls+" paid once")
	M.d.lang = "ru"
	main._open = ""
	var count := 0
	for fam in D.families:
		var b := B.new()
		if D.families[fam].get("boss",false):
			var boss_id: String = D.bosses.keys().filter(func(k): return D.bosses[k].body==fam)[0]
			var boss_run := R.new()
			boss_run.start("execut",55)
			boss_run.boss = boss_id
			boss_run.boss_order()
			main.run = boss_run
			main._autopack()
			main._fight()
			b = main.battle
		else:
			var monster := {"body":D.make_body(fam,"grown"),"parts":[]}
			for pid in D.families[fam].parts:
				monster.parts.append(D.make_part(fam,pid))
			var pack := Bot.pack(D.classes.execut.arsenal,monster)
			b.setup({"cls":"execut","monster":monster,"bag":pack.bag,"reserve":pack.reserve,"hp":34,"place":"forest","seed":6})
			main._battle_screen(b,{"place":"forest"},func(_result):pass)
		main.bview.coach.stop()
		await settle("paint-"+fam)
		count+=1
		var mv = main.bview.mv
		check(mv._body_sprite.texture.resource_path=="res://art/combat/"+fam+".png","art "+fam)
		check(mv._sprites.size()==b.parts.size(),"layer count "+fam)
		for index in mv._points:
			var point: Rect2 = mv._points[index].get_global_rect()
			check(mv.get_global_rect().grow(1).encloses(point),"target bounds "+fam)
			for other in mv._points:
				if other!=index:
					check(not point.intersects(mv._points[other].get_global_rect()),"target overlap "+fam)
	check(count==28,"all paintings")
	var chase := fight("chase")
	for turn in B.JOB_TURNS:
		chase.end_turn()
	main._battle_screen(chase,{"place":"pond"},func(_result):pass)
	main.bview._check_end()
	await settle("quarry-escaped")
	check(chase.result=="fled","time limit")
	# Allow the audio server to release overlapping hit sounds before the test exits.
	var sound := root.get_node_or_null("Snd")
	if sound != null:
		sound.set_process(false)
		for player in sound.get_children():
			if player is AudioStreamPlayer:
				player.stop()
		await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
