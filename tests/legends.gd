extends "res://tests/wilds.gd"

func tap_item(node: Control) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.global_position = node.get_global_rect().get_center()
		node.gui_input.emit(event)

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.prologue = true
	M.d.runs = 4
	M.d.explain = false
	var vigil := fight("watch")
	vigil.end_turn()
	check(vigil.h.flame==1 and vigil.result=="","multiple hits cost one flame")
	vigil.h.block = 40
	vigil.end_turn()
	check(vigil.h.flame==1,"fully guarded turn")
	vigil.end_turn()
	check(vigil.result=="fled","two damaging replies end vigil")
	for seed_value in [0,11,22]:
		var r := R.new()
		r.start("execut",seed_value)
		r.step = 4
		r.guest_seen = true
		r.hunts = 2
		var id := r.village_tale()
		check(id==D.rivals.keys()[seed_value/11],"tale selection")
		main.run = r
		main._route()
		await settle("tale-"+id)
		var paid := restore(r)
		check(paid.answer_tale(false) and paid.gold==r.gold+R.TALE_PAY and not restore(paid).answer_tale(false),"one payment")
		press(D.rivals[id].help[0])
		await settle()
		r = restore(r)
		check(r.tale.help and not r.answer_tale(true),"saved village choice")
		r.step = 8
		r.hunts = 3
		r.make_orders()
		check(r.orders[0].rival==id,"village consequence")
		main.run = r
		main._order_index = 0
		main._route()
		await settle("contract-"+id)
		if main._turn_page.is_valid():
			var other: String = main._order_kind(r.orders[1])
			for tab in main.screen.find_children("*","PanelContainer",true,false):
				if tab.accessibility_name.begins_with(other) and not tab.accessibility_name.begins_with("Легенда"):
					tap_item(tab)
					break
			await settle()
			check(main._order_index==1 and r.node()=="board","compare a second job without accepting")
			main._turn_page.call(-1)
			await settle()
			check(main._order_index==0,"swipe returns to first contract")
		var cash := r.gold
		for node in main.screen.find_children("*","Control",true,false):
			if node.get_meta("term","")=="coins":
				tap_item(node)
				check(main._modal_root != null and r.gold==cash,"safe coin tap")
				main._dismiss_modal()
				break
		press("Взять заказ")
		await settle()
		main._autopack()
		var b := B.new()
		b.setup(r.battle_cfg())
		check(b.chv("guard_first")>=8 and b.signature_live(id) and not b.parts[0].silhouette,"story bonus and target")
		match id:
			"hound":
				var protected := b.ferocity()
				b.h.block = 0
				check(b.ferocity()==protected+4,"unguarded hound")
			"elder":
				b.body.hp -= 20
				b.h.block = 100
				b.end_turn()
				check(b.ev.any(func(e): return e.t=="mend"),"root regrows")
			"spinner":
				var usual := b.cost_of(b.hand[0])
				b.played = 2
				check(b.cost_of(b.hand[0])==usual+1,"thread cost")
		b._cut(0)
		check(not b.signature_live(id),"signature removed")
		if id!="hound":
			continue
		main._fight()
		await settle()
		b = main.battle
		for i in b.parts.size():
			b._cut(i)
		b.turn = 4
		b.stats.big = 23
		b.result = "win"
		main.bview._check_end()
		await settle("victory")
		press("Дальше")
		await settle("bounty")
		var before := r.arsenal.size()
		for card in main.screen.find_children("*","Control",true,false):
			if card.has_signal("picked"):
				card.picked.emit(card)
				break
		await settle("taken")
		check(r.arsenal.size()==before+1 and r.order.reward.has("choice"),"card granted")
		r.result = "won"
		r.end_run()
		main._run_end()
		await settle("triumph")
		var mounts: Array = main.screen.find_children("*","Control",true,false).filter(func(node): return node.get_script()==preload("res://game/laurel.gd"))
		var path := preload("res://game/ui.gd").family_portrait(D.bosses[r.boss].body)
		check(mounts.size()==1 and mounts[0].is_visible_in_tree() and mounts[0].size.y>0 and mounts[0].portrait.resource_path==path,"boss medallion shows defeated beast")
		main._enlarge_portrait("Boss",path)
		await settle()
		var portraits: Array = main._modal_root.find_children("*","Control",true,false).filter(func(node): return node.get_script()==preload("res://game/monster_view.gd"))
		check(portraits.size()==1 and portraits[0]._fig.scale.x>0.01 and portraits[0]._fig.get_child_count()>1,"enlarged boss portrait has visible layers")
		main._dismiss_modal()
		main._show(main._wall)
		await settle("collection")
		M.d.beaten = D.bosses.keys()
		main._show(main._wall)
		await settle("pantheon")
		var mill := R.new()
		mill.start("execut",55)
		mill.boss = "miller"
		mill.boss_order()
		main.run = mill
		main._autopack()
		main._fight()
		await settle()
		var miller: B = main.battle
		for i in miller.parts.size():
			miller._cut(i)
		miller.result = "win"
		main.bview._check_end()
		await settle("miller")
		for action in main.bview._over.find_children("*","Button",true,false):
			check(main.get_global_rect().grow(1).encloses(action.get_global_rect()),"five trophies and continue fit")
	main._battle_screen(vigil,{"place":"forest"},func(_result): pass)
	main.bview._check_end()
	await settle("flame-out")
	press("Последний ход")
	await settle()
	check(main.bview._log_over!=null,"log above result")
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.65).timeout
	main.queue_free()
	await create_timer(0.35).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
