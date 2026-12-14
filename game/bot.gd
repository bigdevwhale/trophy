extends RefCounted
## Bots for balance runs. Three characters:
##   greedy   - wants every trophy, kills the body last;
##   cautious - cuts what hurts, blocks, kills the body as soon as bleeding allows;
##   balanced - between the two; the classes are compared on this one.
## A turn is played one action at a time: every playable action is tried on a copy of the fight and scored.
## The bot sees the true monster (silhouettes included): it measures the rules, not the guessing.

const D = preload("res://game/data.gd")

const STYLE := {
	"greedy": {"trophy": 34.0, "danger": 0.6, "body": 0.45, "inc": 1.1, "hp": 1.6, "low_hp": 0.35},
	"cautious": {"trophy": 9.0, "danger": 2.2, "body": 1.4, "inc": 2.0, "hp": 2.2, "low_hp": 0.6},
	# the measured player: takes a trophy when it is worth the health; class differences are read off this one
	"balanced": {"trophy": 18.0, "danger": 1.6, "body": 1.0, "inc": 1.6, "hp": 1.9, "low_hp": 0.45},
}

## With honest on, the bot does not see through silhouettes: it weighs its moves on a copy of the fight where
## every silhouette is a part of unknown weakness with an ordinary blow, as a player would see it.
## Off by default: the balance tests measure the rules, the trail test measures what knowledge is worth.
static var honest := false

static func _view(b):
	if not honest:
		return b
	var v = b.clone()
	for p in v.parts:
		if p.silhouette and not p.cut:
			p.weak = ""
			p.foreign = ""
			p.fx = {"dmg": 4}
	return v

static func play_turn(b, style: String) -> void:
	var guard := 0
	while b.result == "" and guard < 14:
		guard += 1
		var real = b
		b = _view(real)
		var base := score(b, style)
		var best = null
		var best_s := base + 0.01
		for ci in b.hand.size():
			for t in b.targets_for(b.hand[ci]):
				if not b.can_play(ci, t):
					continue
				var c = b.clone()
				c.play(ci, t)
				var s := score(c, style)
				if s > best_s:
					best_s = s
					best = ["hand", ci, t]
		for bi in b.belt.size():
			for t in b.targets_for(b.belt[bi]):
				if not b.can_play_belt(bi, t):
					continue
				var c = b.clone()
				c.play_belt(bi, t)
				var s := score(c, style) - 2.0   # a vial is spent for good: only when it is worth it
				if s > best_s:
					best_s = s
					best = ["belt", bi, t]
		if b.can_use_reserve() and b.h.hp < b.h.max * 0.5:
			best = ["reserve", 0, 0] if best == null else best
		b = real
		if best == null:
			break
		match best[0]:
			"hand":
				b.play(best[1], best[2])
			"belt":
				b.play_belt(best[1], best[2])
			"reserve":
				b.use_reserve()
	b.end_turn()

static func fight(b, style: String, max_turns := 40) -> void:
	while b.result == "" and b.turn < max_turns:
		play_turn(b, style)

## How good a position is for this character.
static func score(b, style: String) -> float:
	var w: Dictionary = STYLE[style]
	if b.result == "lose":
		return -100000.0
	var s := 0.0
	var troph: float = w.trophy
	if b.h.hp < b.h.max * w.low_hp:
		troph *= 0.3
	s += b.trophies.size() * troph
	# spent tricks of the beast count as progress (a miss eaten, a slip used up)
	s -= b.h.get("evade", 0) * 3.0
	for p in b.parts:
		if p.get("slip_used", false):
			s += 2.0
	if b.result == "win":
		return 10000.0 + s + b.h.hp * w.hp * 3.0
	if b.result == "fled":
		return 2000.0 + s + b.h.hp * w.hp
	s += b.h.hp * w.hp
	# debt and infection are damage already on its way
	var owed: int = int(b.h.get("debt", 0)) * (2 if b.alive_parts().any(func(i): return b.parts[i].fx.get("collect", 0)) else 1) + int(b.h.get("infect", 0))
	s -= owed * w.inc
	if b.cls == "inq":
		# faith is a prayer's damage waiting to land on the body (3 a point, worth less until it lands),
		# and every whole part is faith to come
		s += int(b.h.get("faith", 0)) * 1.8 * w.body
		s += b.alive_parts().size() * 4.0 * w.body
	var inc := maxi(0, b.intent_damage() - b.h.block) + (owed if owed >= b.h.hp else 0)
	s -= inc * w.inc * (2.0 if inc >= b.h.hp else 1.0)
	var parts_alive: int = b.alive_parts().size()
	var body_w: float = w.body * (0.35 if parts_alive > 0 and style == "greedy" and b.h.hp >= b.h.max * w.low_hp else 1.0)
	s += (b.body.max - b.body.hp) * body_w
	s += b.bleeding() * body_w * 1.5
	for i in b.parts.size():
		var p: Dictionary = b.parts[i]
		if p.cut:
			s += danger(p) * w.danger
			continue
		var share := 1.0 - float(p.hp) / float(p.max)
		s += share * (troph * 0.55 + danger(p) * w.danger * 0.5)
		for tr in p.traps:
			s += int(tr.dmg) * 0.6 + (danger(p) * 0.8 if tr.get("cancel", 0) else 0.0)
		# poison n still deals n + (n-1) + ... + 1, a mark adds to every later blow (about two more):
		# value both as damage to come on this part, never more than it has left
		var poison_left := float(p.poison * (p.poison + 1)) * 0.5 * 0.8
		var to_come := minf(float(p.hp), poison_left + p.mark * 2.0)
		s += to_come / float(p.max) * (troph * 0.55 + danger(p) * w.danger * 0.5) + p.mark * 0.4
		# the alchemist's primed part: one more material on it and it bursts
		if b.cls == "alch" and not p.mats.is_empty():
			s += minf(1.0, float(b.REACTION) / float(p.max)) * 0.6 * (troph * 0.55 + danger(p) * w.danger * 0.5)
		if p.get("turned", 0) > 0:
			s += danger(p) * w.danger * 0.8 + float(p.fx.get("dmg", 0)) * body_w
	if b.cls == "execut":
		# unspent power is carried into the next turn: a wind-up for one heavy blow
		s += mini(b.CARRY_CAP, b.h.power) * 3.0 * w.body + b.streak * 0.7
	return s

static func danger(p: Dictionary) -> float:
	var fx: Dictionary = p.fx
	var d := float(fx.get("dmg", 0)) * float(fx.get("hits", 1))
	for k in ["draw_minus", "power_minus", "half_block", "tax", "curse", "hide", "double", "fer_plus"]:
		if fx.has(k):
			d += 4.0
	for k in ["body_armor", "heal_parts", "flee"]:
		if fx.has(k):
			d += 5.0
	if p.covers != -2:
		d += 3.0
	return d

## Identical information for the packing button and first-run simulations.
static func pack_by_clues(run) -> Dictionary:
	var guess := {"body": {"weak": "none", "foreign": ""}, "parts": []}
	for key in run.known_keys():
		var fam: String = key.trim_prefix("fam:").get_slice(".", 0)
		if not D.families.has(fam):
			continue
		if key.begins_with("fam:"):
			guess.body = {"weak": D.families[fam].weak, "foreign": D.families[fam].foreign}
		else:
			guess.parts.append({"weak": D.families[fam].weak})
	if guess.body.weak == "":
		guess.body.weak = "none"
	return pack(run.arsenal, guess)

## Picks 12 cards for the bag (and 2 for the reserve) from the arsenal, knowing what the monster is weak to.
static func pack(arsenal: Array, m: Dictionary, known := true, size := 12) -> Dictionary:
	var weak := {}
	var bad := {}
	if known:
		weak[m.body.weak] = 3.0
		bad[m.body.foreign] = true
		for p in m.parts:
			weak[p.weak] = weak.get(p.weak, 0.0) + 1.0
	var scored := []
	for i in arsenal.size():
		var d := D.card(arsenal[i])
		var v := 1.0
		var mat: String = d.get("mat", "")
		if d.has("dmg"):
			v = 2.0 + float(d.dmg) * float(d.get("hits", 1)) / 4.0 / maxf(1.0, float(d.get("cost", 1)))
			if mat != "":
				v += weak.get(mat, 0.0) * 1.2
				if bad.has(mat):
					v -= 6.0
		if d.has("coat"):
			v = 3.0 + (2.0 if weak.has(d.coat) else -1.0)
			if bad.has(d.coat):
				v -= 6.0
		if d.has("trap"):
			v = 3.5 + (weak.get(d.trap.get("mat", ""), 0.0) * 1.2)
			if bad.has(d.trap.get("mat", "")):
				v -= 6.0
		if d.has("block") and not d.has("dmg"):
			v = 2.6
		scored.append([v + randf() * 0.01, i])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	# keep 3-4 guard cards
	var bag := []
	var guards := 0
	var rest := []
	for e in scored:
		var id: String = arsenal[e[1]]
		var d := D.card(id)
		var is_guard: bool = d.has("block") and not d.has("dmg")
		if is_guard and guards < 4 and bag.size() < size:
			bag.append(id)
			guards += 1
		elif not is_guard and bag.size() < size - (3 - mini(3, guards)):
			bag.append(id)
		else:
			rest.append(id)
	while bag.size() < size and not rest.is_empty():
		bag.append(rest.pop_front())
	return {"bag": bag, "reserve": rest.slice(0, 2)}
