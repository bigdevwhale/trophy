extends "res://tests/wilds.gd"
## Verify the combat atlas and the Buyer's preview-only tabs with an in-memory run.
const Bot = preload("res://game/bot.gd")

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
	for tab in ["Ковка","Арсенал","Продажа"]:
		press(tab)
		await settle("trade-"+str(main._buyer_mode))
		check(r.gold==88 and r.trophies.size()==2,"preview without spending")
	press("→")
	await settle("trade-next")
	press("Ковка")
	await settle()
	press("Выковать")
	await settle()
	check(r.trophies.size()==1 and r.gold==78 and r.arsenal.has("fg_wolf_jaw"),"craft selected item once")
	press("Арсенал")
	await settle()
	press("В арсенал бесплатно")
	await settle("trade-empty")
	check(r.trophies.is_empty() and r.gold==78 and r.arsenal.has("tr_drowned_arms"),"take raw")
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
