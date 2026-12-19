extends SceneTree
## Does the trail matter, and does it stay a riddle? (PROMPT.md, "След остаётся загадкой")
##   godot --headless --path . -s tests/trail_sim.gd        (TROPHY_ORDERS = orders per class and district, default 96)
## The bot packs its satchel from the clues alone, in several ways, then fights the same order with the balanced bot:
##   blind   - no clue at all: a satchel for no one in particular;
##   first   - the order's free clue, read at face value (its first meaning);
##   likely1 - the free clue and one place (still dusk), every meaning weighed, the most likely guess packed;
##   likely2 - the same with two places (night: +1 to the beast's blows);
##   likely3 - the same with three places (dead of night: +2, and a tougher body);
##   predict - replay likely1 with the same bag and a voluntary family prediction;
##   truth   - the true monster, as a ceiling.
## Wanted (PROMPT.md: "бот, который собирает сумку по самой вероятной догадке, не должен выигрывать заметно чаще
## бота, который собирает по первой улике"): weighing every clue does a little better than the first clue, never
## much better (or the clues are too plain), never worse (or the trail is useless); packing blind is clearly worse;
## the truth is better than any guess (the trail stays a riddle); and the third place costs time, but is no wall.
## The fighting bot is honest here: it does not see through silhouettes.

const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const R = preload("res://game/run.gd")
const B = preload("res://game/battle.gd")
const Bot = preload("res://game/bot.gd")

const CLASSES := ["execut", "alch", "trap", "bind", "inq"]
const WAYS := ["blind", "first", "likely1", "likely2", "likely3", "truth"]
const EDGE := [0.0, 8.0]       # likely1 over first, in points of win rate
const BLIND_GAP := 5.0         # likely1 over blind
const DEAD_NIGHT := 12.0       # likely3 may fall this far behind likely1, no further

var failed := false
var predictions := {"wins":0,"hp":0,"n":0}
# How a careful reader fares after the free clue and 0..3 places: one family clearly ahead and right,
# one ahead and wrong, or a tie still open.
var reading := [{"solved":0,"misled":0,"open":0},{"solved":0,"misled":0,"open":0},{"solved":0,"misled":0,"open":0},{"solved":0,"misled":0,"open":0}]

func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", what)

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE", "1")
	D.load_all()
	M.load_meta()
	# a hunter some runs in: testimony may lie, every family is about
	M.d.runs = 3
	M.d.wins = 1
	# the fighting bot sees silhouettes as a player does
	Bot.honest = true
	var per := int(OS.get_environment("TROPHY_ORDERS")) if OS.has_environment("TROPHY_ORDERS") else 96
	var res := {}
	var guessed := {}
	for w in WAYS:
		res[w] = {"w": 0, "hp": 0.0, "n": 0}
		guessed[w] = {"fam": 0, "n": 0}
	for cls in CLASSES:
		for reg in 3:
			for k in per:
				var run := R.new()
				run.start(cls, 9000 + reg * 1000 + k * 7 + CLASSES.find(cls) * 31)
				run.first_run = false
				run.hunts = 2 + reg * 2
				run.step = _board_in(run, reg)
				run.make_orders()
				# Chases and vigils have no clue searches. Compare identical investigations.
				var investigations := run.orders.filter(func(o): return not o.has("mode"))
				var oi: int = run.orders.find(investigations[k % investigations.size()])
				_read(run, oi)
				for w in WAYS:
					var r := _one(run, oi, w, guessed[w])
					res[w].w += 1 if r.result == "win" else 0
					res[w].hp += r.hp
					res[w].n += 1
	print("\n%-8s %6s %7s %10s" % ["satchel", "win%", "hpLeft", "family ok"])
	var win := {}
	for w in WAYS:
		var a: Dictionary = res[w]
		win[w] = a.w * 100.0 / a.n
		var g: Dictionary = guessed[w]
		print("%-8s %6.1f %7.1f %9s" % [w, win[w], a.hp / a.n, ("%d%%" % (g.fam * 100 / g.n)) if g.n > 0 else "–"])
	print("\nreading   solved  misled  open")
	for v in 4:
		var t: Dictionary = reading[v]
		var n: int = t.solved + t.misled + t.open
		print("free+%d    %5.0f%%  %5.0f%%  %4.0f%%" % [v, 100.0*t.solved/n, 100.0*t.misled/n, 100.0*t.open/n])
	var edge: float = win.likely1 - win.first
	print("With prediction (same likely1 bag): %.1f%% won, %.1f HP left" % [100.0*predictions.wins/predictions.n, float(predictions.hp)/predictions.n])
	print("\nlikely1 over first: %+.1f points (wanted %d to %d)" % [edge, EDGE[0], EDGE[1]])
	check(edge > EDGE[0], "the trail is useless: weighing the clues gains %.1f points over the first clue" % edge)
	check(edge <= EDGE[1], "the clues are too plain: weighing them gains %.1f points over the first clue" % edge)
	check(win.likely1 - win.blind >= BLIND_GAP, "packing blind is nearly as good as reading the trail (%.1f vs %.1f)" % [win.blind, win.likely1])
	check(win.truth - win.likely1 >= 1.0, "a guess is as good as the truth: the trail is no riddle (%.1f vs %.1f)" % [win.likely1, win.truth])
	check(win.likely1 - win.likely3 <= DEAD_NIGHT, "the third place is never worth its time (%.1f vs %.1f)" % [win.likely3, win.likely1])
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)

## The reader trusts nothing blindly: each clue votes for every family it names (a part names its family),
## a trace a full vote, testimony 0.9. The family with the most votes, alone at the top, is the reading.
func _read(run, oi: int) -> void:
	var o: Dictionary = run.orders[oi]
	var truth: String = o.monster.body.fam
	for v in 4:
		var found := [o.free]
		# The third search goes to a track if one is left: at night it leads to the beast.
		var order := range(o.trail.size())
		if v >= 3:
			for i in range(2, o.trail.size()):
				if o.trail[i].has("night"):
					order.erase(i)
					order.insert(2, i)
					break
		for n in mini(v, order.size()):
			found.append(run.clue_at(o.trail[order[n]], n))
		var votes := {}
		for f in run.families_open():
			votes[f] = 0.0
		for cid in found:
			if cid == "" or not D.clues.clues.has(cid):
				continue
			var c: Dictionary = D.clues.clues[cid]
			var named := {}
			for p in c.points:
				named[p.trim_prefix("fam:").get_slice(".", 0)] = true
			for f in named:
				if votes.has(f):
					votes[f] += 1.0 if c.kind == "trace" else 0.9
		var top := -1.0
		var leaders := []
		for f in votes:
			if votes[f] > top + 0.01:
				top = votes[f]
				leaders = [f]
			elif absf(votes[f] - top) <= 0.01:
				leaders.append(f)
		if leaders.size() != 1:
			reading[v].open += 1
		elif leaders[0] == truth:
			reading[v].solved += 1
		else:
			reading[v].misled += 1

## A board in the given district of the plan.
func _board_in(run, reg: int) -> int:
	for i in R.PLAN.size():
		run.step = i
		if R.PLAN[i] == "board" and run.district() == reg:
			return i
	return 0

func _one(run, oi: int, way: String, guessed: Dictionary) -> Dictionary:
	# Resolve equal card scores with identical random tie-breakers for every strategy.
	seed(run.seed)
	run.take_order(oi)
	var o: Dictionary = run.order
	for t in o.trail:
		t.visited = false
	o.found = [o.free]
	var visits: int = {"blind": 0, "first": 0, "likely1": 1, "likely2": 2, "likely3": 3, "truth": 1}[way]
	for i in mini(visits, o.trail.size()):
		run.visit(i)
	var m: Dictionary = o.monster
	var bag: Dictionary
	var family := ""
	match way:
		"blind":
			bag = Bot.pack(run.arsenal, m, false)
		"truth":
			bag = Bot.pack(run.arsenal, m)
		_:
			var g := _guess(o.found if way != "first" else [o.free], run, way == "first")
			family = g.body.fam
			guessed.n += 1
			if g.body.fam == m.body.fam:
				guessed.fam += 1
			bag = Bot.pack(run.arsenal, g)
	run.bag = bag.bag
	run.reserve = bag.reserve
	var b := B.new()
	b.setup(run.battle_cfg())
	Bot.fight(b, "balanced")
	if way == "likely1":
		# Guesses outside the district are unavailable, so abstain in that case.
		run.predict(family)
		var saved: int = run.rng.state
		var trial := B.new()
		trial.setup(run.battle_cfg())
		Bot.fight(trial,"balanced")
		predictions.n += 1
		predictions.wins += int(trial.result == "win")
		predictions.hp += maxi(0,trial.h.hp)
		run.predict("")
		run.rng.state = saved
	return {"result": b.result, "hp": maxi(0, b.h.hp)}

## The monster the clues make most likely: every meaning of every clue is a vote; the district's families
## are the prior. Testimony counts a little less than a trace. "naive" takes the first meaning of the first clue.
func _guess(found: Array, run, naive: bool) -> Dictionary:
	var fam_votes := {}
	for f in R.REGION_FAMS[run.region()]:
		fam_votes[f] = 0.1
	var part_votes := {}
	for cid in found:
		if cid == "" or not D.clues.clues.has(cid):
			continue
		var c: Dictionary = D.clues.clues[cid]
		var pts: Array = c.points
		if naive:
			pts = pts.slice(0, 1)
		var wgt := (1.0 if c.kind == "trace" else 0.7) / pts.size()
		for p in pts:
			if p.begins_with("fam:"):
				var f: String = p.substr(4)
				fam_votes[f] = fam_votes.get(f, 0.0) + wgt
			else:
				part_votes[p] = part_votes.get(p, 0.0) + wgt
				var pf: String = p.split(".")[0]
				fam_votes[pf] = fam_votes.get(pf, 0.0) + wgt * 0.5
		if naive:
			break
	var fam := ""
	for f in fam_votes:
		# a great beast's own part says nothing about an ordinary body
		if not D.families.has(f) or D.families[f].get("boss", false):
			continue
		if fam == "" or fam_votes[f] > fam_votes[fam]:
			fam = f
	var keys := part_votes.keys()
	keys.sort_custom(func(a, c): return part_votes[a] > part_votes[c])
	var parts := []
	for key in keys.slice(0, 3):
		var fp: PackedStringArray = key.split(".")
		if D.families.has(fp[0]) and D.families[fp[0]].parts.has(fp[1]):
			parts.append(D.make_part(fp[0], fp[1]))
	return {"body": D.make_body(fam, "grown"), "parts": parts}
