extends SceneTree
## Scripted turns, both crossings, save/restore, and the hut after a defeat.
const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const B = preload("res://game/battle.gd")
const R = preload("res://game/run.gd")
var main
var failed := false

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE","1")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	verify.call_deferred()

func settle(label := "") -> void:
	for i in 12:
		await process_frame
	if label != "" and OS.has_environment("TROPHY_PATH_SHOTS"):
		await RenderingServer.frame_post_draw
		var folder := "res://build/path-check/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		root.get_texture().get_image().save_png(folder + str(root.size.x) + "-" + label + ".png")

func press(copy: String) -> void:
	for b in main.screen.find_children("*","Button",true,false):
		if b.text == copy and not b.disabled and b.is_visible_in_tree():
			b.pressed.emit()
			return
	check(false,"Missing " + copy)

func check_banner() -> void:
	var cue: Control = main.bview._banner
	check(cue.size.y <= 90,"combat notice fits two lines")
	for plaque in main.bview.mv._plaques.values():
		check(not plaque.visible or not plaque.get_global_rect().intersects(cue.get_global_rect()),"combat notice leaves targets visible")

func restore(r: R) -> R:
	var saved := R.new()
	saved.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	return saved

func setup_fight(hp: int, omen := "") -> B:
	var p := D.make_part("drowned","arms")
	if omen != "":
		p.omen = omen
	var m := {"body":D.make_body("drowned","grown"),"parts":[p,D.make_part("drowned","lungs")]}
	var b := B.new()
	var deck := ["uklon","sol","udar","sol","uklon","udar","bolt","uklon","udar","sol","udar","uklon"]
	b.setup({"cls":"trap","monster":m,"hp":hp,"max_hp":30,"contract":true,"bag":deck,"draw":deck.slice(0,5),"seed":91})
	return b

func check_rally() -> void:
	for reverse in [true,false]:
		var b := setup_fight(10)
		if reverse:
			b.play(1,0)
			b.play(0,-2)
		else:
			b.play(0,-2)
			b.play(0,0)
		check(b.h.power == 3 and b.hand.size() == 5 and b.h.double_body,"guard and weakness in either order")
		check(b.damage_preview(0,false,true)[-1]=="12" and b.h.double_body,"preview preserves doubled strike")
		b.play(0,-1)
		check(not b.h.double_body and b.body.hp == 58,"only next body strike doubles")
		b.play(0,0)
		b.play(0,-2)
		check(b.ev.filter(func(e): return e.t=="rally").size()==1,"once per fight")
	var high := setup_fight(11)
	high.play(0,-2)
	high.play(0,0)
	check(not high.h.get("rallied",false),"above threshold")
	var armored := setup_fight(10)
	armored.parts[0].armor = 10
	armored.play(0,-2)
	armored.play(0,0)
	check(not armored.h.get("rallied",false),"zero damage is not a weak hit")

func check_omens() -> void:
	for id in B.OMENS:
		var b := setup_fight(30,id)
		for i in B.DEADLINE:
			b.h.block = 80
			check(b.omen_live(),"countdown")
			if id == "knell" and i == 2:
				check(b.threat_preview().loss == 10 and b.omen_live(),"countdown in forecast")
			b.end_turn()
		check(not b.omen_live() and b.h.omen_fired,"curse resolves")
		if id == "knell":
			check(b.h.hp == 20,"knell ignores guard")
		elif id == "hunger":
			check(b.fer_extra == 4,"hunger")
		else:
			check(b.hand.size() == 3 and b.h.power == 2,"frost")
		b._cut(0)
		check(not b.h.get("omen_broken",false),"late cut earns no charm")
	var trap := setup_fight(30,"knell")
	trap.turn = 3
	trap.mturn = 2
	trap.parts[0].traps.append({"dmg":30})
	trap.end_turn()
	check(trap.h.omen_broken and trap.h.hp == 30,"trap can break curse at deadline")

func crossing(at: int) -> R:
	var r := R.new()
	r.start("execut",72)
	r.step = at
	r.hunts = 2 if at==5 else 4
	return r

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.explain = false
	M.d.prologue = true
	M.d.runs = 1
	check_rally()
	check_omens()
	for at in [5,11]:
		var ferry := crossing(at)
		ferry.gold = 0
		check(not ferry.travel("ferry") and ferry.node()=="fork","cannot overdraw")
		ferry.gold = ferry.ferry_price()
		check(ferry.travel("ferry") and ferry.gold == 0 and ferry.step == at+3 and ferry.node()=="board","ferry skips one job")
		check(not ferry.travel("ferry") and restore(ferry).region() == ("forest" if at==5 else "manor"),"ferry cannot repeat")
		var normal := crossing(at)
		check(normal.travel("road") and normal.node()=="road","high road")
		normal.gold = 200
		normal.choose(0)
		var resumed := restore(normal)
		check(not resumed.can_choose(0) and resumed.road_outcome.has("lines"),"spent event restored")
		var silver := resumed.gold
		resumed.choose(0)
		check(resumed.gold == silver,"no event farming")
		resumed.advance()
		check(resumed.step == at+1 and resumed.node()=="board","road returns to plan")
	main.run = crossing(5)
	main.run.gold = 64
	main._route()
	await settle("crossroads")
	press("На проклятую тропу")
	await settle("detour")
	var r := restore(main.run)
	check(r.detour and r.node()=="hunt" and r.order.omen == "knell","detour is saved")
	main.run = r
	main._show(main._pack)
	await settle("pack")
	main._fight()
	await settle("danger")
	check_banner()
	var b: B = main.battle
	check(b.omen_live() and not b.parts[b.omen_target()].silhouette,"danger remains visible")
	b._cut(b.omen_target())
	b.result = "win"
	r.finish_fight(b)
	var silver := r.gold
	r.finish_fight(b)
	check(r.gold==silver and r.omens_broken==1 and r.order.gift in r.charms,"one charm and reward")
	main.run = restore(r)
	main._route()
	await settle("prize")
	main.run.advance()
	check(main.run.node()=="board" and main.run.region()=="forest","detour ends at next board")
	main.run.result = "dead"
	main.run.end_run()
	main.run.end_run()
	check(int(M.d.ink)==2,"ink on defeat counted once")
	main._run_end()
	await settle()
	press("Дальше")
	await settle("loss")
	press("Тетрадь Игната · Чернила +2")
	await settle("book")
	press("Изучить · 1 чернил")
	await settle("learned")
	check(M.d.active_lesson=="shelter" and M.d.ink==1 and not M.study("shelter"),"lesson purchase, selection and cost")
	main._dismiss_modal()
	press("Снова в путь")
	await settle()
	check(main.run.cls=="execut" and main.run.lesson=="shelter" and main.run.step==0 and main.run.result=="","new hunt with purchased lesson")
	M.d.run = {}
	main.hub()
	await settle("hub")
	press("Тетрадь · 1")
	await settle()
	press("Изучить · 1 чернил")
	await settle()
	check(M.d.active_lesson=="remedy" and M.d.ink==0,"second lesson unlocked")
	var normal := R.new()
	normal.start("trap",4)
	normal.take_order(0)
	check(M.equip("shelter"),"switch free")
	var copy := restore(normal)
	check(copy.battle_cfg().hunt_fx.first_heal==2 and not copy.battle_cfg().hunt_fx.has("guard_first"),"saved build stays fixed")
	M.d.ink=10
	check(M.study("instinct") and M.study("instinct") and M.study("instinct") and not M.study("instinct"),"three ranks")
	var skilled := R.new()
	skilled.start("trap",3)
	skilled.take_order(0)
	check(skilled.battle_cfg().hunt_fx.weak_plus==3,"weakness rank applies")
	var daily := R.new()
	daily.start("trap",2,0,true)
	daily.result="dead"
	daily.end_run()
	check(daily.lesson=="" and M.d.ink==0,"daily isolated")
	var rally := setup_fight(9,"frost")
	main._battle_screen(rally,{"place":"pond"},func(_outcome): pass)
	await settle("last-stand")
	rally.play(0,-2)
	rally.play(0,0)
	main.bview._drain_events()
	main.bview._sync()
	await settle("rally")
	check_banner()
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
