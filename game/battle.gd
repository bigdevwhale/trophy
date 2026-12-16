extends RefCounted
## The fight rules, with no graphics. A monster is a body and parts; every attack hits the body or one part.
## Targets: -1 = the body, 0.. = a part, -2 = no target.
## Order of a hit: base + weakness + onslaught + mark -> halved by cover -> armour -> health.
## A hit's side effect only happens when damage got through armour (or the hunter's guard).

const D = preload("res://game/data.gd")

const HAND := 5
const POWER := 3
const AGONY := 8
const BLEED := 3
const WEAK := 3
const NATISK := 2           # +2 per hit in a row on the same target
const NATISK_CAP := 8
const CARRY_CAP := 3
const REACTION := 9
const KNOCK_AT := 8
const REGROW_TURNS := 3
const REGROW_SHARE := 0.6
const CURSE_EVERY := 3

var rng := RandomNumberGenerator.new()
var cls := ""
var place := {}
var time := 0                # 0 dusk, 1 night (+1 to the monster's blows), 2 dead of night (+2 and a tougher body)
var h := {}
var body := {}
var parts: Array = []
var fer_extra := 0
var cyc := 0                 # the part that acts next; -1 = no parts left (agony)
var draw_pile: Array = []
var hand: Array = []
var discard: Array = []
var gone: Array = []
var belt: Array = []         # alchemist's vials: {id, used}
var reserve: Array = []
var reserve_used := false
var turn := 0
var mturn := 0
var last_target := -99
var streak := 0
var coat := ""
var attacked := false        # the hunter hit something this turn (the executioner's onslaught lives on while he does)
var _in_trap := false       # a trap's blow is landing now
var hit_part := false        # the hunter struck a part this turn (the inquisitor's patience breaks on it)
var bleed_plus := 0
var result := ""
var trophies: Array = []     # [fam, part] pairs
var ev: Array = []           # events for the screen and the journal: {t, ...}
var draw_script: Array = []  # tests: card ids to draw in this order
var stats := {"body": 0, "parts": 0, "cut": 0, "dmg_taken": 0, "turn0": 0, "peak": 0, "big": 0}   # peak: the most damage in one of the hunter's turns; big: the hardest single blow
var water := 0               # the Miller's rule: the water rises and drowns cards from the edges of the hand
var played := 0              # cards played this turn (the Mistress's manners)
var toll := 0                # cards played this fight (the Bell-Ringer's toll)
var slope_used := false      # the ravine's first blow of the turn
var ch := {}                 # the charms carried, summed: fx key -> amount

var combos: Array = []

func combo(k: String) -> bool:
	return k in combos

func chv(k: String) -> int:
	return int(ch.get(k, 0))

const INT_KEYS := ["hp", "max", "armor", "covers", "flee", "value", "skip", "turned", "mark", "poison", "regrow_in"]
const GROW := 2
const BROOD_EVERY := 2
const REVIVE_SHARE := 0.35
const BLOOD := 2             # the Conjurer pays 2 health for every point of power he lacks
const FAITH_CAP := 8
const DAWN := 16             # the night ends: whatever is left of the beast goes away
const HAUL_HEAL := 4
const HAUL_GUARD := 4
const BARK_ARMOR := 5
const BARK_GUARD := 8
const SAP_HP := 5
const SAP_HEAL := 6
const OMENS := ["knell","hunger","frost"]
const DEADLINE := 3
const JOB_TURNS := 4
const STORM_DMG := 8
const REAP_DMG := 12
const REAP_GUARD := 4

func omen_target() -> int:
	return int(h.get("omen_target",-1))

func omen_live() -> bool:
	return omen_target() >= 0 and not h.get("omen_broken",false) and not h.get("omen_fired",false)

func _resolve_omen() -> void:
	if not omen_live() or turn < DEADLINE or result != "":
		return
	h.omen_fired = true
	var kind: String = parts[omen_target()].omen
	_ev({"t":"omen_fired","kind":kind})
	match kind:
		"knell":
			_blow_hunter(10,{},false,true)
		"hunger":
			fer_extra += 4
		"frost":
			h.draw_minus += 2
			h.power_minus += 1

func full_haul() -> bool:
	return parts.size() >= 2 and trophies.size() == parts.size()

static func _intify(dd: Dictionary) -> void:
	for k in INT_KEYS:
		if dd.has(k):
			dd[k] = int(dd[k])

func setup(cfg: Dictionary) -> void:
	D.load_all()
	rng.seed = cfg.get("seed", randi())
	cls = cfg.get("cls", "execut")
	place = D.places.get(cfg.get("place", ""), {})
	time = cfg.get("time", 0)
	var hp: int = cfg.get("hp", int(D.classes.get(cls, {}).get("hp", 30)))
	h = {"hp": hp, "max": cfg.get("max_hp", hp), "block": 0, "power": 0, "carry": 0, "power_next": 0,
		"draw_minus": 0, "power_minus": 0, "half_block": 0, "half_now": 0, "tax": 0, "knock": 0,
		"lock": 0, "lull": 0, "dark": 0, "dark_now": 0, "door": 0, "roots": 0, "swap": 0, "infect": 0, "evade": 0,
		"debt": 0, "deal": 0, "last_dmg": 0, "faith": 1 if cls == "inq" else 0}
	ch = {}
	h.mode = cfg.get("mode","")
	h.flame = 2 if h.mode == "watch" else 0
	h.pact = cfg.get("pact","")
	h.chains = cfg.get("chains",false)
	h.reap = 0
	# Storm, Reaping and Second Wind. A run passes "combos" (only the ones its charms grant);
	# a bare fight keeps the old switches: chains for Storm and Reaping, a contract for Second Wind.
	if cfg.has("combos"):
		combos = cfg.combos.duplicate()
	else:
		combos = (["storm","reap"] if h.chains else []) + (["rally"] if cfg.get("contract",false) else [])
	if cfg.get("contract", false):
		ch.contract = 1
	for k in cfg.get("hunt_fx", {}):
		ch[k] = int(cfg.hunt_fx[k])
	for cid in cfg.get("charms", []):
		for k in D.charms.get(cid, {}).get("fx", {}):
			ch[k] = int(ch.get(k, 0)) + int(D.charms[cid].fx[k])
	# a place can favour a material the way a charm does (the smouldering peat: fire +3)
	for k in place:
		if str(k).begins_with("mat_"):
			ch[k] = int(ch.get(k, 0)) + int(place[k])
	bleed_plus = chv("bleed_start")
	var m: Dictionary = cfg.monster
	body = m.body.duplicate(true)
	parts = m.parts.duplicate(true)
	_intify(body)
	for p in parts:
		_intify(p)
	h.omen_target = parts.find_custom(func(p): return p.has("omen"))
	if omen_live():
		parts[omen_target()].silhouette = false
	if time >= 2:
		body.max = int(round(body.max * 1.1))
		body.hp = body.max
	if chv("body_pct") != 0:
		body.max = int(round(body.max * (1.0 + chv("body_pct") / 100.0)))
		body.hp = body.max
	if int(place.get("extra_silhouette", 0)) > 0:
		var seen := parts.filter(func(p): return not p.silhouette and not p.has("relic") and not p.has("mutation") and not p.has("omen") and not p.has("signature") and p.get("brand", "") != "own")
		if not seen.is_empty():
			seen[rng.randi() % seen.size()].silhouette = true
	elif int(place.get("extra_silhouette", 0)) < 0:
		var hid := parts.filter(func(p): return p.silhouette)
		if not hid.is_empty():
			hid[rng.randi() % hid.size()].silhouette = false
	for k in chv("reveal_start"):
		var hid := parts.filter(func(p): return p.silhouette)
		if not hid.is_empty():
			hid[rng.randi() % hid.size()].silhouette = false
	draw_pile = []
	for id in cfg.get("bag", []):
		draw_pile.append(_card(id))
	_shuffle(draw_pile)
	reserve = []
	for id in cfg.get("reserve", []):
		reserve.append(_card(id))
	belt = []
	var belt_ids: Array = cfg.get("belt", D.classes.get(cls, {}).get("belt", []))
	for id in belt_ids:
		belt.append({"id": id, "used": false})
	draw_script = cfg.get("draw", []).duplicate()
	cyc = _next_alive(-1)
	_start_turn()

func _card(id: String) -> Dictionary:
	return {"id": id, "tax": 0}

func clone():
	var b = get_script().new()
	b.rng.seed = rng.seed
	b.rng.state = rng.state
	b.cls = cls
	b.place = place
	b.time = time
	b.h = h.duplicate()
	b.h.materials = h.materials.duplicate()
	b.body = body.duplicate(true)
	b.parts = parts.duplicate(true)
	b.fer_extra = fer_extra
	b.cyc = cyc
	b.draw_pile = draw_pile.duplicate(true)
	b.hand = hand.duplicate(true)
	b.discard = discard.duplicate(true)
	b.gone = gone.duplicate(true)
	b.belt = belt.duplicate(true)
	b.reserve = reserve.duplicate(true)
	b.reserve_used = reserve_used
	b.turn = turn
	b.mturn = mturn
	b.last_target = last_target
	b.streak = streak
	b.coat = coat
	b.attacked = attacked
	b.hit_part = hit_part
	b.bleed_plus = bleed_plus
	b.result = result
	b.trophies = trophies.duplicate(true)
	b.draw_script = draw_script.duplicate()
	b.stats = stats.duplicate()
	b.water = water
	b.played = played
	b.toll = toll
	b.slope_used = slope_used
	b.ch = ch
	return b

# ---------------------------------------------------------------- queries

func alive(i: int) -> bool:
	return i >= 0 and i < parts.size() and not parts[i].cut

func alive_parts() -> Array:
	var out := []
	for i in parts.size():
		if not parts[i].cut:
			out.append(i)
	return out

func cut_count() -> int:
	var n := 0
	for p in parts:
		if p.cut:
			n += 1
	return n

## +1 to the beast's blows per severed part; a part the trapper's trap took off does not enrage it.
func ferocity() -> int:
	var f := (turn - 1) * 2 if h.mode == "watch" else 0
	if signature_live("hound") and h.block == 0:
		f += 4
	for p in parts:
		if p.cut and not p.get("quiet", false):
			f += 1
	if rule() == "pack" and rule_part_alive():
		f *= 2
	if body.habit == "noon" and turn % 3 == 0:
		f += 3
	if body.habit == "spindle" and played >= 3:
		f += 1
	return f + fer_extra

func rule() -> String:
	return body.get("rule", "")

func signature_live(id: String) -> bool:
	return body.get("rival","") == id and alive(0)

## The great beast's own part (its family is the beast's own) still holds its rule up.
func rule_part_alive() -> bool:
	for i in alive_parts():
		if parts[i].fam == body.fam:
			return true
	return false

## The hour adds to every blow of the beast; harder runs (blow_plus from the run) add more.
func time_bonus() -> int:
	return time + chv("blow_plus")

func bleeding() -> int:
	if body.habit in ["nobleed", "postmortem"]:
		return 0
	return (BLEED + bleed_plus) * cut_count()

## A spirit's own things hold its body; foreign parts are not anchors.
func anchored() -> bool:
	return body.habit == "anchors" and alive_parts().any(func(i): return parts[i].fam == body.fam)

func intents_hidden() -> bool:
	for i in alive_parts():
		if parts[i].fx.get("hide", 0) and i != cyc:
			return true
	return false

## Who covers target t (a part index or -1 for the body); -1 if nobody.
func cover_of(t: int) -> int:
	for i in alive_parts():
		if i != t and parts[i].covers == t:
			return i
	return -1

func card_def(c: Dictionary) -> Dictionary:
	return D.card(c.id)

func cost_of(c: Dictionary) -> int:
	var thread := 1 if played == 2 and signature_live("spinner") else 0
	return maxi(0, int(card_def(c).get("cost", 0)) + int(c.get("tax", 0)) + thread)

## Parts that can be struck now: a crying part cannot be touched while it cries (every other turn).
func hittable_parts() -> Array:
	return alive_parts().filter(func(i): return not (parts[i].fx.get("cry", 0) and turn % 2 == 1))

func targets_for(c: Dictionary) -> Array:
	var d := card_def(c)
	match d.get("target", "none"):
		"any":
			return [-1] + hittable_parts()
		"part":
			return hittable_parts()
		"body":
			return [-1]
		_:
			return [-2]

func can_play(ci: int, target: int) -> bool:
	if result != "" or ci < 0 or ci >= hand.size():
		return false
	var c: Dictionary = hand[ci]
	var d := card_def(c)
	if d.get("unplayable", 0) or manners_full():
		return false
	if cost_of(c) > h.power:
		if cls != "bind" or h.hp <= (cost_of(c) - h.power) * BLOOD:
			return false
	return target in targets_for(c)

## Use the same resolution as a real play, including armour, extra hits and reactions.
## A question mark never depends on which material would reveal an unknown weakness.
func damage_preview(index: int, from_belt: bool, known_body: bool, reactions := {}) -> Dictionary:
	reactions.clear()
	var out := {}
	var cards := belt if from_belt else hand
	if index < 0 or index >= cards.size():
		return out
	var def := card_def(cards[index])
	if not def.has("dmg") and not def.has("prayer"):
		return out
	for t in targets_for(cards[index]):
		if t == -2 or not (can_play_belt(index, t) if from_belt else can_play(index, t)):
			continue
		var material: String = coat if coat != "" else def.get("mat", "")
		var cover := cover_of(t)
		if (t >= 0 and parts[t].silhouette) or (t == -1 and not known_body and material != "") or (cover >= 0 and parts[cover].silhouette):
			out[t] = "?"
			continue
		var trial = clone()
		if from_belt:
			trial.play_belt(index, t)
		else:
			trial.play(index, t)
		# Only show a reaction that actually fired for this visible target.
		for event in trial.ev:
			if event.t in ["weak","foreign"] and event.target == t and event.mat == material:
				reactions[t] = event.t
				break
		var hp_before: int = body.hp if t == -1 else parts[t].hp
		var hp_after: int = trial.body.hp if t == -1 else trial.parts[t].hp
		out[t] = str(maxi(0, hp_before - maxi(0, hp_after)))
	return out

## Never disclose hidden actions or correct a changeling's false intent.
func threat_preview() -> Dictionary:
	if result != "" or intents_hidden() or (cyc >= 0 and parts[cyc].silhouette):
		return {}
	var shown := shown_intent()
	for i in alive_parts():
		if parts[i].silhouette or parts[i].fx.get("false_face", 0):
			return {"attack": shown}
	if body.habit == "lie":
		return {"attack": shown}
	var trial = clone()
	trial.end_turn()
	return {"attack": shown, "loss": maxi(0, h.hp - trial.h.hp)}

## Expected damage of the monster's next action (what the screen shows as the intent).
func intent_damage() -> int:
	if result != "":
		return 0
	if cyc < 0:
		return AGONY + ferocity() + time_bonus()
	var total := _part_blow(cyc)
	if parts[cyc].fx.get("double", 0):
		var nx := _next_alive(cyc)
		if nx >= 0 and nx != cyc:
			total += _part_blow(nx)
	return total

## What the screen shows as the intent. Changelings lie: a borrowed face shows a false number.
func shown_intent() -> int:
	var real := intent_damage()
	var liar := false
	for i in alive_parts():
		if parts[i].fx.get("false_face", 0):
			liar = true
	if body.habit == "lie" and (turn + mturn) % 3 == 0:
		liar = true
	if not liar or result != "":
		return real
	return real + 5 if (turn % 2 == 0) else maxi(1, real - 4)

func _part_blow(i: int) -> int:
	var p: Dictionary = parts[i]
	if p.skip > 0 or p.turned > 0:
		return 0
	var dmg := int(p.fx.get("dmg", 0))
	if p.fx.get("echo", 0):
		dmg = int(h.last_dmg)
	if dmg <= 0:
		return 0
	if body.habit == "pounce" and h.block == 0:
		dmg += 2
	if p.fx.has("vs_debt") and h.debt > 0:
		dmg += int(p.fx.vs_debt)
	return (dmg + ferocity() + time_bonus()) * int(p.fx.get("hits", 1))

# ---------------------------------------------------------------- the hunter's turn

func _start_turn() -> void:
	turn += 1
	h.materials = []
	h.storm_ready = false
	h.new_loot = 0
	var held := mini(8,h.block) if h.pact == "mirror" else 0
	h.block = int(h.get("harvest_guard",0)) + held
	h.harvest_guard = 0
	h.half_now = h.half_block
	h.half_block = 0
	attacked = false
	hit_part = false
	stats.turn0 = stats.body + stats.parts
	h.power = POWER + h.carry + h.power_next - h.power_minus
	h.power = maxi(0, h.power)
	h.carry = 0
	h.power_next = 0
	h.power_minus = 0
	coat = ""
	if cls != "execut" or last_target < 0:
		last_target = -99
		streak = 0
	var n: int = HAND - int(h.draw_minus)
	if h.pact == "ember":
		h.power += 1
		n -= 1
	elif h.pact == "mirror" and turn == 1:
		h.power = maxi(0,h.power-1)
	if h.get("momentum", false):
		h.momentum = false
		h.power += 1
		n += 1
		_ev({"t":"momentum"})
	if turn == 1:
		n -= int(place.get("first_draw_minus", 0))
		n += chv("draw_first")
	h.draw_minus = 0
	played = 0
	slope_used = false
	if place.has("start_block"):
		h.block += int(place.start_block)
	h.block += chv("block_start")
	if turn == 1:
		h.power += chv("power_first")
		h.block += chv("guard_first")
	if rule() == "tab":
		h.power += 1
	if rule() == "lullaby":
		h.lull = 2 if rule_part_alive() else 1
	draw(n)
	for k in h.knock:
		if not hand.is_empty():
			var c = hand.pop_at(rng.randi() % hand.size())
			discard.append(c)
			_ev({"t": "knock", "card": c.id})
	h.knock = 0
	if body.get("rule", "") == "water" and water >= 3:
		var n_drown := mini(water / 3, maxi(0, hand.size() - 1))
		for k in n_drown:
			var c = hand.pop_back() if k % 2 == 0 else hand.pop_front()
			discard.append(c)
			_ev({"t": "drown", "card": c.id})
	for p in parts:
		p.slip_used = false
		p.mirror_used = false
	if h.deal > 0:
		for k in h.deal:
			hand.append(_card("dogovor"))
		_ev({"t": "deal", "n": h.deal})
		h.deal = 0
	if h.infect > 0:
		_blow_hunter(h.infect, {}, false, true)
		_ev({"t": "infect", "dmg": h.infect})
		h.infect -= 1
		if result != "":
			return
	for c in hand:
		if not c.get("kept", false):
			c.tax = 0
		c.kept = false
	if h.tax > 0 and not hand.is_empty():
		hand[rng.randi() % hand.size()].tax = h.tax
		h.tax = 0
	if h.lock > 0 and not hand.is_empty():
		hand[rng.randi() % hand.size()].tax += 9
		_ev({"t": "lock"})
		h.lock = 0
	for k in mini(h.lull, hand.size()):
		var best := -1
		for i in hand.size():
			if hand[i].tax >= 9:
				continue
			if best < 0 or int(card_def(hand[i]).get("cost", 0)) > int(card_def(hand[best]).get("cost", 0)):
				best = i
		if best >= 0:
			hand[best].tax += 9
			_ev({"t": "lull"})
	h.lull = 0
	if h.door > 0:
		for c in hand:
			if card_def(c).has("block"):
				c.tax += 1
		_ev({"t": "door"})
		h.door = 0
	if h.swap > 0 and hand.size() >= 2:
		var a := rng.randi() % hand.size()
		var b2 := (a + 1 + rng.randi() % (hand.size() - 1)) % hand.size()
		hand[a].tax += 1
		hand[b2].tax -= 1
		_ev({"t": "swap"})
		h.swap = 0
	h.dark_now = h.dark
	h.dark = 0
	h.last_stand = combo("rally") and h.hp * 3 <= h.max and not h.get("rallied",false)
	h.weak_played = false
	h.guard_played = false
	_ev({"t": "turn", "n": turn})

func draw(n: int) -> void:
	for k in n:
		if draw_pile.is_empty():
			if discard.is_empty():
				return
			draw_pile = discard
			discard = []
			_shuffle(draw_pile)
		var idx := 0
		if not draw_script.is_empty():
			var want: String = draw_script.pop_front()
			idx = draw_pile.find_custom(func(c): return c.id == want)
			if idx < 0:
				push_error("scripted draw: %s is not in the pile" % want)
				idx = 0
		hand.append(draw_pile.pop_at(idx))

const TOLL := 3

func toll_every() -> int:
	return 3 if rule_part_alive() else 5

## The Mistress allows three cards a turn while her veil holds.
func manners_full() -> bool:
	return rule() == "manners" and rule_part_alive() and played >= 3

func play(ci: int, target: int) -> bool:
	if not can_play(ci, target):
		return false
	var c: Dictionary = hand[ci]
	var paid := cost_of(c)
	if paid > h.power:
		var owe: int = (paid - h.power) * BLOOD
		h.hp -= owe
		stats.dmg_taken += owe
		_ev({"t": "blood", "n": owe})
		paid = h.power
	h.power -= paid
	hand.remove_at(ci)
	var d := card_def(c)
	played += 1
	toll += 1
	_ev({"t": "play", "card": c.id, "target": target})
	if rule() == "tab" and int(d.get("cost", 0)) >= 2:
		h.debt += 2
		_ev({"t": "debt", "n": h.debt})
	_resolve(d, target)
	if result == "" and rule() == "toll" and toll % toll_every() == 0:
		_ev({"t": "toll"})
		_blow_hunter(TOLL, {}, false, true)
	if d.get("exhaust", 0):
		gone.append(c)
	else:
		discard.append(c)
	return true

## The alchemist's belt: a vial plays for free, once a fight.
func can_play_belt(bi: int, target: int) -> bool:
	if result != "" or bi < 0 or bi >= belt.size() or belt[bi].used:
		return false
	return target in targets_for(belt[bi])

func play_belt(bi: int, target: int) -> bool:
	if not can_play_belt(bi, target):
		return false
	belt[bi].used = true
	_ev({"t": "belt", "card": belt[bi].id, "target": target})
	_resolve(D.card(belt[bi].id), target)
	return true

## The reserve: two cards on the belt, taken into the hand once a fight.
func can_use_reserve() -> bool:
	return result == "" and not reserve_used and not reserve.is_empty() and not place.get("no_reserve", 0)

func use_reserve() -> bool:
	if not can_use_reserve():
		return false
	reserve_used = true
	hand.append_array(reserve)
	reserve = []
	_ev({"t": "reserve"})
	return true

func _resolve(d: Dictionary, target: int) -> void:
	if d.has("block"):
		_gain_block(int(d.block))
	if d.has("natisk_block"):
		_gain_block(streak * NATISK + int(d.natisk_block))
		streak = 0
		last_target = -99
	if d.has("energy"):
		h.power += int(d.energy)
	if d.has("power_next"):
		h.power_next += int(d.power_next)
	if d.has("heal"):
		h.hp = mini(h.max, h.hp + int(d.heal) * int(place.get("heal_mul", 1)))
	if d.has("coat"):
		coat = d.coat
		_ev({"t": "coat", "mat": coat})
	if d.has("reveal"):
		for p in parts:
			p.silhouette = false
	if d.has("purge"):
		_purge(int(d.purge))
	if target >= 0 and d.has("trap"):
		parts[target].traps.append(d.trap.duplicate())
		_ev({"t": "trap", "part": target})
	if d.has("trap_all"):
		for i in alive_parts():
			parts[i].traps.append({"dmg": int(d.trap_all), "mat": ""})
	if target >= 0 and d.has("mark"):
		parts[target].mark += int(d.mark)
	if target >= 0 and d.has("lure"):
		cyc = target
		_ev({"t": "lure", "part": target})
	if target >= 0 and (d.has("skip") or d.has("cancel")):
		parts[target].skip += 1
	if target >= 0 and d.has("turn"):
		parts[target].turned += 1
	if d.has("dmg") and not d.has("prayer"):
		var mat: String = coat if coat != "" else d.get("mat", "")
		if d.get("target", "") == "all":
			for i in alive_parts():
				_hit(i, int(d.dmg), mat, {"natisk": false, "area_card":true})
				if result != "":
					return
		else:
			for k in int(d.get("hits", 1)):
				if target != -1 and not alive(target):
					break
				var base := int(d.dmg)
				if d.has("bonus_open"):
					base += int(d.bonus_open)
				if place.has("first_hit_plus") and not slope_used:
					slope_used = true
					base += int(place.first_hit_plus)
				var r := _hit(target, base, mat, d)
				if result != "":
					return
				if r.passed and target >= 0:
					if d.has("poison"):
						parts[target].poison += int(d.poison) + chv("poison_plus")
					if d.has("bleed_plus"):
						bleed_plus += int(d.bleed_plus)
						_ev({"t": "bleed_plus"})
				if target >= 0 and r.overflow > 0 and (cls == "execut" or d.has("execute")):
					var over: int = r.overflow * (2 if d.has("execute") and cls == "execut" else 1)
					_ev({"t": "overkill", "dmg": over})
					_hit(-1, over, "", {"natisk": false, "no_cover": true})
	if d.has("blood"):
		h.hp -= int(d.blood)
		stats.dmg_taken += int(d.blood)
		_ev({"t": "blood", "n": int(d.blood)})
		if h.hp <= 0:
			h.hp = 1
	if d.has("faith"):
		h.faith = mini(FAITH_CAP, h.faith + int(d.faith))
		_ev({"t": "faith", "n": h.faith})
	if d.has("prayer"):
		var pd: int = int(d.get("dmg", 0)) + int(d.prayer) * int(h.faith)
		_ev({"t": "prayer", "faith": h.faith, "dmg": pd})
		h.faith = 0
		body.hallowed = 1
		_hit(-1, pd, "", {"natisk": false, "no_cover": true, "strip": 1, "prayer": 1})
		if result != "":
			return
	if d.has("debt"):
		h.debt += int(d.debt)
		_ev({"t": "debt", "n": h.debt})
	if d.has("dmg"):
		h.last_dmg = int(d.dmg)
	if d.has("draw"):
		draw(int(d.draw))
	if result == "" and h.storm_ready and not h.get("storm",false):
		h.storm = true
		h.power += 2
		var before := hand.size()
		draw(2)
		_ev({"t":"storm","draw":hand.size()-before})
		for i in alive_parts():
			_hit(i,STORM_DMG,"",{"natisk":false})
			if result != "":
				return
	# Finish the triggering card first. Its own hits cannot spend the follow-up.
	if result == "" and h.last_stand and h.guard_played and h.weak_played:
		h.last_stand = false
		h.rallied = true
		h.double_body = true
		h.power += 2
		var before := hand.size()
		draw(2)
		_ev({"t":"rally","draw":hand.size()-before})

func guard_value(n: int) -> int:
	n += chv("guard_plus")
	if h.half_now > 0:
		n = n / 2
	if place.has("block_mul"):
		n = int(floor(n * float(place.block_mul)))
	return n

func _gain_block(n: int) -> void:
	n = guard_value(n)
	h.block += n
	if n > 0:
		h.guard_played = true
		_try_reap()

func _try_reap() -> void:
	if combo("reap") and h.new_loot >= 2 and h.guard_played and not h.get("reaped",false):
		h.reaped = true
		h.reap = REAP_DMG
		_harvest("reap",0,REAP_GUARD)

func _purge(n: int) -> void:
	for pile in [hand, discard, draw_pile]:
		for i in range(pile.size() - 1, -1, -1):
			if n > 0 and pile[i].id == "porcha":
				pile.remove_at(i)
				n -= 1

## One hit of the hunter on target t. opts: natisk (default true), keep_natisk, natisk_x2, no_cover, strip.
func _hit(t: int, base: int, mat: String, opts: Dictionary) -> Dictionary:
	var tgt: Dictionary = body if t == -1 else parts[t]
	# a decoy takes the hits aimed at the part it guards
	if t >= 0:
		var cv := cover_of(t)
		if cv >= 0 and parts[cv].decoy:
			_ev({"t": "decoy", "part": cv, "from": t})
			t = cv
			tgt = parts[t]
	var weak_hit: bool = mat != "" and mat == tgt.weak and not (mat == "fire" and place.get("no_fire", 0))
	var d := base
	var use_natisk: bool = opts.get("natisk", true)
	if use_natisk:
		attacked = true
		if t >= 0:
			hit_part = true
		if t == last_target:
			streak += 1
		elif not (opts.get("keep_natisk", 0) and last_target != -99):
			streak = 0
		last_target = t
	if use_natisk and h.evade > 0:
		h.evade = 0
		_ev({"t": "evade", "target": t})
		return {"dmg": 0, "passed": false, "overflow": 0}
	# a prayer is an exorcism: the anchors do not hold it
	if t == -1 and body.habit == "anchors" and anchored() and not opts.get("prayer", 0):
		_ev({"t": "anchored"})
		return {"dmg": 0, "passed": false, "overflow": 0}
	if t >= 0 and tgt.fx.get("slip", 0) and not tgt.get("slip_used", false) and use_natisk:
		tgt.slip_used = true
		_ev({"t": "slip", "target": t})
		return {"dmg": 0, "passed": false, "overflow": 0}
	var foreign: bool = mat != "" and mat == tgt.foreign
	if foreign:
		fer_extra += 1
		_ev({"t": "foreign", "target": t, "mat": mat})
		return {"dmg": 0, "passed": false, "overflow": 0}
	if mat != "" and use_natisk:
		d += chv("mat_" + mat)
	if use_natisk and not opts.get("prayer", 0):
		d += chv("body_plus") if t == -1 else chv("part_plus")
	if use_natisk or opts.get("area_card",false) or opts.get("prayer",false):
		if h.pact == "bone":
			d = maxi(0,d + (5 if t >= 0 else -3))
		var extra := mini(chv("guard_strike"), int(h.block) / 2) if t == -1 else chv("cut_fury") * trophies.size()
		if extra > 0:
			d += extra
			_ev({"t":"charm_hit","id":"mill_mirror" if t == -1 else "wolf_beads","n":extra})
	if weak_hit:
		d += WEAK + chv("weak_plus")
		_ev({"t": "weak", "target": t, "mat": mat})
	if use_natisk and streak > 0:
		var step := (NATISK + chv("natisk_plus")) * (2 if (opts.get("natisk_x2", 0) and weak_hit) else 1)
		var bonus := mini(streak * step, NATISK_CAP * (2 if opts.get("natisk_x2", 0) else 1))
		d += bonus
		_ev({"t": "natisk", "bonus": bonus})
	d += int(tgt.get("mark", 0))
	if not opts.get("no_cover", false) and cover_of(t) >= 0:
		d = d / 2
		_ev({"t": "covered", "target": t, "by": cover_of(t)})
	if t == -1 and d > 0:
		for i in alive_parts():
			if parts[i].fx.get("fly", 0):
				d = d / 2
				_ev({"t": "fly"})
				break
	if d > 0 and use_natisk:
		for i in alive_parts():
			var dc := int(parts[i].fx.get("dodge_cost", 0))
			if dc > 0 and int(opts.get("cost", 0)) >= dc:
				d = d / 2
				_ev({"t": "dodge"})
				break
	if opts.get("strip", 0):
		tgt.armor = 0
	var soak := mini(tgt.armor, d)
	tgt.armor -= soak
	d -= soak
	var passed := d > 0
	var overflow := 0
	if d > 0:
		if weak_hit and mturn < turn:
			h.weak_played = true
		if combo("storm") and not h.get("storm",false) and mat != "" and mturn < turn and (use_natisk or opts.get("area_card",false)) and mat not in h.materials:
			h.materials.append(mat)
			if h.materials.size() >= 3 and weak_hit:
				h.storm_ready = true
		if t == -1 and h.reap > 0 and (use_natisk or opts.get("prayer",false)):
			d += h.reap
			h.reap = 0
			_ev({"t":"reap_hit"})
		if t == -1 and h.get("double_body",false) and (use_natisk or opts.get("prayer",false)):
			h.double_body = false
			d *= 2
			_ev({"t":"double_body","n":d})
		var before: int = tgt.hp
		tgt.hp -= d
		if use_natisk:
			stats.big = maxi(stats.big, d)
		overflow = maxi(0, d - before)
		if t == -1:
			stats.body += mini(d, before)
		else:
			stats.parts += mini(d, before)
	_ev({"t": "hit", "target": t, "dmg": d, "mat": mat})
	if passed and t >= 0 and tgt.fx.get("mirror", 0) and not tgt.get("mirror_used", false) and use_natisk:
		tgt.mirror_used = true
		_ev({"t": "mirror", "part": t})
		_blow_hunter(maxi(1, d / 2), {}, false, true)
		if result != "":
			return {"dmg": d, "passed": passed, "overflow": overflow}
	# alchemist: two different materials on one part react
	if passed and t >= 0 and cls == "alch" and mat != "" and not parts[t].cut:
		var other := false
		for m in parts[t].mats:
			if m != mat:
				other = true
		if other:
			parts[t].mats = {}
			parts[t].hp -= REACTION
			stats.parts += REACTION
			_ev({"t": "reaction", "part": t})
		else:
			parts[t].mats[mat] = true
	if t >= 0 and parts[t].hp <= 0 and not parts[t].cut:
		_cut(t)
	elif t == -1 and body.hp <= 0:
		_win()
	return {"dmg": d, "passed": passed, "overflow": overflow}

func _cut(i: int) -> void:
	var p: Dictionary = parts[i]
	if chv("heal_cut") > 0:
		h.hp = mini(h.max, h.hp + chv("heal_cut"))
	p.cut = true
	p.hp = 0
	p.silhouette = false
	p.quiet = _in_trap and cls == "trap"
	if cls == "inq" and h.faith > 0:
		h.faith = 0
		_ev({"t": "faith_lost"})
	p.traps = []
	p.poison = 0
	stats.cut += 1
	_ev({"t": "cut", "part": i, "trophy": not p.regrown})
	if i == omen_target() and omen_live():
		h.omen_broken = true
		_ev({"t":"omen_broken","kind":p.omen})
	if not p.regrown:
		trophies.append([p.fam, p.id])
		h.new_loot += 1
		_try_reap()
		if trophies.size() == 1 and chv("first_heal") > 0:
			_harvest("remedy",chv("first_heal"),0)
		if chv("cut_momentum") > 0:
			h.momentum = true
		if p.has("mutation"):
			if p.mutation == "bark":
				_harvest("bark",0,BARK_GUARD)
			else:
				_harvest("sap",SAP_HEAL,0)
		if chv("contract") > 0 and full_haul():
			_harvest("haul",HAUL_HEAL,HAUL_GUARD)
	if body.habit == "hearth":
		for j in alive_parts():
			parts[j].hp = mini(parts[j].max, parts[j].hp + 3)
		if not alive_parts().is_empty():
			_ev({"t": "habit"})
	if body.habit == "regrow" and not p.regrown:
		p.regrow_in = REGROW_TURNS
	if p.on_cut.has("burst"):
		_blow_hunter(int(p.on_cut.burst), {}, false)
	if body.habit == "postmortem" and not p.regrown:
		p.postmortem = 1
	if not p.get("held", []).is_empty():
		discard.append_array(p.held)
		p.held = []
		_ev({"t": "released", "part": i})
	if cyc == i:
		cyc = _next_alive(i)
	if alive_parts().is_empty():
		cyc = -1

func _harvest(source: String, heal: int, guard: int) -> void:
	var gained := mini(heal, int(h.max) - int(h.hp))
	h.hp += gained
	# Traps and reflected damage can earn a trophy after the enemy has struck.
	var deferred := mturn == turn and guard > 0
	if deferred:
		h.harvest_guard = int(h.get("harvest_guard",0)) + guard
	else:
		h.block += guard
	_ev({"t":"harvest","source":source,"heal":gained,"guard":guard,"deferred":deferred})

func _win() -> void:
	stats.peak = maxi(stats.peak, stats.body + stats.parts - stats.turn0)
	if result == "" and not body.get("revived", false):
		for i in alive_parts():
			if parts[i].fx.get("revive", 0):
				body.revived = true
				body.hp = maxi(1, int(round(body.max * REVIVE_SHARE)))
				_ev({"t": "revive", "part": i})
				return
	if result == "":
		result = "win"
		_ev({"t": "win"})

func end_turn() -> void:
	if result != "":
		return
	stats.peak = maxi(stats.peak, stats.body + stats.parts - stats.turn0)
	for c in hand:
		if card_def(c).has("rot"):
			_blow_hunter(int(card_def(c).rot), {}, false, true)
	if h.roots > 0:
		var keep := []
		for k in mini(2, hand.size()):
			var c = hand.pop_back()
			c.kept = true
			keep.append(c)
		discard.append_array(hand)
		hand = keep
		h.draw_minus += keep.size()
		h.roots = 0
		_ev({"t": "roots"})
	else:
		discard.append_array(hand)
		hand = []
	if result != "":
		return
	if cls == "inq" and not hit_part:
		h.faith = mini(FAITH_CAP, h.faith + 1)
		_ev({"t": "faith", "n": h.faith})
	if cls == "execut":
		h.carry = mini(CARRY_CAP, h.power)
		if not attacked:
			last_target = -99
			streak = 0
	# poison on parts
	for i in alive_parts():
		if parts[i].poison > 0:
			parts[i].hp -= parts[i].poison
			stats.parts += parts[i].poison
			_ev({"t": "poison", "part": i, "dmg": parts[i].poison})
			parts[i].poison -= 1
			if parts[i].hp <= 0:
				_cut(i)
	# bleeding: past armour
	var bl := bleeding()
	if bl > 0:
		body.hp -= bl
		stats.body += bl
		_ev({"t": "bleed", "dmg": bl})
		if body.hp <= 0:
			_win()
			return
	var before_reply: int = stats.dmg_taken
	_monster_turn()
	if result == "" and h.mode == "watch" and stats.dmg_taken > before_reply:
		h.flame -= 1
		_ev({"t":"flame","left":h.flame})
		if h.flame == 0:
			result = "fled"
	if result == "" and signature_live("elder") and not h.weak_played and body.hp < body.max:
		var before_heal: int = body.hp
		_heal_body(7)
		if body.hp > before_heal:
			_ev({"t":"mend","n":body.hp-before_heal})
	# Even a trap on the final enemy action can avert the omen.
	_resolve_omen()
	body.hallowed = 0
	if result == "" and h.mode != "" and turn >= JOB_TURNS:
		result = "win" if h.mode == "watch" else "fled"
		_ev({"t":h.mode})
		return
	if result == "" and turn >= DAWN:
		result = "fled"
		_ev({"t": "dawn"})
		return
	if result == "":
		_start_turn()

# ---------------------------------------------------------------- the monster's turn

func _next_alive(from: int) -> int:
	var n := parts.size()
	for k in range(1, n + 1):
		var i := (from + k) % n if from >= 0 else k - 1
		if i < n and not parts[i].cut:
			return i
	return -1

func _monster_turn() -> void:
	mturn += 1
	if cls == "inq":
		h.faith = mini(FAITH_CAP, h.faith + maxi(1, alive_parts().size() - 1))
		_ev({"t": "faith", "n": h.faith})
	body.armor = 0
	for p in parts:
		p.armor = 0
	if (body.habit == "noon" and turn % 3 == 0) or (body.habit == "spindle" and played >= 3):
		_ev({"t": "habit"})
	for i in parts.size():
		var pm: Dictionary = parts[i]
		if pm.cut and pm.get("postmortem", 0) > 0:
			pm.postmortem = 0
			var pd := int(pm.fx.get("dmg", 0))
			if pd > 0:
				_ev({"t": "postmortem", "part": i})
				_blow_hunter(pd, {}, true)
				if result != "":
					return
	if cyc < 0 or not alive(cyc):
		cyc = _next_alive(cyc)
	if cyc < 0:
		_ev({"t": "agony"})
		_blow_hunter(AGONY + ferocity() + time_bonus(), {}, true)
	else:
		var actor := cyc
		_act(actor)
		if result == "" and alive(actor) and parts[actor].fx.get("double", 0):
			var nx := _next_alive(actor)
			if nx >= 0 and nx != actor:
				_act(nx)
		if result == "":
			cyc = _next_alive(actor)
	if result != "":
		return
	if body.get("rule", "") == "water":
		water += 1
		for i in alive_parts():
			water += int(parts[i].fx.get("water", 0))
		_ev({"t": "water", "level": water})
	# habits that tick every turn
	_district_habit()
	if body.habit == "curse" and mturn % CURSE_EVERY == 0:
		discard.append(_card("porcha"))
		_ev({"t": "curse"})
	if body.habit == "grow":
		for i in alive_parts():
			parts[i].max += GROW
			parts[i].hp += GROW
		if not alive_parts().is_empty():
			_ev({"t": "grow"})
	if rule() == "thicket" and rule_part_alive():
		var seen := alive_parts().filter(func(i): return not parts[i].silhouette and parts[i].fam != body.fam)
		if not seen.is_empty():
			parts[seen[rng.randi() % seen.size()]].silhouette = true
			_ev({"t": "thicket"})
	if body.habit == "brood":
		var breeding := alive_parts().any(func(i): return parts[i].fx.get("breed", 0))
		if rule() == "queen" and rule_part_alive():
			breeding = true
		if breeding or mturn % BROOD_EVERY == 0:
			_revive_one(0.6, "brood")
	if body.habit == "deal" and mturn % 2 == 0:
		h.deal += 1
	if h.debt > 0 and rule() == "tab" or h.debt > 0 and body.habit == "deal" or h.debt > 0 and alive_parts().any(func(i): return parts[i].fx.get("collect", 0)):
		var mult := 2 if alive_parts().any(func(i): return parts[i].fx.get("collect", 0)) else 1
		var pay: int = h.debt * mult
		h.debt = 0
		_ev({"t": "collect", "dmg": pay})
		_blow_hunter(pay, {}, false, true)
		if result != "":
			return
	if body.habit == "regrow":
		for i in parts.size():
			var p: Dictionary = parts[i]
			if p.cut and p.regrow_in > 0:
				p.regrow_in -= 1
				if p.regrow_in == 0:
					p.cut = false
					p.regrown = true
					p.max = maxi(1, int(round(p.max * REGROW_SHARE)))
					p.hp = p.max
					_ev({"t": "regrow", "part": i})
					if cyc < 0:
						cyc = i
	for i in alive_parts():
		var p: Dictionary = parts[i]
		if p.flee > 0 and h.mode == "" and not place.get("no_flee", 0):
			p.flee -= 1
			if p.flee == 0:
				result = "fled"
				_ev({"t": "fled"})
				return

func _district_habit() -> void:
	match body.habit:
		"song":
			if mturn % 2 == 0 and alive_parts().size() >= 2:
				h.draw_minus += 1
				_ev({"t":"habit"})
		"tide":
			if mturn % 2 == 0:
				body.armor += 5
				_ev({"t":"habit"})
		"bog":
			if h.power > 0 and body.hp < body.max and not body.get("hallowed",0):
				_heal_body(4)
				_ev({"t":"habit"})
		"steam":
			if mturn % 3 == 0:
				h.half_block = 1
				_ev({"t":"habit"})
		"nightmare":
			if mturn % 2 == 0 and not hit_part:
				h.lull = 1
				_ev({"t":"habit"})

func _act(i: int) -> void:
	var p: Dictionary = parts[i]
	p.silhouette = false
	# traps spring first
	var traps: Array = p.traps
	p.traps = []
	var cancel := false
	for tr in traps:
		_ev({"t": "trap_fire", "part": i})
		_in_trap = true
		_hit(i, int(tr.dmg) + chv("trap_plus"), tr.get("mat", ""), {"natisk": false})
		_in_trap = false
		if tr.get("cancel", 0):
			cancel = true
		if result != "" or p.cut:
			return
	if p.skip > 0:
		p.skip -= 1
		_ev({"t": "skip", "part": i})
		return
	if p.turned > 0:
		p.turned -= 1
		var own := (int(p.fx.get("dmg", 0)) + ferocity() + time_bonus()) * int(p.fx.get("hits", 1))
		_ev({"t": "turned", "part": i, "dmg": own})
		if own > 0:
			_hit(-1, own, "", {"natisk": false, "no_cover": true})
		return
	if cancel:
		_ev({"t": "cancel", "part": i})
		return
	_ev({"t": "act", "part": i})
	var fx: Dictionary = p.fx
	if fx.has("body_armor"):
		body.armor += int(fx.body_armor)
	if fx.has("heal_parts"):
		for j in alive_parts():
			if j != i:
				parts[j].hp = mini(parts[j].max, parts[j].hp + int(fx.heal_parts))
	if fx.has("fer_plus"):
		fer_extra += int(fx.fer_plus)
	if fx.has("curse"):
		for k in int(fx.curse):
			discard.append(_card("porcha"))
		_ev({"t": "curse"})
	if fx.has("night") and time < 2:
		time += 1
		_ev({"t": "night", "time": time})
	if fx.has("dark"):
		h.dark = 1
	if fx.has("door"):
		h.door = 1
	if fx.has("roots"):
		h.roots = 1
	if fx.has("swap"):
		h.swap = 1
	if fx.has("evade"):
		h.evade = 1
	if fx.has("deal"):
		h.deal += int(fx.deal)
	if fx.has("parts_armor"):
		for j in alive_parts():
			parts[j].armor += int(fx.parts_armor)
	if fx.has("heal_body"):
		_heal_body(int(fx.heal_body))
		_ev({"t": "heal_body", "n": int(fx.heal_body)})
	if fx.has("renest"):
		_revive_one(0.4, "renest")
	if fx.has("raise"):
		_revive_one(0.5, "raise")
	if fx.has("shroud"):
		for j in alive_parts():
			if j != i and not parts[j].has("signature") and not (omen_live() and j == omen_target()):
				parts[j].silhouette = true
		_ev({"t": "shroud"})
	if fx.has("grab"):
		if not draw_pile.is_empty():
			if not p.has("held"):
				p.held = []
			p.held.append(draw_pile.pop_at(rng.randi() % draw_pile.size()))
			_ev({"t": "grab", "part": i})
	if fx.has("steal"):
		var pile: Array = draw_pile if not draw_pile.is_empty() else discard
		if not pile.is_empty():
			var st = pile.pop_at(rng.randi() % pile.size())
			gone.append(st)
			_ev({"t": "steal", "card": st.id})
	if fx.has("joints"):
		var al := alive_parts()
		if al.size() >= 2:
			var a: int = al[rng.randi() % al.size()]
			var b2: int = al[(al.find(a) + 1) % al.size()]
			var ha: int = parts[a].hp
			parts[a].hp = mini(parts[a].max, parts[b2].hp)
			parts[b2].hp = mini(parts[b2].max, ha)
			_ev({"t": "joints"})
	var dmg := int(fx.get("dmg", 0))
	if fx.get("echo", 0):
		dmg = int(h.last_dmg)
	if dmg > 0 and body.habit == "pounce" and h.block == 0:
		dmg += 2
		_ev({"t":"habit"})
	if fx.has("vs_debt") and h.debt > 0:
		dmg += int(fx.vs_debt)
	if dmg > 0:
		for k in int(fx.get("hits", 1)):
			_blow_hunter(dmg + ferocity() + time_bonus(), fx, true)
			if result != "":
				return
		if chv("thorns") > 0 and not p.cut:
			_ev({"t": "thorns", "part": i})
			_hit(i, chv("thorns"), "", {"natisk": false, "no_cover": true})
			if result != "":
				return
	if fx.has("ramp"):
		p.fx.dmg = int(p.fx.get("dmg", 0)) + int(fx.ramp)

## A severed part rises again with a share of its toughness and gives no second trophy.
func _revive_one(share: float, why: String) -> void:
	for i in parts.size():
		var q: Dictionary = parts[i]
		if q.cut and q.get("postmortem", 0) == 0 and not q.regrown:
			q.cut = false
			q.regrown = true
			q.max = maxi(1, int(round(q.max * share)))
			q.hp = q.max
			_ev({"t": "regrow", "part": i, "why": why})
			if cyc < 0:
				cyc = i
			return

## A blow on the hunter. fx carries the part's on-hit effects; habit: the body family's habit applies.
## The beast mends its body - unless a prayer has hallowed the wound this round.
func _heal_body(n: int) -> void:
	if body.get("hallowed", 0) > 0:
		_ev({"t": "hallowed"})
		return
	body.hp = mini(body.max, body.hp + n)

func _blow_hunter(d: int, fx: Dictionary, habit: bool, through := false) -> void:
	if fx.has("bonus_open") and h.block == 0:
		d += int(fx.bonus_open)
	if fx.has("strip_block") and h.block > 0:
		h.block = 0
		_ev({"t": "strip_block"})
	if not through and not (fx.has("pierce") and h.block <= int(fx.pierce)):
		var soak := mini(h.block, d)
		h.block -= soak
		d -= soak
	if d <= 0:
		_ev({"t": "blocked"})
		return
	h.hp -= d
	stats.dmg_taken += d
	_ev({"t": "hurt", "dmg": d})
	if fx.has("draw_minus"):
		h.draw_minus += int(fx.draw_minus)
	if fx.has("power_minus"):
		h.power_minus += int(fx.power_minus)
	if fx.has("half_block"):
		h.half_block = 1
	if fx.has("tax"):
		h.tax += int(fx.tax)
	if fx.has("lock"):
		h.lock += 1
	if fx.has("lull"):
		h.lull = 1
	if fx.has("infect"):
		h.infect += int(fx.infect)
	if fx.has("venom"):
		h.infect += int(fx.venom)
	if fx.has("knock"):
		h.knock += int(fx.knock)
	if fx.has("drain2"):
		_heal_body(d * 2)
	if habit and body.habit == "knock" and d >= KNOCK_AT:
		h.knock += 1
	if habit and body.habit == "drain":
		_heal_body(d)
	if habit and body.habit == "frost":
		h.tax += 1
		_ev({"t":"habit"})
	if h.hp <= 0:
		h.hp = 0
		result = "lose"
		_ev({"t": "lose"})

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func _ev(e: Dictionary) -> void:
	ev.append(e)
