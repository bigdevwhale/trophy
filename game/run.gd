extends RefCounted
## One run: three districts (marshes, black forest, manors), each with its hunts, a road and a village; then the great beast.

const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const B = preload("res://game/battle.gd")

const PLAN := ["board", "hunt", "board", "hunt", "village", "road",
	"board", "hunt", "board", "hunt", "village", "road",
	"board", "hunt", "board", "hunt", "board", "hunt", "village", "boss"]
## The first run is short: one district, the Miller.
const PLAN_FIRST := ["board", "hunt", "board", "hunt", "village", "board", "hunt", "village", "boss"]
const REGIONS := ["swamp", "forest", "manor"]
const REGION_FAMS := {
	"swamp": ["drowned", "witch", "upyr", "swarm", "rusalka", "vodyanoy", "bolotnik"],
	"forest": ["wolf", "leshy", "swarm", "changeling", "kikimora", "shishiga", "moroznik"],
	"manor": ["spirit", "dead", "upyr", "imp", "witch", "bannik", "poludnitsa", "mora", "domovoy"]}
const REGION_PLACES := {"swamp": ["pond", "gat", "torf"], "forest": ["forest", "burelom", "ovrag"], "manor": ["hall", "pogost", "chapel"]}
const BAG := 12
const REST := 20             # percent of maximum health back after every hunt (the first run)
const REST_LATER := 20       # later runs: a fifth of max health comes back (less from year 10 on)
const RESERVE := 2
const RECLAIM := 15
const BRAND_HP := 4
const SEARCH_POWER := 1
const SEARCH_GUARD := 8
const WIDE := 0.9            # odds a clue is drawn from the signs that fit several families
const FULL_PAY := 15
const EXPOSE_PAY := 15
const HUNT_FX := ["power_first", "guard_first", "draw_first", "reveal_start", "weak_plus", "part_plus"]
const PLACES := ["pond", "gat", "forest"]
var boss := "miller"
var charms: Array = []       # charm ids carried this run
var rumors_bought := 0
var events_seen: Array = []
var ascension := 0           # "Глухие годы": difficulty level of this run
var daily := false
var sewn: Array = []         # the Conjurer's sewn-on trophies: card ids played free once a fight
var event := ""              # the road event waiting on the road node
var detour := false
var road_outcome := {}
var lesson := ""
var rank_level := 0
var omens_broken := 0
var ink_earned := 0
var settled := false
var pact := ""
var guest_seen := false
var tale := {}
const TALE_PAY := 20
const TALE_GUARD := 8
const PACTS := ["ember","mirror","bone"]
var sold_run := 0
var rested := 0

var cls := "execut"
var seed := 1
var rng := RandomNumberGenerator.new()
var hp := 30
var max_hp := 30
var gold := 0
var arsenal: Array = []
var bag: Array = []
var reserve: Array = []
var trophies: Array = []     # {fam, pid, brand: "" | "own" | "alien"}
var step := 0
var hunts := 0
var orders: Array = []
var order := {}              # the hunt in progress: {fam, age, place, pay, monster, trail, found, free}
var rumors: Array = []
var result := ""             # "", "won", "dead"
var first_run := true
var log: Array = []          # per fight: [result, turns, trophies, hp]

func start(c: String, s: int, years := 0, is_daily := false) -> void:
	D.load_all()
	cls = c
	seed = s
	rng.seed = s
	ascension = years
	daily = is_daily
	if not daily:
		lesson = M.d.get("active_lesson","")
		rank_level = M.rank_of(lesson)
	max_hp = int(D.classes[cls].hp)
	gold = 20
	# mastery: 2 – +10 silver, 4 – +3 health, 6 – a charm to start with
	var ms := M.mastery(cls)
	if ms >= 2:
		gold += 10
	if ms >= 4:
		max_hp += 3
	if ascension >= 1:
		max_hp -= 3
	if ascension >= 3:
		gold = maxi(0, gold - 15)
	hp = max_hp
	if ascension >= 6:
		hp = max_hp - 5
	arsenal = D.classes[cls].arsenal.duplicate()
	if ascension >= 8:
		arsenal.append("porcha")
	if ms >= 6:
		gain_charm(random_charm(false))
	first_run = int(M.d.get("runs", 0)) == 0
	if first_run and not daily:
		gold += int(M.d.get("first_bonus",0))
		if M.d.get("first_offer","") == "sold":
			gold += 20
		elif M.d.get("first_offer","") == "kept":
			var kept: Array = M.d.get("kept_trophy", ["drowned", "arms"])
			trophies.append({"fam": kept[0], "pid": kept[1], "brand": ""})
	step = 0
	boss = pick_boss()
	make_orders()

func plan() -> Array:
	return PLAN_FIRST if first_run else PLAN

## Which district the plan is in: a district ends with its road (or the beast).
func region() -> String:
	if first_run:
		return "swamp"
	var n := 0
	for i in mini(step, PLAN.size()):
		if PLAN[i] == "road":
			n += 1
	return REGIONS[mini(n, 2)]

func district() -> int:
	return REGIONS.find(region())

## One visitor, even when both crossings were skipped by ferry. No extra RNG rolls.
func guest_offer() -> String:
	if guest_seen or first_run or daily or node() != "board":
		return ""
	if step != [2,8,14][posmod(seed / 7,3)]:
		return ""
	return PACTS[posmod(seed,PACTS.size())]

func answer_guest(accept: bool) -> bool:
	var offer := guest_offer()
	if offer == "":
		return false
	guest_seen = true
	pact = offer if accept else ""
	return true

func village_tale() -> String:
	if daily or first_run or not tale.is_empty() or step != 4 or node() != "village":
		return ""
	return D.rivals.keys()[posmod(seed / 11, D.rivals.size())]

func answer_tale(help: bool) -> bool:
	var id := village_tale()
	if id == "":
		return false
	tale = {"id":id,"help":help}
	if not help:
		gold += TALE_PAY
	return true

## The great beast waits at the end: the first run always meets the Miller.
func pick_boss() -> String:
	if first_run:
		return "miller"
	var open: Array = M.bosses_open()
	var r := RandomNumberGenerator.new()
	r.seed = seed * 101 + 5
	return open[r.randi() % open.size()]

func node() -> String:
	var pl := plan()
	if step < pl.size() and pl[step] == "road":
		if detour:
			return "hunt"
		if event == "":
			return "fork"
	return pl[step] if step < pl.size() else "end"

func advance() -> void:
	detour = false
	event = ""
	road_outcome = {}
	step += 1
	if node() == "board":
		make_orders()

# ---------------------------------------------------------------- charms

func charm_fx(k: String) -> int:
	var n := 0
	for cid in charms:
		n += int(D.charms.get(cid, {}).get("fx", {}).get(k, 0))
	return n

func random_charm(rare: bool) -> String:
	var pool: Array = D.charms.keys().filter(func(c): return not c in charms and int(D.charms[c].get("rare", 0)) == int(rare))
	if pool.is_empty():
		return ""
	# Until the hunter owns a combo charm, the first ordinary charm offered is one of them: otherwise most runs never meet storm, reap or rally.
	if not rare and not charms.any(func(c): return c in COMBO_CHARMS.values()):
		var combo := pool.filter(func(c): return c in COMBO_CHARMS.values())
		if not combo.is_empty():
			return combo[rng.randi() % combo.size()]
	return pool[rng.randi() % pool.size()]

func gain_charm(cid: String) -> void:
	if cid == "" or cid in charms:
		return
	charms.append(cid)
	var mh := int(D.charms[cid].fx.get("max_hp", 0))
	max_hp = maxi(10, max_hp + mh)
	hp = clampi(hp + maxi(0, mh), 1, max_hp)
	var seen: Array = M.d.get("charms_seen", [])
	if not cid in seen:
		seen.append(cid)
		M.d.charms_seen = seen

func charm_price() -> int:
	return int(round(38 * (1.0 - charm_fx("shop_off") / 100.0)))

# ---------------------------------------------------------------- the road

func ferry_price() -> int:
	return 28 + posmod(seed + 11 * step, 17)

func road_omen() -> String:
	return B.OMENS[posmod(seed + district(),B.OMENS.size())]

## A detour occupies the crossing itself. The ferry bypasses one board/hunt pair.
func travel(path: String) -> bool:
	if node() != "fork":
		return false
	match path:
		"road":
			event = pick_event()
		"ferry":
			if gold < ferry_price():
				return false
			gold -= ferry_price()
			step += 2
			advance()
		"detour":
			make_orders()
			var i := orders.size()-1
			_mark_omen(orders[i],road_omen())
			take_order(i)
			detour = true
		_:
			return false
	return true

func pick_event() -> String:
	var reg := region()
	var pool: Array = D.events.keys().filter(func(e): return D.events[e].get("region", "") in ["", reg] and not e in events_seen)
	if pool.is_empty():
		pool = D.events.keys()
	var e: String = pool[rng.randi() % pool.size()]
	events_seen.append(e)
	return e

func can_choose(ci: int) -> bool:
	if not road_outcome.is_empty() or not D.events.has(event) or ci < 0 or ci >= D.events[event].choices.size():
		return false
	var fx: Dictionary = D.events[event].choices[ci].fx
	return gold >= int(fx.get("need_gold", 0))

## Applies a road choice; returns what happened as lines for the screen: [[ru, en], ...].
func choose(ci: int) -> Array:
	if not can_choose(ci):
		return road_outcome.get("lines",[])
	var fx: Dictionary = D.events[event].choices[ci].fx
	var lines := []
	var failed := fx.has("chance") and rng.randf() > float(fx.chance)
	if failed:
		lines.append(["Не вышло.", "It went wrong."])
		fx = fx.get("fail", {})
		lines.append_array(apply_fx(fx))
	else:
		lines = apply_fx(fx)
	road_outcome = {"lines":lines,"choice":ci,"failed":failed,"effects":fx.keys()}
	return lines

func apply_fx(fx: Dictionary) -> Array:
	var out := []
	if fx.has("gold"):
		gold = maxi(0, gold + int(fx.gold))
		out.append(["%+d серебра" % int(fx.gold), "%+d silver" % int(fx.gold)])
	if fx.has("max_hp"):
		max_hp = maxi(10, max_hp + int(fx.max_hp))
		hp = mini(hp, max_hp)
		out.append(["%+d к здоровью" % int(fx.max_hp), "%+d maximum health" % int(fx.max_hp)])
	if fx.has("hp"):
		hp = clampi(hp + int(fx.hp), 1, max_hp)
		out.append(["%+d здоровья" % int(fx.hp), "%+d health" % int(fx.hp)])
	if fx.has("heal"):
		hp = mini(max_hp, hp + int(fx.heal))
		out.append(["+%d здоровья" % int(fx.heal), "+%d health" % int(fx.heal)])
	if fx.has("card"):
		var id: String = fx.card
		if id in ["class", "common"]:
			var pool: Array = D.cards.keys().filter(func(c): return D.cards[c].get("pool", "") == (cls if id == "class" else "common"))
			id = pool[rng.randi() % pool.size()] if not pool.is_empty() else "udar"
		arsenal.append(id)
		out.append(["Новая карта: " + D.card(id).ru, "New card: " + D.card(id).en])
	if fx.has("curse"):
		for k in int(fx.curse):
			arsenal.append("porcha")
		out.append(["Порча в арсенале", "A hex in your arsenal"])
	if fx.has("remove"):
		var idx := -1
		if fx.remove == "curse":
			idx = arsenal.find("porcha")
		if idx < 0:
			for b in ["uklon", "udar"]:
				if idx < 0 and arsenal.count(b) > 1:
					idx = arsenal.find(b)
		if idx >= 0:
			var gone: String = arsenal[idx]
			arsenal.remove_at(idx)
			out.append(["Убрана карта: " + D.card(gone).ru, "Card removed: " + D.card(gone).en])
	if fx.has("charm"):
		var cid: String = fx.charm if fx.charm != "random" else random_charm(false)
		if cid != "" and not cid in charms:
			gain_charm(cid)
			out.append(["Оберег: " + D.charms[cid].ru, "Charm: " + D.charms[cid].en])
	if fx.has("trophy"):
		var fams := families_open()
		var f: String = fams[rng.randi() % fams.size()]
		var ps: Array = D.families[f].parts.keys()
		var pid: String = ps[rng.randi() % ps.size()]
		trophies.append({"fam": f, "pid": pid, "brand": ""})
		M.know_part(f, pid)
		out.append(["Трофей: " + D.families[f].parts[pid].ru, "Trophy: " + D.families[f].parts[pid].en])
	if fx.has("learn"):
		var fams2 := families_open().filter(func(f): return not M.knows_weak(f))
		if not fams2.is_empty():
			var f2: String = fams2[rng.randi() % fams2.size()]
			M.know_weak(f2)
			out.append(["Бестиарий: слабость – " + D.families[f2].ru, "Bestiary: a weakness – " + D.families[f2].en])
	if fx.has("note"):
		var have: Array = M.d.get("notes", [])
		for i in D.story.notes.size():
			if not float(i) in have and not i in have:
				have.append(i)
				M.d.notes = have
				out.append(["Записка Игната", "A note from Ignat"])
				break
	if fx.has("rumor"):
		var left: Array = D.bosses[boss].rumors.filter(func(c): return not c in rumors)
		if not left.is_empty():
			rumors.append(left[0])
			out.append(["Слух о звере", "A rumour about the beast"])
	M.save()
	return out

# ---------------------------------------------------------------- orders and monsters

func families_open() -> Array:
	# the first run keeps to simple habits: no werewolves yet
	if first_run:
		return ["drowned", "witch"]
	var fams: Array = REGION_FAMS[region()].duplicate()
	# Introduce a few simple local habits even after a lost first run.
	if int(M.d.get("wins", 0)) == 0 and int(M.d.get("runs", 0)) < 3:
		fams = fams.filter(func(f): return f in ["drowned", "witch", "wolf", "upyr", "leshy", "spirit", "dead", "rusalka", "bolotnik", "shishiga", "kikimora", "poludnitsa", "domovoy"])
	return fams

func make_orders() -> void:
	orders = []
	var prizes := D.bounties.keys()
	var offer_prize := not charms.any(func(id): return D.bounties.has(id))
	var k := mini(hunts, 2) if first_run else hunts
	var fams := families_open()
	var tier := k if first_run else clampi(k * 3 / 7, 0, 2)
	var n_orders := 3 if first_run or district() == 0 else 4
	var rival: String = tale.get("id","") if step == 8 else ""
	if not first_run:
		# Draw without replacement. Give one slot to a family not yet seen.
		var board_rng := RandomNumberGenerator.new()
		board_rng.seed = seed * 313 + step
		D._shuffle(fams, board_rng)
		var unseen := fams.filter(func(f): return not M.d.bestiary.has(f))
		if not daily and not unseen.is_empty() and fams.find(unseen[0]) >= n_orders:
			var slot := board_rng.randi_range(0, n_orders-1)
			fams[fams.find(unseen[0])] = fams[slot]
			fams[slot] = unseen[0]
		if rival != "":
			var host: String = D.rivals[rival].fam
			fams.erase(host)
			fams.push_front(host)
	# Each board offers a spread of risk: a quiet job pays less, a dangerous one brings another part
	# (another trophy, another blow) and pays more. Places are not repeated on one board.
	var risks := [0, 1, 2, 1]
	var risk_rng := RandomNumberGenerator.new()
	risk_rng.seed = seed * 331 + step * 7 + hunts
	var head := risks.slice(0, 3)
	D._shuffle(head, risk_rng)
	risks = head + [risks[3]]
	var place_pool: Array = (PLACES if first_run else REGION_PLACES[region()]).duplicate()
	for i in n_orders:
		var fam: String = fams[rng.randi() % fams.size()]
		if i < fams.size() and (not first_run or k == 0):
			fam = fams[i]
		var age: String = ["young", "young", "grown"][tier]
		if i >= 2 and tier > 0:
			age = "old" if tier == 2 else "grown"
		if ascension >= 4 and age == "young":
			age = "grown"
		var native := 2 if k == 0 else 2 + rng.randi() % 2
		if tier == 2 and rng.randf() < 0.4:
			native = 4
		var risk: int = risks[i] if i < risks.size() else 1
		if rival != "" and i == 0:
			risk = 2
		if risk == 0:
			native = maxi(2, native - 1)
		elif risk == 2:
			native = mini(4, native + 1)
		var foreign := 0
		if tier == 2:
			foreign = 1 + (1 if ascension >= 7 and rng.randf() < 0.5 else 0)
		elif tier == 1 and not first_run:
			foreign = rng.randi() % 2
		var mrng := RandomNumberGenerator.new()
		mrng.seed = rng.randi()
		# A stranger's part in place of one of its own (no extra pay): from the second hunt of a later run
		# half the beasts carry one, from the middle district every beast. Its clues then name another family,
		# so a sign of a part no longer gives the body away.
		var swap := 0
		if not first_run and hunts >= 1 and foreign == 0 and (tier > 0 or mrng.randf() < 0.5):
			swap = 1
		var m := D.make_monster(fam, age, native - swap if native > 2 else native, foreign + swap, mrng, fams)
		if i == 0 and rival != "":
			age = "grown"
			m.body = D.make_body(fam,age,{"rival":rival})
			m.parts = []
			for pid in D.rivals[rival].parts:
				m.parts.append(D.make_part(fam,pid))
			m.parts[0].signature = true
			D._assign_covers(m.parts,mrng)
		_brand(m, mrng)
		if place_pool.is_empty():
			place_pool = (PLACES if first_run else REGION_PLACES[region()]).duplicate()
		var place: String = place_pool.pop_at(rng.randi() % place_pool.size())
		var pay: int = 18 + 8 * tier + 4 * native + 10 * foreign + (8 if age == "old" else 0) + int([-6, 0, 12][risk])
		if ascension >= 2:
			pay = int(pay * 0.85)
		var o := {"fam": fam, "age": age, "place": place, "pay": pay, "monster": m, "found": [], "seed": mrng.randi(), "risk": risk}
		if i == 0 and rival != "":
			o.rival = rival
			o.pay += 18
		if offer_prize:
			o.prize = prizes[posmod(seed + hunts + i, prizes.size())]
		o.trail = make_trail(m, mrng)
		var free_clue: Dictionary = o.trail.pop_back()
		o.free = free_clue.clue
		o.free_lie = free_clue.lie
		orders.append(o)
	_special_orders()
	_mutations()
	# One visibly dangerous option before each village. Leave ordinary jobs available.
	if node() == "board" and step + 2 < plan().size() and plan()[step+2] == "village" and hunts >= 1:
		var eligible := orders.filter(func(o): return not o.has("relic") and not o.has("rival"))
		if not eligible.is_empty():
			var visit := (0 if step == 2 else 1) if first_run else district()
			_mark_omen(eligible[posmod(seed + visit,eligible.size())],B.OMENS[posmod(seed + visit + 1,B.OMENS.size())])
	# Leave a conventional investigation on every board. Detours keep their curse.
	if not first_run and node() == "board" and step > 0:
		var ordinary := orders.filter(func(o): return not o.has("omen") and not o.has("relic") and not o.has("rival"))
		# A chase or a vigil is its own risk: take it from the ordinary-risk jobs so its pay does not stack with the danger bonus.
		var middling := ordinary.filter(func(o): return int(o.get("risk",1)) == 1)
		if not middling.is_empty():
			ordinary = middling
		if not ordinary.is_empty():
			var job: Dictionary = ordinary[posmod(seed + step,ordinary.size())]
			if int(job.get("risk",1)) == 2:
				job.pay -= 12
			job.mode = "chase" if posmod(seed + hunts,2) == 0 else "watch"
			if job.mode == "chase":
				job.pay += 15

func _mark_omen(o: Dictionary, kind: String) -> void:
	var pool: Array = o.monster.parts.filter(func(p): return not p.has("relic") and not p.has("mutation") and not p.fx.get("cry",0))
	if pool.is_empty():
		pool = o.monster.parts
	var p: Dictionary = pool[posmod(int(o.seed),pool.size())]
	p.omen = kind
	p.hp += 6
	p.max += 6
	o.omen = kind
	var gifts := D.charms.keys().filter(func(id): return int(D.charms[id].get("rare",0)) == 1 and id not in charms)
	if not gifts.is_empty():
		o.gift = gifts[posmod(int(o.seed),gifts.size())]

## Mutation rolls do not change the order, clue or battle seeds.
func _mutations() -> void:
	if hunts < 2:
		return
	var r := RandomNumberGenerator.new()
	r.seed = seed * 307 + hunts
	for o in orders:
		if o.has("rival"):
			continue
		if not first_run and r.randf() >= 0.4:
			continue
		var pool: Array = o.monster.parts.filter(func(p): return not p.has("relic") and p.get("brand","") != "own")
		if pool.is_empty():
			continue
		var p: Dictionary = pool[r.randi() % pool.size()]
		p.mutation = "bark" if r.randi() % 2 == 0 else "sap"
		if p.mutation == "bark":
			p.armor += B.BARK_ARMOR
		else:
			p.max += B.SAP_HP
			p.hp = p.max

## One posted bounty every other hunt. Keep its roll independent of map and combat RNG.
func _special_orders() -> void:
	if hunts % 2 == 0:
		return
	var r := RandomNumberGenerator.new()
	r.seed = seed * 113 + hunts
	var pool := D.relics.keys().filter(func(id): return not id in charms and not trophies.any(func(t): return t.get("relic", "") == id))
	if cls != "trap":
		pool.erase("spider_thread")
	if pool.is_empty():
		return
	var eligible := orders.filter(func(job): return not job.has("rival"))
	var o: Dictionary = eligible[r.randi() % eligible.size()]
	var p: Dictionary = o.monster.parts[r.randi() % o.monster.parts.size()]
	p.relic = pool[r.randi() % pool.size()]
	o.relic = p.relic

## Foreign parts carry a stranger's brand; parts you sold come back with yours.
func _brand(m: Dictionary, r: RandomNumberGenerator) -> void:
	for p in m.parts:
		if p.get("alien", false):
			p.brand = "alien"
	var sold: Array = M.d.get("sold", [])
	if sold.is_empty() or first_run or r.randf() > 0.5:
		return
	var start := r.randi() % sold.size()
	for offset in sold.size():
		var s: Array = sold[(start + offset) % sold.size()]
		if s[0] == m.body.fam:
			continue
		var p := D.make_part(s[0], s[1])
		p.alien = true
		p.brand = "own"
		p.max += BRAND_HP
		p.hp = p.max
		# Replace the matching slot if it exists. Never overlap two parts.
		var slot := D.slot_group(p.fam, p.id)
		var index: int = m.parts.size() - 1
		for i in m.parts.size():
			var other: Dictionary = m.parts[i]
			if D.slot_group(other.fam, other.id) == slot:
				index = i
				break
		m.parts[index] = p
		for part in m.parts:
			part.covers = -2
			part.decoy = false
		D._assign_covers(m.parts, r)
		return

## Five or six places, each with one clue; the last one is handed out free with the order.
func make_trail(m: Dictionary, r: RandomNumberGenerator) -> Array:
	var keys: Array = []
	var suspects := families_open()
	keys.append("fam:" + m.body.fam)
	for p in m.parts:
		keys.append(p.fam + "." + p.id)
	var reg := region()
	var places: Array = D.clues.places.keys().filter(func(pk): return D.clues.places[pk].get("region", "swamp") == reg)
	D._shuffle(places, r)
	var n := 5 + r.randi() % 2
	# early in the first run every part gets a clue: silhouettes come with the third hunt
	var cover_all := first_run and hunts < 2
	var order_keys := keys.duplicate()
	D._shuffle(order_keys, r)
	if cover_all:
		order_keys.erase("fam:" + m.body.fam)
		order_keys.push_front("fam:" + m.body.fam)
	var out := []
	var used: Array = []
	for i in n + 1:
		var place: String = places[i % places.size()]
		var key: String = order_keys[i % order_keys.size()]
		var kind: String = D.clues.places[place].kind
		var lie := false
		var lie_odds := 0.3 + (0.25 if m.body.get("habit", "") == "lie" else 0.0)
		if kind == "word" and int(M.d.get("runs", 0)) >= 2 and r.randf() < lie_odds:
			lie = true
		var cid := pick_clue(key, kind, r, lie, keys, used, suspects)
		used.append(cid)
		var t := {"place": place, "clue": cid, "lie": lie, "visited": false}
		# Fresh tracks at dead of night: a trace searched third leads to the beast itself.
		if kind == "trace" and not cover_all:
			t.night = pick_clue("fam:" + m.body.fam, "trace", r, false, keys, used)
		out.append(t)
	# the free clue (popped last) is about the family on the first hunts
	if cover_all:
		out.push_back({"place": "", "clue": pick_clue("fam:" + m.body.fam, "trace", r, false, keys, used), "lie": false, "visited": true})
	return out

## A lie names a family of this district that is not here (a look-alike), never one the hunter could rule out at once.
func pick_clue(key: String, kind: String, r: RandomNumberGenerator, lie: bool, present: Array, used: Array = [], suspects: Array = []) -> String:
	var all: Dictionary = D.clues.clues
	var good := []
	var any := []
	for cid in all:
		var pts: Array = all[cid].points
		var hits := pts.any(func(x): return x in present)
		if lie:
			if not hits and all[cid].kind == "word":
				any.append(cid)
				if suspects.is_empty() or pts.any(func(x): return x.trim_prefix("fam:").get_slice(".", 0) in suspects):
					good.append(cid)
			continue
		if key in pts:
			any.append(cid)
			if all[cid].kind == kind:
				good.append(cid)
	var fresh_good := good.filter(func(c): return not c in used)
	var fresh_any := any.filter(func(c): return not c in used)
	var pool: Array = fresh_good if not fresh_good.is_empty() else (fresh_any if not fresh_any.is_empty() else (good if not good.is_empty() else any))
	if pool.is_empty():
		return ""
	# Most signs fit more than one family: the plain ones are rarer.
	if not lie:
		var wide := pool.filter(func(c): return clue_families(c).size() >= 2)
		if not wide.is_empty() and r.randf() < WIDE:
			pool = wide
	return pool[r.randi() % pool.size()]

## The families a clue names, whether by the beast or by one of its parts.
static func clue_families(cid: String) -> Dictionary:
	var named := {}
	for p in D.clues.clues.get(cid, {}).get("points", []):
		named[p.trim_prefix("fam:").get_slice(".", 0)] = true
	return named

## What a place yields when searched now: a trace searched at dead of night shows the beast's own sign.
func clue_at(t: Dictionary, searched: int) -> String:
	if searched >= 2 and t.get("night", "") != "":
		return t.night
	return t.clue

func take_order(i: int) -> void:
	order = orders[i]
	order.found = [order.free]
	if order.has("mode"):
		return
	# One possible encounter per hunt. Shuffle a separate deck to avoid repeats.
	var r := RandomNumberGenerator.new()
	r.seed = seed * 191 + 7
	var deck := D.encounters.keys()
	D._shuffle(deck, r)
	if hunts > 0 and (hunts % 2 == 1 or int(order.seed) % 3 == 0):
		order.encounter = deck[(hunts - 1) % deck.size()]
		order.meet_at = 1 if hunts == 1 else 1 + int(order.seed) % 2

func prepare(style: String) -> bool:
	if node() != "hunt" or not order.has("mode") or order.has("reward") or style not in ["rush","scout"]:
		return false
	order.prep = style
	return true

func visited() -> int:
	return order.trail.filter(func(t): return t.visited).size()

func time_of_day() -> int:
	return clampi(visited() - 1, 0, 2)

## A prediction can be revised until the fight. Never consult it for auto-packing.
func predict(fam: String) -> bool:
	if order.is_empty() or order.has("boss") or order.has("reward") or visited() == 0:
		return false
	if fam == "":
		order.erase("prediction")
	elif fam in families_open():
		order.prediction = fam
	else:
		return false
	return true

## Only show testimony actually heard. A contradictory witness never gives away
## the answer while the hunter can still revise the prediction.
func _false_testimony() -> String:
	if order.get("free_lie",false) and order.free != "":
		return order.free
	for t in order.trail:
		if t.visited and t.get("lie",false) and t.clue != "":
			return t.clue
	return ""

func visit(i: int) -> String:
	if order.has("mode"):
		return ""
	var t: Dictionary = order.trail[i]
	if t.visited or visited() >= 3 + charm_fx("clue_extra"):
		return ""
	if visited() > 0:
		t.bonus = "guard_first" if D.clues.places[t.place].kind == "word" else "power_first"
	t.clue = clue_at(t, visited())
	t.visited = true
	if t.clue != "":
		order.found.append(t.clue)
	return t.clue

func encounter_pending() -> bool:
	return order.has("encounter") and not order.has("decision") and visited() >= int(order.meet_at)

func can_decide(i: int) -> bool:
	if not encounter_pending():
		return false
	if i == -1:
		return true
	var choices: Array = D.encounters[order.encounter].choices
	if i < 0 or i >= choices.size():
		return false
	var c: Dictionary = choices[i]
	return gold + int(c.get("gold", 0)) >= 0 and hp + int(c.get("hp", 0)) > 0

func decide(i: int) -> bool:
	if not can_decide(i):
		return false
	order.decision = i
	if i >= 0:
		var c: Dictionary = D.encounters[order.encounter].choices[i]
		gold += int(c.get("gold", 0))
		hp = mini(max_hp, hp + int(c.get("hp", 0)))
	return true

func hunt_fx() -> Dictionary:
	var fx := {}
	if order.has("rival") and tale.get("help",false):
		fx.guard_first = TALE_GUARD
	match order.get("prep",""):
		"rush":
			fx = {"power_first":1,"draw_first":1}
		"scout":
			fx = {"guard_first":8,"reveal_start":2}
	if int(order.get("decision", -1)) >= 0:
		var c: Dictionary = D.encounters[order.encounter].choices[int(order.decision)]
		for k in HUNT_FX:
			if c.has(k):
				fx[k] = int(fx.get(k,0)) + int(c[k])
	for t in order.trail:
		if t.visited and t.has("bonus"):
			fx[t.bonus] = int(fx.get(t.bonus, 0)) + (SEARCH_GUARD if t.bonus == "guard_first" else SEARCH_POWER)
	return fx

## Which parts the clues found so far point to; the rest stay silhouettes.
func known_keys() -> Dictionary:
	var k := {}
	for cid in order.get("found", []):
		if cid == "" or not D.clues.clues.has(cid):
			continue
		for pnt in D.clues.clues[cid].points:
			k[pnt] = true
	for cid in rumors:
		for pnt in D.clues.clues[cid].points:
			k[pnt] = true
	return k

func battle_monster() -> Dictionary:
	var m: Dictionary = order.monster.duplicate(true)
	var k := known_keys()
	for p in m.parts:
		var tracked: bool = p.has("mutation") and visited() > 0
		p.silhouette = not tracked and not k.has(p.fam + "." + p.id) and not p.has("relic") and not p.has("omen") and not p.has("signature") and p.get("brand", "") != "own"
	return m

func boss_order() -> void:
	var bd: Dictionary = D.bosses[boss]
	var introduction := first_run and boss == "miller"
	var parts := []
	for key in bd.parts:
		if introduction and key == "drowned.tail":
			continue
		var fp: PackedStringArray = key.split(".")
		var p := D.make_part(fp[0], fp[1])
		if introduction and key == "miller.stone":
			p.max = 16
			p.hp = p.max
		parts.append(p)
	for i in parts.size():
		var key: String = parts[i].fam + "." + parts[i].id
		if bd.covers.has(key):
			for j in parts.size():
				if parts[j].fam + "." + parts[j].id == bd.covers[key]:
					parts[i].covers = j
	var body := D.make_body(bd.body, bd.age, {"rule": bd.rule})
	if introduction:
		body.max = 100
		body.hp = body.max
	if ascension >= 5:
		body.max = int(round(body.max * 1.10))
		body.hp = body.max
	order = {"fam": bd.body, "age": "boss", "place": bd.place, "pay": 120, "boss": boss,
		"monster": {"body": body, "parts": parts}, "trail": [], "found": [], "free": ""}
	if introduction:
		order.found = ["mi_stone", "mi_water"]

## Storm, Reaping and Second Wind are no longer rules of every fight: each comes with its own charm.
const COMBO_CHARMS := {"storm":"storm_stone","reap":"reaper_sickle","rally":"last_breath"}

func combos() -> Array:
	var out := []
	for k in COMBO_CHARMS:
		if COMBO_CHARMS[k] in charms:
			out.append(k)
	return out

func battle_cfg() -> Dictionary:
	var cfg_belt: Array = sewn.duplicate() if cls == "bind" else D.classes[cls].get("belt", []).duplicate()
	var fx := hunt_fx()
	var prediction: String = order.get("prediction", "")
	if prediction != "":
		if prediction == order.fam:
			fx.power_first = int(fx.get("power_first", 0)) + 1
			fx.reveal_start = int(fx.get("reveal_start", 0)) + 1
			if visited() >= 2:
				fx.draw_first = int(fx.get("draw_first", 0)) + 1
		else:
			fx.draw_first = int(fx.get("draw_first", 0)) - 1
	# Difficulty that grows along the run and with the silent years. The first run stays as it was taught.
	if not first_run:
		var pct := 0
		var plus := 0
		if district() >= 1:
			pct += 6
		if district() >= 2:
			pct += 6
			plus += 1
		if ascension >= 11:
			plus += 1
		if ascension >= 12:
			pct += 6
		if pct != 0:
			fx.body_pct = int(fx.get("body_pct",0)) + pct
		if plus != 0:
			fx.blow_plus = int(fx.get("blow_plus",0)) + plus
	match lesson:
		"shelter":
			fx.guard_first = int(fx.get("guard_first",0)) + 2 * rank_level
		"remedy":
			fx.first_heal = 2 * rank_level
		"instinct":
			fx.weak_plus = int(fx.get("weak_plus",0)) + rank_level
	return {"cls": cls, "hp": hp, "max_hp": max_hp, "monster": battle_monster(), "bag": bag, "reserve": reserve, "charms": charms, "belt": cfg_belt,
		"time": time_of_day() if not order.has("boss") else (0 if first_run and boss == "miller" else 1),
		"mode":order.get("mode",""), "pact":pact, "chains":false, "combos":combos(),
		"hunt_fx": fx, "contract": true, "place": order.place, "seed": int(order.get("seed", rng.randi()))}

# ---------------------------------------------------------------- after a fight

func finish_fight(b) -> void:
	if settled or order.has("reward"):
		return
	hp = maxi(0, b.h.hp)
	log.append([b.result, b.turn, b.trophies.size(), hp])
	order.reclaimed = 0
	var spoils := []
	for t in b.trophies:
		var loot := {"fam": t[0], "pid": t[1], "brand": ""}
		for p in b.parts:
			if p.fam != t[0] or p.id != t[1]:
				continue
			loot.brand = p.get("brand", "")
			if p.has("relic"):
				loot.relic = p.relic
			if loot.brand == "own" and b.result != "lose" and t in M.d.sold:
				M.d.sold.erase(t)
				gold += RECLAIM
				order.reclaimed += RECLAIM
			break
		trophies.append(loot)
		spoils.append(loot)
	if b.result != "lose" and not order.has("boss"):
		order.reward = {"result": b.result, "loot": spoils, "alien": spoils.any(func(t): return t.brand == "alien")}
		if order.has("omen"):
			order.reward.broken = b.h.get("omen_broken",false)
			if order.reward.broken and b.result == "win":
				omens_broken += 1
				if order.has("gift"):
					gain_charm(order.gift)
					order.reward.gift = order.gift
		var lie := _false_testimony()
		if lie != "":
			order.reward.lie = lie
			if b.result == "win" and order.get("prediction","") == order.fam:
				gold += EXPOSE_PAY
				order.reward.exposed = EXPOSE_PAY
		if b.result == "win" and b.full_haul():
			gold += FULL_PAY
			order.reward.bonus = FULL_PAY
			if order.has("prize") and not charms.any(func(id): return D.bounties.has(id)):
				gain_charm(order.prize)
				order.reward.prize = order.prize
	# what the fight taught goes into the bestiary
	M.know_habit(b.body.fam)
	for i in b.parts.size():
		var p: Dictionary = b.parts[i]
		if not p.silhouette or p.cut:
			M.know_part(p.fam, p.id)
	for cid in order.get("found", []):
		if cid != "":
			M.d.clues[cid] = true
	if b.result != "lose":
		gold += charm_fx("gold_fight")
		hp = clampi(hp + charm_fx("heal_fight"), 1, max_hp)
		# a night in the hut after the hunt: a fifth of your health comes back (less in the silent years)
		if not order.has("boss"):
			var rest_pct := REST if first_run else REST_LATER
			rested = maxi(0, mini(max_hp - hp, max_hp * (rest_pct - (4 if ascension >= 10 else 0)) / 100))
			hp += rested
	match b.result:
		"win":
			gold += int(order.pay)
			if not order.has("boss"):
				hunts += 1
		"fled":
			gold += int(order.pay) / 2
			hunts += 1
		"lose":
			result = "dead"
	if order.has("boss") and b.result == "win":
		result = "won"
		gain_charm(random_charm(true))
	if result != "":
		end_run()

## What the run leaves behind: mastery, beaten beasts, the years opened, trophies on the wall.
func end_run() -> void:
	if settled:
		return
	settled = true
	if not daily:
		ink_earned = 1 + int(hunts >= 4) + int(result == "won") + omens_broken
		M.d.ink = int(M.d.get("ink",0)) + ink_earned
	M.d.run = {}
	var ms := hunts / 3 + (2 if result == "won" else 0)
	M.add_mastery(cls, ms)
	if result == "won":
		var beaten: Array = M.d.get("beaten", [])
		if not boss in beaten:
			beaten.append(boss)
		M.d.beaten = beaten
		if ascension >= int(M.d.get("years", 0)):
			M.d.years = mini(12, ascension + 1)
		# the Conjurer opens after a run where three trophies came home unsold
		if trophies.size() >= 3:
			M.d.open_bind = true
	var wall: Array = M.d.get("wall", [])
	for t in trophies:
		wall.append([t.fam, t.pid, boss if result == "won" else ""])
	M.d.wall = wall.slice(maxi(0, wall.size() - 60))
	if daily:
		var key := Time.get_date_string_from_system()
		var score := hunts * 10 + trophies.size() * 5 + (100 if result == "won" else 0)
		M.d.daily[key] = maxi(int(M.d.daily.get(key, 0)), score)
	M.save()

func reward_choices() -> Array:
	var pool := []
	for id in D.cards:
		var c: Dictionary = D.cards[id]
		if c.get("pool", "") in ["common", cls]:
			pool.append(id)
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = seed * 97 + step
	while out.size() < 3 and pool.size() > 0:
		var id: String = pool.pop_at(r.randi() % pool.size())
		if D.cards[id].get("pool") == cls or out.size() < 2 or r.randf() < 0.3:
			out.append(id)
	return out

# ---------------------------------------------------------------- the village

func shop_stock() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed * 13 + step
	var pool := []
	for id in D.cards:
		if D.cards[id].get("pool", "") in ["common", cls]:
			pool.append(id)
	var out := []
	for i in 4:
		var id: String = pool.pop_at(r.randi() % pool.size())
		out.append({"id": id, "price": card_price(id), "sold": false})
	return out

## A card costs more the more power it asks: a heavier card does more with one play.
## Common 1-power card 30, every power above or below ±6; class cards +12.
func card_price(id: String) -> int:
	var d: Dictionary = D.cards[id]
	var price := (30 if d.get("pool","") == "common" else 42) + 6 * (int(d.get("cost", 1)) - 1)
	return int(round(price * (1.0 - charm_fx("shop_off") / 100.0)))

func heal_price() -> int:
	return maxi(5, 15 - charm_fx("heal_price_off") + (5 if ascension >= 9 else 0))

func heal() -> bool:
	if gold < heal_price() or hp >= max_hp:
		return false
	gold -= heal_price()
	hp = mini(max_hp, hp + 12)
	return true

func trophy_price(t: Dictionary) -> int:
	var v := int(D.part_def(t.fam, t.pid).get("value", 2)) * 9
	if t.has("relic"):
		v *= 2
	if not M.d.get("ever_sold", false):
		v *= 2
	if t.fam + "." + t.pid == buyer_wants():
		v = int(v * 1.5)
	v = int(v * (1.0 + charm_fx("sell_plus") / 100.0))
	return v

## The buyer asks for one particular part each visit.
func buyer_wants() -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed * 7 + step
	var fams: Array = families_open()
	var f: String = fams[r.randi() % fams.size()]
	var ps: Array = D.families[f].parts.keys()
	return f + "." + ps[r.randi() % ps.size()]

func sell(i: int) -> int:
	var t: Dictionary = trophies[i]
	var price := trophy_price(t)
	gold += price
	trophies.remove_at(i)
	sold_run += 1
	M.d.sold.append([t.fam, t.pid])
	M.d.sold_total = int(M.d.get("sold_total", 0)) + 1
	M.d.ever_sold = true
	M.save()
	return price

func process_price() -> int:
	return 10

func bind_relic(i: int) -> bool:
	if i < 0 or i >= trophies.size():
		return false
	var id: String = trophies[i].get("relic", "")
	if not D.relics.has(id) or id in charms:
		return false
	trophies.remove_at(i)
	gain_charm(id)
	return true

## The Buyer's preview and the transaction must offer the same card.
func workshop_card(fam: String, pid: String) -> String:
	var prefix: String = {"execut":"fg_", "alch":"br_", "bind":"tr_"}.get(cls,"")
	if prefix=="":
		return ""
	var id := prefix + fam + "_" + pid
	return id if D.cards.has(id) else ""

func stitch_hp_cost() -> int:
	return clampi(max_hp - 10, 0, 2)

func process(i: int) -> String:
	if i < 0 or i >= trophies.size() or gold < process_price():
		return ""
	var t: Dictionary = trophies[i]
	var id := workshop_card(t.fam,t.pid)
	if id=="":
		return ""
	gold -= process_price()
	trophies.remove_at(i)
	if cls == "bind":
		sewn.append(id)
		max_hp -= stitch_hp_cost()
		hp = mini(hp, max_hp)
	else:
		arsenal.append(id)
	return id

func take_raw(i: int) -> String:
	var t: Dictionary = trophies[i]
	var id := "tr_%s_%s" % [t.fam, t.pid]
	trophies.remove_at(i)
	arsenal.append(id)
	return id

func available_rumors() -> Array:
	var pool: Array = ["dr_arms", "dr_shells", "dr_hair"] if first_run and boss == "miller" else D.bosses[boss].rumors
	return pool.filter(func(c): return not c in rumors)

func buy_rumor() -> String:
	if gold < 10:
		return ""
	var left := available_rumors()
	if left.is_empty():
		return ""
	gold -= 10
	var c: String = left[0]
	rumors.append(c)
	return c

# ---------------------------------------------------------------- save

const KEYS := ["cls", "seed", "hp", "max_hp", "gold", "arsenal", "bag", "reserve", "trophies", "step", "hunts", "orders", "order", "rumors", "result", "first_run", "log",
	"lesson", "rank_level", "omens_broken", "detour", "road_outcome", "pact", "guest_seen", "tale",
	"boss", "charms", "events_seen", "ascension", "daily", "sewn", "event", "sold_run"]

func to_dict() -> Dictionary:
	var out := {"rng": rng.state}
	for k in KEYS:
		out[k] = get(k)
	return out

func from_dict(dd: Dictionary) -> void:
	D.load_all()
	for k in KEYS:
		if dd.has(k):
			set(k, dd[k])
	rng.seed = seed
	rng.state = int(dd.get("rng", 0))
	# JSON numbers come back as floats
	hp = int(hp); max_hp = int(max_hp); gold = int(gold); step = int(step); hunts = int(hunts); seed = int(seed); ascension = int(ascension)
