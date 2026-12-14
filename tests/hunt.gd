extends SceneTree
## Regression checks for the hunt, including a save on either side of an encounter.
const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const R = preload("res://game/run.gd")
const B = preload("res://game/battle.gd")

var failed := false
var main

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE","1")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	verify.call_deferred()

func reload_run(run):
	var restored := R.new()
	restored.from_dict(JSON.parse_string(JSON.stringify(run.to_dict())))
	return restored

func settle(label := "") -> void:
	for i in 12:
		await process_frame
	if label != "" and OS.has_environment("TROPHY_HUNT_SHOTS"):
		await RenderingServer.frame_post_draw
		var path := "res://build/hunt-check/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
		root.get_texture().get_image().save_png(path + str(root.size.x) + "-" + label + ".png")

func press(caption: String) -> void:
	for b in main.screen.find_children("*","Button",true,false):
		if b.text == caption and not b.disabled:
			b.pressed.emit()
			return
	check(false, "Missing button " + caption)

func verify_bounties() -> void:
	var m := {"body":D.make_body("drowned","grown"),"parts":[D.make_part("drowned","arms"),D.make_part("drowned","lungs")]}
	var b := B.new()
	b.setup({"monster":m,"contract":true,"hp":12,"max_hp":30,"cls":"trap","bag":D.classes.execut.arsenal,
		"charms":["raven_feather","mill_mirror","wolf_beads"]})
	b._cut(0)
	check(not b.full_haul() and b.h.hp == 12, "one part is not a full haul")
	var c = b.clone()
	check(c._hit(1,3,"",{}).dmg == 5,"beads use previous trophies")
	b._cut(1)
	check(b.full_haul() and b.h.hp == 16 and b.h.block == 4,"last trophy protects and heals")
	b._revive_one(0.6,"brood")
	b._cut(0)
	check(b.h.hp == 16 and b.h.block == 4 and b.trophies.size() == 2,"no second haul on regrowth")
	check(b._hit(-1,5,"",{}).dmg == 7 and b.h.block == 4,"mirror keeps guard")
	b.end_turn()
	check(b.h.power == 4 and b.hand.size() == 6,"one feather bonus for multiple trophies")
	b.h.block = 20
	b.end_turn()
	check(b.h.power == 3 and b.hand.size() == 5,"feather expires")
	var mutated := B.new()
	mutated.setup({"monster":m,"hp":15,"max_hp":30})
	mutated.parts[0].mutation = "bark"
	mutated.parts[1].mutation = "sap"
	mutated._cut(0)
	mutated._cut(1)
	check(mutated.h.hp == 15+B.SAP_HEAL and mutated.h.block == B.BARK_GUARD,"mutation prizes")
	var trapped := B.new()
	trapped.setup({"monster":m,"cls":"trap","contract":true})
	trapped._cut(1)
	trapped.parts[0].traps.append({"dmg":30})
	trapped.end_turn()
	check(trapped.full_haul() and trapped.h.block == B.HAUL_GUARD,"trap guard survives the turn boundary")

func verify_prediction() -> void:
	main._tut = {}
	main._pro_trail()
	await settle()
	press("Колодец")
	await settle("well-choice")
	press("Утопленники")
	await settle("well-answer")
	check(main._tut.guess == "drowned","opening guess")
	main._pro_fight(["udar","udar","udar","tesak","tesak","uklon","uklon","uklon","krug","sol","sol","sol"])
	await settle()
	check(main.battle.h.power == 4,"opening guess grants power")
	var r := R.new()
	r.start("execut",96)
	main.run = r
	main._show(main._board)
	await settle("prizes")
	check(r.orders[0].prize != r.orders[1].prize, "choice of prizes")
	r.take_order(0)
	r.advance()
	check(not r.predict("drowned"),"must inspect at least one place")
	r.visit(0)
	main._show(main._trail)
	await settle("guess")
	press("Чей след?")
	await settle("prediction")
	press("Утопленники")
	await settle()
	check(reload_run(r).order.get("prediction","") == "drowned","prediction saved")
	check(r.predict("witch") and r.battle_cfg().hunt_fx.draw_first == -1,"wrong guess costs a card")
	check(r.predict("") and r.hunt_fx().is_empty() and r.battle_cfg().hunt_fx.is_empty(),"withdraw guess")
	check(r.predict("drowned") and r.hunt_fx().is_empty(),"no feedback until combat")
	r.order.trail[0].lie = true
	r.order.trail[0].clue = "f_wi3"
	r.order.found[1] = "f_wi3"
	main._show(main._pack)
	await settle("guess-pack")
	main._fight()
	await settle("guess-fight")
	var b = main.battle
	check(b.h.power == 4 and b.chv("reveal_start") == 1 and b.parts.any(func(p): return not p.silhouette),"correct guess")
	for i in b.parts.size():
		b._cut(i)
	main.bview._drain_events()
	main.bview._sync()
	await settle("full-fight")
	var mv = main.bview.mv
	check(mv._trophy_row.get_rect().end.x <= mv._plaques[-1].position.x,"trophy counter clears body")
	b.result = "win"
	var cash := r.gold
	r.finish_fight(b)
	check(r.gold == cash + int(r.order.pay) + R.FULL_PAY + R.EXPOSE_PAY, "stack prediction and full haul pay")
	main.run = reload_run(r)
	main._route()
	await settle("haul")
	check(main.run.charms == [r.order.prize] and main.run.gold == r.gold,"reward restored once")
	r.advance()
	check(r.orders.all(func(o): return not o.has("prize")), "only one bounty charm per run")
	r.hunts = 2
	r.step = 5
	r.make_orders()
	r.take_order(0)
	r.advance()
	r.visit(0)
	r.decide(-1)
	main.run = reload_run(r)
	main._show(main._trail)
	await settle("mutation")
	var trial := B.new()
	trial.setup(main.run.battle_cfg())
	check(trial.parts.any(func(p): return p.has("mutation") and not p.silhouette),"mutation revealed after search")
	M.load_meta()
	M.d.explain = false

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.explain = false
	verify_bounties()
	await verify_prediction()
	var intro := R.new()
	intro.start("execut",41)
	intro.boss_order()
	check(intro.order.monster.body.hp == 100 and intro.order.monster.parts.size() == 4, "intro Miller")
	check(not intro.battle_monster().parts[2].silhouette and intro.battle_cfg().time == 0,"millstone visible at dusk")
	check(intro.available_rumors() == ["dr_arms","dr_shells","dr_hair"],"no redundant rumours")
	intro.first_run = false
	intro.boss_order()
	check(intro.order.monster.body.hp == 150 and intro.order.monster.parts.size() == 5 and intro.battle_cfg().time == 1, "full Miller")
	M.d.first_offer = "kept"
	M.d.kept_trophy = ["drowned","lungs"]
	var kept := R.new()
	kept.start("trap",4)
	check(kept.trophies[0].pid == "lungs","inherit the kept trophy")
	M.d.first_offer = "sold"
	var r := R.new()
	r.start("execut",72)
	check(r.gold == 40,"inherit payment")
	r.hunts = 1
	r.step = 2
	r.make_orders()
	var marked := r.orders.filter(func(o): return o.has("relic"))
	check(marked.size() == 1, "one rare contract")
	main.run = r
	main._order_index = r.orders.find(marked[0])
	main._show(main._board)
	await settle("board")
	r.take_order(main._order_index)
	r.advance()
	main._show(main._trail)
	await settle("first")
	r.visit(0)
	check(r.encounter_pending() and r.hunt_fx().is_empty(),"first search")
	r = reload_run(r)
	for id in D.encounters:
		for i in [-1,0,1]:
			var trial = reload_run(r)
			trial.order.encounter = id
			check(trial.decide(i) and not trial.decide(i),"single encounter decision " + id)
			check(not reload_run(trial).encounter_pending(),"decision saved")
	r.order.encounter = "twins"
	r.hp = 3
	check(not r.decide(1) and r.hp == 3,"cannot spend last HP")
	r.hp = r.max_hp
	main.run = r
	main._show(main._trail)
	await settle("meet")
	press("Протянуть ладонь")
	await settle("map")
	check(r.hp == r.max_hp - 3 and not r.encounter_pending(), "encounter through UI")
	press("Разбор улики")
	await settle("clue-detail")
	check(main._modal_root != null and r.visited()==1,"details keep the current search")
	main._dismiss_modal()
	press("→")
	await settle()
	check(main._clue_index == 1 and r.visited() == 1, "browsing clues does not spend a search")
	press("←")
	await settle()
	r.visit(1)
	main._show(main._trail)
	await settle("night")
	r.visit(2)
	main._show(main._trail)
	await settle("last")
	var places: Array = r.order.trail.map(func(t): return D.clues.places[t.place].ru)
	var pins = main.screen.find_children("*","Button",true,false).filter(func(b): return b.text in places)
	check(pins.size() == places.size() and pins.all(func(b): return b.disabled),"out of searches")
	M.d.lang = "en"
	main._show(main._trail)
	await settle("last-en")
	M.d.lang = "ru"
	var fx := r.hunt_fx()
	var power := int(fx.power_first)
	var shield := int(fx.get("guard_first",0))
	check(power + shield / R.SEARCH_GUARD == 3, "second and third search")
	r = reload_run(r)
	main.run = r
	main._show(main._pack)
	await settle("pack")
	var b := B.new()
	b.setup(r.battle_cfg())
	check(b.h.power == 3 + power and b.h.block == shield + int(b.place.get("start_block",0)), "opening bonuses")
	var idx := b.parts.find_custom(func(p): return p.has("relic"))
	check(idx >= 0 and not b.parts[idx].silhouette, "rare target")
	b._cut(idx)
	b.result = "win"
	r.finish_fight(b)
	var relic: String = r.trophies[0].relic
	check(r.trophy_price(r.trophies[0]) == 2*r.trophy_price({"fam":b.parts[idx].fam,"pid":b.parts[idx].id}),"rare price")
	main.run = reload_run(r)
	main._route()
	await settle("reward")
	press("Пропустить карту")
	await settle()
	check(reload_run(main.run).order.reward.has("choice"),"reward saved")
	main.run.advance()
	main._open = "buyer"
	main._show(main._village)
	await settle("buyer")
	press("Сделать оберег бесплатно")
	await settle()
	check(relic in main.run.charms and main.run.trophies.is_empty(), "relic consumed once")
	check(not main.run.bind_relic(0),"no double claim")
	for id in D.relics:
		var trial := B.new()
		trial.setup({"monster":intro.battle_monster(),"charms":[id]})
		for k in D.relics[id].fx:
			check(trial.chv(k) == int(D.relics[id].fx[k]), "relic applied " + id)
	M.d.runs = 4
	M.d.sold = [["drowned","arms"]]
	var returned := R.new()
	returned.start("execut",47)
	for i in 50:
		var offers := returned.orders.filter(func(o): return o.monster.parts.any(func(p): return p.get("brand","") == "own"))
		if offers.size() > 0:
			returned.take_order(returned.orders.find(offers[0]))
			break
		returned.make_orders()
	check(not returned.order.is_empty(), "sold trophy can return")
	var fight := B.new()
	fight.setup(returned.battle_cfg())
	var own := fight.parts.find_custom(func(p): return p.get("brand","") == "own")
	check(fight.parts[own].hp == D.make_part("drowned","arms").hp + R.BRAND_HP,"stronger brand")
	fight._cut(own)
	fight.result = "win"
	var gold := returned.gold
	returned.finish_fight(fight)
	check(M.d.sold.is_empty() and returned.gold == gold + int(returned.order.pay) + R.RECLAIM,"brand redeemed")
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
