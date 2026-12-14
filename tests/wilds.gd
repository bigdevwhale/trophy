extends "res://tests/paths.gd"
## New jobs, visitor and combo chains. Reuse the in-memory screen driver.

func fight(mode := "", pact := "") -> B:
	var b := B.new()
	var parts := []
	for pid in ["arms","lungs"]:
		parts.append(D.make_part("drowned",pid,{"fx":{"dmg":1},"hp":8,"max":8,"foreign":""}))
	var body := D.make_body("drowned","grown",{"hp":160,"max":160,"foreign":"","weak":"salt"})
	var deck := ["udar","bolt","sol","uklon","udar","fakel","kol","uklon","udar","uklon","sol","kol"]
	b.setup({"cls":"trap","monster":{"body":body,"parts":parts},"mode":mode,"pact":pact,"contract":true,
		"chains":true,"bag":deck,"draw":deck.slice(0,7),"hp":30,"seed":3})
	return b

func boundaries() -> void:
	for mode in ["chase","watch"]:
		var b := fight(mode)
		for i in B.JOB_TURNS:
			check(b.result == "" and b.turn == i+1,"full duration")
			check(b.ferocity()==(2*i if mode=="watch" else 0),"vigil ramp")
			if mode == "watch":
				b.h.block = 20
			b.end_turn()
		check(b.result == ("win" if mode=="watch" else "fled"),"deadline")
		var dead := fight(mode)
		dead.h.hp = 1
		dead.end_turn()
		check(dead.result=="lose","no victory when dead")
		var early := fight(mode)
		early.body.hp = 1
		early.play(0,-1)
		check(early.result=="win","early win")
	var ember := fight("","ember")
	for i in 2:
		check(ember.h.power==4 and ember.hand.size()==4,"ember trade")
		ember.end_turn()
	var mirror := fight("","mirror")
	check(mirror.h.power==2,"mirror cost")
	mirror.h.block=30
	mirror.end_turn()
	check(mirror.h.block==8 and mirror.h.power==3,"mirror cap")
	var bone := fight("","bone")
	check(bone.damage_preview(0,false,true)[-1]=="3","bone cost in preview")
	check(bone._hit(0,1,"",{}).dmg==6 and bone._hit(1,1,"",{"natisk":false}).dmg==1,"bone boost excludes traps")
	var split := fight()
	split.play(0,-1)
	split.play(0,-1)
	split.end_turn()
	check(split.h.materials.is_empty(),"materials reset each turn")
	var repeat := fight()
	repeat.play(0,-1)
	repeat.play(3,-1)
	check(repeat.h.materials.size()==1,"repeated material")
	var miss := fight()
	miss.body.weak = "fire"
	for i in 3:
		miss.play(0,-1)
	check(miss.h.materials.size()==3 and not miss.h.get("storm",false),"storm needs a weakness hit")
	var trapped := fight()
	trapped._cut(0)
	trapped.end_turn()
	trapped._cut(1)
	check(trapped.h.reap==0,"trophies on separate turns")

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.prologue = true
	boundaries()
	var novice := R.new()
	novice.start("execut",6)
	main.run = novice
	main._route()
	await settle("first-orders")
	check(novice.guest_offer()=="" and novice.orders.all(func(o): return not o.has("mode")),"quiet opening")
	novice.take_order(0)
	novice.advance()
	novice.visit(0)
	main._show(main._pack)
	await settle("focus")
	check(novice.bag.size()==12 and novice.order.packed==1 and not novice.order.has("focus"),"starter asks for a focus")
	press("Довериться уликам  ›")
	await settle("starter")
	check(novice.order.focus=="clues","focus chosen")
	novice.charms.append("storm_stone")
	main._show(main._pack)
	await settle("starter-combo")
	press("Сочетания карт  ›")
	await settle("chain-guide")
	main._dismiss_modal()
	press("Изменить состав")
	await settle("manual")
	check(novice.order.manual_pack and main.screen.has_meta("pack_scroll"),"manual editor")
	M.d.runs = 4
	M.d.explain = false
	for seed_value in [0,1,2]:
		var r := R.new()
		r.start("execut",seed_value)
		r.step = 2
		r.hunts = 1
		r.make_orders()
		main.run = restore(r)
		main._route()
		await settle("visitor-"+str(seed_value))
		var id := r.guest_offer()
		check(id == R.PACTS[seed_value],"offer is stable")
		var declined := restore(r)
		check(declined.answer_guest(false) and declined.pact=="" and restore(declined).guest_offer()=="","permanent refusal")
		press("Заключить сделку")
		await settle()
		r = restore(main.run)
		check(r.pact==id and not r.answer_guest(true),"one pact per run")
		main.run = r
		var ix := r.orders.find_custom(func(o): return o.has("mode"))
		check(ix>=0 and r.orders.any(func(o): return not o.has("mode")),"job choice")
		main._order_index = ix
		main._show(main._board)
		await settle("job-board")
		r.take_order(ix)
		r.advance()
		check(r.visit(0)=="" and r.visited()==0 and not r.encounter_pending(),"no trail")
		main._route()
		await settle("prepare-"+r.order.mode)
		press("Рывок" if r.order.mode=="chase" else "Высмотреть зверя")
		await settle("pack-"+r.order.mode)
		main.run = restore(r)
		main._route()
		await settle()
		check(main.current==main._pack and main.run.battle_cfg().pact==id,"resume prepared job")
		main._fight()
		await settle("fight-"+r.order.mode)
		check(main.battle.h.mode==r.order.mode,"objective in battle")
		check(main.battle.chv("power_first")==1 if r.order.mode=="chase" else main.battle.chv("guard_first")==8,"prep bonus")
	var combo := fight()
	main._battle_screen(combo,{"place":"pond"},func(_result): pass)
	combo.play(0,-1)
	combo.play(0,-1)
	main.bview._drain_events()
	main.bview._sync()
	await settle("storm-ready")
	combo.damage_preview(0,false,true)
	check(combo.h.materials.size()==2 and combo.trophies.is_empty(),"previews do not trigger storm")
	combo.play(0,-1)
	check(combo.h.storm and combo.h.power==2 and combo.hand.size()==4,"storm refund")
	check(combo.h.reap==0 and combo.h.new_loot==2,"no automatic reaping")
	combo.play(0,-2)
	main.bview._drain_events()
	main.bview._sync()
	await settle("chain")
	check(combo.trophies.size()==2 and combo.h.reap==12 and combo.h.block==5+B.REAP_GUARD+B.HAUL_GUARD,"storm into reaping and full haul")
	combo.h.double_body = true
	combo.streak = 0
	combo.last_target = -99
	check(combo.damage_preview(0,false,true)[-1]=="36","bonuses stack")
	combo.play(0,-1)
	check(combo.h.reap==0 and not combo.h.double_body,"strike consumes bonuses")
	check(combo.ev.filter(func(e): return e.t=="storm").size()==1,"storm once")
	await create_timer(0.65).timeout
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	main.queue_free()
	await create_timer(0.35).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
