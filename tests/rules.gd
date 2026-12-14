extends SceneTree
## Rules check and balance runs, headless:
##   godot --headless --path . -s tests/rules.gd          (TROPHY_N = fights per line, default 80)
## 1. The proof fight from PROMPT.md, turn by turn, with a fixed draw order - it pins the rules down.
## 2. Small rule checks (cover, onslaught, foreign material, regrowth, traps, reaction, carry).
## 3. Bots (greedy and cautious) fight hundreds of hunts; stats per class and per family.

const D = preload("res://game/data.gd")
const B = preload("res://game/battle.gd")
const Bot = preload("res://game/bot.gd")

var failed := false

func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", what)

func _initialize() -> void:
	D.load_all()
	proof_fight()
	proof_cautious()
	forecast_checks()
	rule_checks()
	simulate()
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)

const PROOF_BAG := ["sol", "sol", "sol", "krug", "bolt", "bolt", "tesak", "tesak", "udar", "udar", "uklon", "uklon"]

func proof_monster() -> Dictionary:
	var arms := D.make_part("drowned", "arms", {"hp": 15, "max": 15})
	var jaw := D.make_part("wolf", "jaw", {"hp": 19, "max": 19, "alien": true})
	var shells := D.make_part("drowned", "shells", {"hp": 8, "max": 8, "covers": 0, "silhouette": true})
	return {"body": D.make_body("drowned", "grown", {"hp": 50, "max": 50}), "parts": [arms, jaw, shells]}

func idx(b, id: String) -> int:
	for i in b.hand.size():
		if b.hand[i].id == id:
			return i
	return -1

func play(b, id: String, t: int) -> void:
	var ok: bool = b.play(idx(b, id), t)
	check(ok, "proof: could not play %s at %d (power %d, hand %s)" % [id, t, b.h.power, str(b.hand.map(func(c): return c.id))])

func hand_ids(b) -> Array:
	var a: Array = b.hand.map(func(c): return c.id)
	a.sort()
	return a

func sorted(a: Array) -> Array:
	var c := a.duplicate()
	c.sort()
	return c

func forecast_checks() -> void:
	var b := B.new()
	b.setup({"cls": "", "hp": 30, "monster": proof_monster(), "bag": PROOF_BAG, "seed": 1,
		"draw": ["tesak", "bolt", "uklon", "sol", "udar"], "belt": ["sol"]})
	var state := b.rng.state
	var events := b.ev.size()
	var salt := idx(b, "sol")
	var hidden := b.damage_preview(salt, false, false)
	check(hidden[-1] == "?" and hidden[2] == "?", "unknown body and silhouette")
	check(not b.threat_preview().has("loss"), "hidden effects stay hidden")
	b.parts[2].silhouette = false
	var seen := b.damage_preview(salt, false, true)
	check(seen[0] == "4" and seen[-1] == "8", "salt, weakness and cover")
	check(b.damage_preview(0, true, true) == seen, "vial preview")
	check(b.threat_preview().loss == 4, "incoming blow")
	check(b.h.hp == 30 and b.rng.state == state and b.ev.size() == events and not b.belt[0].used and b.hand.size() == 5, "forecast is read only")
	play(b, "uklon", -2)
	check(b.threat_preview().loss == 0, "guard prevents damage")
	play(b, "sol", 0)
	check(b.parts[0].hp == 15 - int(seen[0]), "forecast matches hit")
	check(b.damage_preview(idx(b, "tesak"), false, true).is_empty(), "unaffordable card")
	b.parts[0].fx.false_face = 1
	check(not b.threat_preview().has("loss"), "false face is not exposed")

## Greedy line: three trophies, health 12, the bleeding finishes it on turn 5.
func proof_fight() -> void:
	var b := B.new()
	b.setup({"cls": "", "hp": 30, "time": 1, "monster": proof_monster(), "bag": PROOF_BAG, "seed": 1,
		"draw": ["tesak", "bolt", "uklon", "sol", "udar",  "sol", "krug", "udar", "tesak",  "sol", "bolt", "uklon", "tesak", "sol",
			"sol", "udar", "udar", "krug", "uklon"]})
	# turn 1
	check(hand_ids(b) == sorted(["tesak", "bolt", "uklon", "sol", "udar"]), "proof t1 hand " + str(hand_ids(b)))
	check(b.intent_damage() == 5, "proof t1 intent: arms 4 + night 1, got %d" % b.intent_damage())
	play(b, "tesak", 1)
	play(b, "bolt", 1)
	check(b.parts[1].cut, "proof t1: jaw severed (10 + 10 vs 19)")
	b.end_turn()
	check(b.h.hp == 24 and b.body.hp == 47, "proof t1 result: hp %d (24), body %d (47)" % [b.h.hp, b.body.hp])
	# turn 2: the arms got through, one card fewer
	check(b.hand.size() == 4, "proof t2: four cards, got %d" % b.hand.size())
	play(b, "tesak", 2)
	check(b.parts[2].cut, "proof t2: shells severed")
	play(b, "krug", -2)
	b.end_turn()
	check(b.h.hp == 24 and b.body.hp == 41, "proof t2 result: hp %d (24), body %d (41)" % [b.h.hp, b.body.hp])
	# turn 3
	check(b.hand.size() == 5, "proof t3: five cards (the arms were blocked)")
	play(b, "sol", 0)
	play(b, "sol", 0)
	check(b.parts[0].cut, "proof t3: arms severed (8 + 10 vs 15)")
	play(b, "uklon", -2)
	check(b.intent_damage() == 12, "proof t3: agony 8 + ferocity 3 + night 1 = 12, got %d" % b.intent_damage())
	b.end_turn()
	check(b.h.hp == 17 and b.body.hp == 32, "proof t3 result: hp %d (17), body %d (32)" % [b.h.hp, b.body.hp])
	# turn 4
	check(hand_ids(b) == sorted(["sol", "udar", "udar", "krug", "uklon"]), "proof t4 hand " + str(hand_ids(b)))
	play(b, "krug", -2)
	play(b, "sol", -1)
	play(b, "udar", -1)
	check(b.body.hp == 16, "proof t4: body 16 before bleeding, got %d" % b.body.hp)
	b.end_turn()
	check(b.h.hp == 12 and b.body.hp == 7, "proof t4 result: hp %d (12), body %d (7)" % [b.h.hp, b.body.hp])
	# turn 5: nothing, the bleeding finishes it
	b.end_turn()
	check(b.result == "win" and b.h.hp == 12 and b.trophies.size() == 3, "proof t5: win, hp 12, three trophies (%s, %d, %d)" % [b.result, b.h.hp, b.trophies.size()])
	print("proof fight (greedy): ", b.result, ", hp ", b.h.hp, ", trophies ", b.trophies.size())

## Cautious line: on turn 3 two Salts into the body, a win on turn 4 with health 22 and two trophies.
func proof_cautious() -> void:
	var b := B.new()
	b.setup({"cls": "", "hp": 30, "time": 1, "monster": proof_monster(), "bag": PROOF_BAG, "seed": 1,
		"draw": ["tesak", "bolt", "uklon", "sol", "udar",  "sol", "krug", "udar", "tesak",  "sol", "bolt", "uklon", "tesak", "sol",
			"sol", "udar", "udar", "krug"]})
	play(b, "tesak", 1)
	play(b, "bolt", 1)
	b.end_turn()
	play(b, "tesak", 2)
	play(b, "krug", -2)
	b.end_turn()
	play(b, "sol", -1)
	play(b, "sol", -1)
	play(b, "uklon", -2)
	b.end_turn()
	check(b.body.hp == 17 and b.h.hp == 22, "cautious t3: body %d (17), hp %d (22)" % [b.body.hp, b.h.hp])
	check(b.hand.size() == 4, "cautious t4: the arms got 2 through, four cards (got %d)" % b.hand.size())
	play(b, "sol", -1)
	play(b, "udar", -1)
	play(b, "udar", -1)
	check(b.result == "win" and b.h.hp == 22 and b.trophies.size() == 2, "cautious: win on turn 4, hp 22, two trophies (%s %d %d)" % [b.result, b.h.hp, b.trophies.size()])
	print("proof fight (cautious): ", b.result, ", hp ", b.h.hp, ", trophies ", b.trophies.size())

func simple_monster(fam: String, pids: Array, body_hp := 60) -> Dictionary:
	var ps := []
	for pid in pids:
		ps.append(D.make_part(fam, pid))
	return {"body": D.make_body(fam, "grown", {"hp": body_hp, "max": body_hp}), "parts": ps}

func fight_with(cls: String, m: Dictionary, hand: Array, extra := {}) -> Object:
	var b := B.new()
	var cfg := {"cls": cls, "hp": 40, "monster": m, "bag": hand + ["uklon", "uklon", "uklon", "uklon", "uklon", "uklon", "uklon"], "seed": 3, "draw": hand.duplicate(), "belt": []}
	cfg.merge(extra, true)
	b.setup(cfg)
	return b

func rule_checks() -> void:
	# cover halves, foreign material does nothing and enrages
	var m := simple_monster("wolf", ["jaw", "scruff"])
	m.parts[1].covers = -1
	var b := fight_with("", m, ["udar", "kol", "udar", "udar", "udar"])
	b.play(idx(b, "udar"), -1)
	check(b.body.hp == 57, "cover: 6 halved to 3 on the body (body %d)" % b.body.hp)
	b.play(idx(b, "kol"), 0)
	check(b.parts[0].hp == 19 and b.fer_extra == 1, "foreign aspen on a wolf part: no damage, +1 ferocity")
	# onslaught: switching resets, a skill does not
	var b2 := fight_with("", simple_monster("drowned", ["arms", "tail"]), ["udar", "uklon", "udar", "udar", "udar"])
	b2.h.power = 9
	b2.play(idx(b2, "udar"), 1)
	b2.play(idx(b2, "uklon"), -2)
	b2.play(idx(b2, "udar"), 1)
	check(b2.parts[1].hp == 16 - 6 - 8, "onslaught: a skill between hits keeps it (tail %d)" % b2.parts[1].hp)
	b2.play(idx(b2, "udar"), 0)
	check(b2.parts[0].hp == 15 - 6, "onslaught: switching target resets it (arms %d)" % b2.parts[0].hp)
	# werewolf regrowth: three monster turns, weaker, no second trophy
	var b3 := fight_with("", simple_monster("wolf", ["nose", "throat"], 200), ["tesak", "udar", "uklon", "uklon", "uklon"])
	b3.play(idx(b3, "tesak"), 0)
	check(b3.parts[0].cut and b3.trophies.size() == 1, "wolf nose severed by a cleaver")
	for k in 3:
		b3.end_turn()
	check(not b3.parts[0].cut and b3.parts[0].regrown and b3.parts[0].max == 6, "nose regrew after three turns at 60%% (max %d)" % b3.parts[0].max)
	# trap springs before the blow and can cancel it
	var b4 := fight_with("trap", simple_monster("wolf", ["jaw"], 80), ["silok", "uklon", "uklon", "uklon", "uklon"])
	var hp0: int = b4.h.hp
	b4.play(idx(b4, "silok"), 0)
	b4.end_turn()
	check(b4.h.hp == hp0 and b4.parts[0].hp == 16, "snare: 3 damage, the jaw's bite is cancelled (hp %d, jaw %d)" % [b4.h.hp, b4.parts[0].hp])
	# alchemist reaction
	var b5 := fight_with("alch", simple_monster("witch", ["leg"], 80), ["sol", "bolt", "uklon", "uklon", "uklon"])
	b5.play(idx(b5, "sol"), 0)
	b5.play(idx(b5, "bolt"), 0)
	check(b5.parts[0].hp == 16 - 5 and b5.fer_extra == 1, "alchemist: silver is foreign to a witch, no reaction (leg %d)" % b5.parts[0].hp)
	var b6 := fight_with("alch", simple_monster("drowned", ["tail"], 80), ["sol", "udar", "uklon", "uklon", "uklon"])
	b6.parts[0].hp = 40
	b6.parts[0].max = 40
	b6.play(idx(b6, "sol"), 0)
	b6.play(idx(b6, "udar"), 0)
	check(b6.parts[0].hp == 40 - 8 - 8 - B.REACTION, "alchemist: salt then iron reacts for %d (tail %d)" % [B.REACTION, b6.parts[0].hp])
	# executioner carries power and keeps the onslaught across turns
	var b7 := fight_with("execut", simple_monster("drowned", ["tail"], 80), ["udar", "uklon", "uklon", "uklon", "uklon",  "udar", "uklon", "uklon", "uklon", "uklon"])
	b7.parts[0].hp = 60
	b7.parts[0].max = 60
	b7.play(idx(b7, "udar"), 0)
	b7.end_turn()
	check(b7.h.power == 5, "executioner: 2 unspent power carried (power %d)" % b7.h.power)
	b7.play(idx(b7, "udar"), 0)
	check(b7.parts[0].hp == 60 - 6 - 8, "executioner: onslaught kept into the next turn (tail %d)" % b7.parts[0].hp)

const FAMS := ["drowned", "wolf", "witch", "upyr", "spirit", "leshy", "dead", "swarm", "changeling", "imp",
	"rusalka", "vodyanoy", "bolotnik", "kikimora", "shishiga", "moroznik", "bannik", "poludnitsa", "mora", "domovoy"]
const CLASSES := ["execut", "alch", "trap", "bind", "inq"]
const PLACES := ["pond", "gat", "forest"]

func hunt(cls: String, fam: String, style: String, seed: int) -> Object:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var age: String = ["young", "grown", "grown", "old"][rng.randi() % 4]
	var native := 2 + rng.randi() % 2
	var foreign := rng.randi() % 2
	var m := D.make_monster(fam, age, native, foreign, rng)
	var arsenal: Array = D.classes[cls].arsenal
	var pk := Bot.pack(arsenal, m)
	var b := B.new()
	b.setup({"cls": cls, "monster": m, "bag": pk.bag, "reserve": pk.reserve, "time": rng.randi() % 3, "place": PLACES[rng.randi() % 3], "seed": seed})
	Bot.fight(b, style)
	return b

func simulate() -> void:
	var n := int(OS.get_environment("TROPHY_N")) if OS.has_environment("TROPHY_N") else 80
	print("\n%-8s %-8s %-8s %5s %5s %6s %6s %6s %6s" % ["class", "family", "bot", "win%", "fled", "turns", "troph", "hpLeft", "body%"])
	var per_class := {}
	var per_fam := {}   # "family/style" -> wins summed over classes; "class/family/style" -> wins
	for cls in CLASSES:
		for style in ["greedy", "cautious", "balanced"]:
			var agg := {"w": 0, "f": 0, "t": 0.0, "tr": 0.0, "hp": 0.0, "bd": 0.0, "big": 0.0, "n": 0}
			for fam in FAMS:
				var w := 0
				var fl := 0
				var turns := 0.0
				var tr := 0.0
				var hp := 0.0
				var bd := 0.0
				for s in n:
					var b = hunt(cls, fam, style, s * 31 + 7)
					if b.result == "":
						failed = true
						printerr("endless fight: ", cls, " ", fam, " seed ", s)
					if b.result == "win": w += 1
					if b.result == "fled": fl += 1
					turns += b.turn
					tr += b.trophies.size()
					hp += maxi(0, b.h.hp)
					bd += float(b.stats.body) / maxf(1.0, b.stats.body + b.stats.parts)
					agg.big += b.stats.big
				print("%-8s %-8s %-8s %5d %5d %6.1f %6.2f %6.1f %6.0f" % [cls, fam, style, w * 100 / n, fl * 100 / n, turns / n, tr / n, hp / n, bd * 100 / n])
				per_fam[fam + "/" + style] = per_fam.get(fam + "/" + style, 0) + w
				per_fam[cls + "/" + fam + "/" + style] = w * 100 / n
				agg.w += w; agg.f += fl; agg.t += turns; agg.tr += tr; agg.hp += hp; agg.bd += bd; agg.n += n
			per_class[cls + "/" + style] = agg
	print("\nper class (all families):")
	for k in per_class:
		var a: Dictionary = per_class[k]
		print("%-16s win %3d%%  turns %.1f  trophies %.2f  hp left %.1f  body share %.0f%%  hardest blow %.1f" % [k, a.w * 100 / a.n, a.t / a.n, a.tr / a.n, a.hp / a.n, a.bd * 100 / a.n, a.big / a.n])
	classes_differ(per_class)
	families_fair(per_fam, n)

## Every family is a fight worth having (PROMPT.md, "Главное решение каждого боя – жадность"), averaged over the classes:
## the greedy bot, who takes every part, wins 55-90% (greed costs, but is not suicide), the cautious one 85% or more.
## A single class may have a bad family, but never a hopeless one: the cautious bot wins at least 55% of it.
const GREEDY_WIN := [55, 90]
const CAUTIOUS_WIN := 85
const WORST_MATCH := 55

func families_fair(per_fam: Dictionary, n: int) -> void:
	print("\nper family (wins over all classes):")
	for fam in FAMS:
		var g: int = per_fam[fam + "/greedy"] * 100 / (n * CLASSES.size())
		var c: int = per_fam[fam + "/cautious"] * 100 / (n * CLASSES.size())
		print("%-11s greedy %3d%%  cautious %3d%%" % [fam, g, c])
		check(g >= GREEDY_WIN[0] and g <= GREEDY_WIN[1], "families: greedy wins %d%% against %s, want %d-%d%%" % [g, fam, GREEDY_WIN[0], GREEDY_WIN[1]])
		check(c >= CAUTIOUS_WIN, "families: cautious wins %d%% against %s, want %d%% or more" % [c, fam, CAUTIOUS_WIN])
		for cls in CLASSES:
			var one: int = per_fam[cls + "/" + fam + "/cautious"]
			check(one >= WORST_MATCH, "families: a cautious %s wins only %d%% against %s" % [cls, one, fam])
## The classes must fight differently, and the balanced bot must show it in numbers (PROMPT.md, "Классы охотника"):
## every class leads the field in the figure its combat rule is about, and every two classes are apart
## on at least one figure by a clear margin. Otherwise two classes share one rule under two names.
const SIGNATURE := {
	"execut": [["big", 1]],                  # the wind-up: one terrible blow
	"alch": [["tr", 1], ["bd", -1]],         # primes and bursts parts: most trophies, least into the body
	"trap": [["t", 1]],                      # plays on the beast's turn: the longest fights
	"bind": [["t", -1], ["hp", -1]],         # long, dangerous turns: the shortest fights, the least health left
	"inq": [["tr", -1], ["hp", 1]],          # patience: the fewest trophies, the most health kept
}
const APART := {"tr": 0.4, "t": 1.0, "bd": 0.10, "big": 3.0}

func classes_differ(per_class: Dictionary) -> void:
	var m := {}
	for cls in CLASSES:
		var a: Dictionary = per_class[cls + "/balanced"]
		m[cls] = {"tr": a.tr / a.n, "t": a.t / a.n, "bd": a.bd / a.n, "big": a.big / a.n, "hp": a.hp / a.n}
	for cls in SIGNATURE:
		for sig in SIGNATURE[cls]:
			var key: String = sig[0]
			var dir: int = sig[1]
			for other in CLASSES:
				if other != cls:
					check(dir * (m[cls][key] - m[other][key]) > 0, "classes: %s should have the %s %s, %s has %.2f against %.2f" % [cls, "most" if dir > 0 else "least", key, other, m[other][key], m[cls][key]])
	for i in CLASSES.size():
		for j in range(i + 1, CLASSES.size()):
			var a: String = CLASSES[i]
			var c: String = CLASSES[j]
			var apart := false
			for key in APART:
				if absf(m[a][key] - m[c][key]) >= APART[key]:
					apart = true
			check(apart, "classes: %s and %s fight alike (%s / %s)" % [a, c, str(m[a]), str(m[c])])
