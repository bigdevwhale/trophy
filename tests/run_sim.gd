extends SceneTree
## Whole runs played by the bot through run.gd: boards, trails, packing, fights, villages, roads and the great beast.
##   godot --headless --path . -s tests/run_sim.gd        (TROPHY_RUNS = runs per class, default 12; TROPHY_YEARS = difficulty)
## Set TROPHY_MASTERY to compare classes at a fixed rank, with the same profile and packing seed each trial.
## TROPHY_RAW=1 takes the same trophy for free whenever the bot would have paid for processing.
## Checks that every run ends (no crash, no endless loop) and prints how far each class gets.

const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const R = preload("res://game/run.gd")
const B = preload("res://game/battle.gd")
const Bot = preload("res://game/bot.gd")

var failed := false
var intro := OS.has_environment("TROPHY_FIRST")
var style := "cautious"

func play_run(cls: String, sd: int, years: int) -> Dictionary:
	var run := R.new()
	run.start(cls, sd, years)
	if not intro:
		run.first_run = false
		run.boss = run.pick_boss()
		run.step = 0
		run.make_orders()
	var guard := 0
	var regions := {}
	while run.result == "" and run.node() != "end" and guard < 200:
		guard += 1
		regions[run.region()] = true
		match run.node():
			"board":
				if run.guest_offer() != "":
					run.answer_guest(not OS.has_environment("TROPHY_DECLINE"))
				# the best-paid order the bot can read
				var best := 0
				var rich := run.hp >= run.max_hp * 0.7
				for i in run.orders.size():
					var better: bool = int(run.orders[i].pay) > int(run.orders[best].pay)
					if better == rich and int(run.orders[i].pay) != int(run.orders[best].pay):
						best = i
				run.take_order(best)
				run.advance()
			"hunt", "boss":
				if run.node() == "boss":
					run.boss_order()
				elif run.order.has("mode"):
					run.prepare("rush" if run.order.mode == "chase" else "scout")
				else:
					for i in (1 if intro else run.order.trail.size()):
						run.visit(i)
						if run.encounter_pending():
							run.decide(-1)
				var pk := Bot.pack_by_clues(run) if intro else Bot.pack(run.arsenal, run.battle_monster())
				run.bag = pk.bag
				run.reserve = pk.reserve
				var b := B.new()
				b.setup(run.battle_cfg())
				Bot.fight(b, style)
				if OS.has_environment("TROPHY_TRACE"):
					print("  ", cls, " ", run.node(), " ", run.order.fam, "/", run.order.age, " hp ", run.hp, " -> ", b.h.hp, " turns ", b.turn, " ", b.result)
				if b.result == "":
					failed = true
					printerr("endless fight in run: ", cls, " seed ", sd)
					b.result = "fled"
				run.finish_fight(b)
				if run.result == "":
					# keep one card from the reward
					var ch: Array = run.reward_choices()
					if not ch.is_empty():
						run.arsenal.append(ch[0])
					run.advance()
			"village":
				if run.village_tale() != "":
					run.answer_tale(sd % 2 == 0)
				# sell everything but one, heal, buy a charm if rich
				while run.trophies.size() > 1:
					run.sell(0)
				if run.trophies.size() == 1 and run.gold >= run.process_price() and run.cls in ["execut", "alch", "bind"]:
					if OS.has_environment("TROPHY_RAW"):
						run.take_raw(0)
					else:
						run.process(0)
				while run.hp < run.max_hp - 6 and run.heal():
					pass
				if run.gold >= run.charm_price() + 20:
					var cid := run.random_charm(false)
					if cid != "":
						run.gold -= run.charm_price()
						run.gain_charm(cid)
				run.advance()
			"fork":
				var path := OS.get_environment("TROPHY_PATH")
				if not run.travel(path):
					run.travel("road")
			"road":
				if run.event == "":
					run.event = run.pick_event()
				var pick := 0
				for i in D.events[run.event].choices.size():
					if run.can_choose(i):
						pick = i
						break
				run.choose(pick)
				run.advance()
	if guard >= 200:
		failed = true
		printerr("run did not end: ", cls, " seed ", sd)
	return {"result": run.result, "hunts": run.hunts, "regions": regions.size(), "boss": run.boss, "charms": run.charms.size(), "hp": run.hp}

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE", "1")
	D.load_all()
	M.load_meta()
	M.d.runs = 5
	M.d.beaten = ["miller", "vozhak", "matka"]
	var n := int(OS.get_environment("TROPHY_RUNS")) if OS.has_environment("TROPHY_RUNS") else 12
	var years := int(OS.get_environment("TROPHY_YEARS")) if OS.has_environment("TROPHY_YEARS") else 0
	if intro:
		Bot.honest = true
		for tactic in ["balanced","greedy","cautious"]:
			style = tactic
			var wins := 0
			var reached := 0
			for cls in ["execut","alch","trap"]:
				for k in n:
					seed(73297+k)
					M.load_meta()
					var r := play_run(cls,900+k*37,0)
					wins += int(r.result == "won")
					reached += int(r.hunts == 3)
			print("%s: %d started, %d reached Miller, %d won" % [style,3*n,reached,wins])
		quit(1 if failed else 0)
		return
	var profile := M.d.duplicate(true)
	var fixed := OS.has_environment("TROPHY_MASTERY")
	if fixed:
		print("Fixed mastery %s, year %d, %d runs per class" % [OS.get_environment("TROPHY_MASTERY"),years,n])
	print("%-8s %5s %6s %7s %7s" % ["class", "won%", "hunts", "region", "charms"])
	for cls in ["execut", "alch", "trap", "bind", "inq"]:
		var won := 0
		var hunts := 0.0
		var reg := 0.0
		var chs := 0.0
		var bosses := {}
		for k in n:
			if fixed:
				M.d = profile.duplicate(true)
				M.d.mastery[cls] = int(OS.get_environment("TROPHY_MASTERY"))
				seed(73297+k)
			var r := play_run(cls, 1000 + k * 37, years)
			if r.result == "won":
				won += 1
				bosses[r.boss] = int(bosses.get(r.boss, 0)) + 1
			hunts += r.hunts
			reg += r.regions
			chs += r.charms
		print("%-8s %5.1f %6.1f %7.1f %7.1f  beasts down: %s" % [cls, won * 100.0 / n, hunts / n, reg / n, chs / n, str(bosses)])
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
