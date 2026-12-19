extends RefCounted
## Loads data/*.json and builds monsters from a body and parts.
## Everything a fight needs comes from here; the rules live in battle.gd.

const MATS := ["silver", "salt", "aspen", "fire", "iron"]
const MAT_NAME := {
	"silver": ["серебро", "silver"], "salt": ["соль", "salt"], "aspen": ["осина", "aspen"],
	"fire": ["огонь", "fire"], "iron": ["железо", "iron"],
}
const AGES := ["young", "grown", "old"]
const TWIN_PART := 0.8        # odds a foreign part comes from a look-alike family

static var cards := {}
static var families := {}
static var classes := {}
static var places := {}
static var rig := {}
static var clues := {}
static var bosses := {}
static var story := {}
static var charms := {}
static var events := {}
static var tutorial := {}
static var relics := {}
static var bounties := {}
static var encounters := {}
static var rivals := {}
static var loaded := false

static func load_all() -> void:
	if loaded:
		return
	cards = _json("cards")
	families = _json("families")
	classes = _json("classes")
	places = _json("places")
	rig = _json("rig") if FileAccess.file_exists("res://data/rig.json") else {}
	clues = _json("clues")
	bosses = _json("bosses")
	story = _json("story")
	charms = _json("charms")
	events = _json("events")
	tutorial = _json("tutorial")
	var hunt := _json("hunt")
	relics = hunt.relics
	bounties = hunt.bounties
	encounters = hunt.encounters
	rivals = _json("rivals")
	# Both kinds of hunt rewards stay out of shops and random drops.
	for pool in [relics, bounties]:
		for id in pool:
			pool[id].rare = 2
			charms[id] = pool[id]
	charms.erase("_doc")
	events.erase("_doc")
	for k in [cards, families, clues, bosses, story]:
		k.erase("_doc")
	# every part also gives a raw trophy card: tr_<family>_<part>
	for fam in families:
		for pid in families[fam].parts:
			var t: Dictionary = families[fam].parts[pid].trophy.duplicate()
			t["pool"] = "trophy"
			t["exhaust"] = 1
			t["fam"] = fam
			t["part"] = pid
			cards["tr_%s_%s" % [fam, pid]] = t
			# the executioner forges it into a weapon that stays: iron, no longer used up, a little stronger
			var fg := t.duplicate()
			fg.erase("exhaust")
			fg["pool"] = "forged"
			fg["ru"] = "Кованое: " + t.ru
			fg["en"] = "Forged: " + t.en
			if fg.has("dmg"):
				fg["dmg"] = int(fg.dmg) + 3
				fg["mat"] = "iron"
			if fg.has("block"):
				fg["block"] = int(fg.block) + 2
			cards["fg_%s_%s" % [fam, pid]] = fg
			# the alchemist brews it: still one use, half again as strong, and it oils your weapon with the beast's own bane
			var br := t.duplicate()
			br["pool"] = "brewed"
			br["ru"] = "Отвар: " + t.ru
			br["en"] = "Brew: " + t.en
			for k in ["dmg", "block", "heal"]:
				if br.has(k):
					br[k] = int(ceil(int(br[k]) * 1.5))
			br["coat"] = families[fam].weak
			cards["br_%s_%s" % [fam, pid]] = br
	loaded = true

static func _json(name: String) -> Variant:
	var f := FileAccess.open("res://data/%s.json" % name, FileAccess.READ)
	if f == null:
		push_error("missing data/%s.json" % name)
		return {}
	return JSON.parse_string(f.get_as_text())

static func card(id: String) -> Dictionary:
	return cards.get(id, {})

static func part_def(fam: String, pid: String) -> Dictionary:
	return families[fam].parts[pid]

## A runtime part of a monster. fam is the part's own family: a foreign part keeps its family's weakness.
static func make_part(fam: String, pid: String, over := {}) -> Dictionary:
	var d := part_def(fam, pid)
	var f: Dictionary = families[fam]
	var p := {
		"id": pid, "fam": fam, "hp": int(d.hp), "max": int(d.hp), "armor": 0,
		"fx": d.fx.duplicate(), "on_cut": d.get("on_cut", {}).duplicate(),
		"weak": f.weak, "foreign": f.foreign, "value": int(d.get("value", 2)),
		"covers": -2, "decoy": false, "silhouette": false, "cut": false, "regrown": false, "regrow_in": -1,
		"traps": [], "mark": 0, "poison": 0, "mats": {}, "skip": 0, "turned": 0, "quiet": false, "flee": int(d.fx.get("flee", 0)),
	}
	for k in over:
		p[k] = over[k]
	return p

static func make_body(fam: String, age: String, over := {}) -> Dictionary:
	var f: Dictionary = families[fam]
	var hp := int(f.bodies[age].hp)
	var b := {"fam": fam, "age": age, "hp": hp, "max": hp, "armor": 0, "weak": f.weak, "foreign": f.foreign, "habit": f.habit,
		"mark": 0, "mats": {}}
	for k in over:
		b[k] = over[k]
	return b

## Builds a monster: a body of the family, native parts and foreign ones; one part may cover another or the body.
## Families named together with `fam` by one of its family signs: those a hunter may take it for.
static func lookalikes(fam: String) -> Array:
	var out := []
	for cid in clues.get("clues", {}):
		var pts: Array = clues.clues[cid].points
		if not pts.has("fam:" + fam):
			continue
		for p in pts:
			var f: String = p.trim_prefix("fam:").get_slice(".", 0)
			if f != fam and not f in out and families.has(f) and not families[f].get("boss", false):
				out.append(f)
	return out

## Foreign parts come from `kin` (the district's families) when given, so their signs point at real suspects.
static func make_monster(fam: String, age: String, native: int, foreign: int, rng: RandomNumberGenerator, kin: Array = []) -> Dictionary:
	var own: Array = families[fam].parts.keys()
	_shuffle(own, rng)
	var parts := []
	var slots := {}
	for pid in own:
		if parts.size() >= native:
			break
		if _take_slot(fam, pid, slots):
			parts.append(make_part(fam, pid))
	var others: Array = families.keys().filter(func(k): return k != fam and not families[k].get("boss", false))
	var near: Array = others.filter(func(k): return k in kin)
	if not near.is_empty():
		others = near
	# Most often the stranger is a look-alike: the signs then point two ways at once.
	var twins: Array = others.filter(func(k): return k in lookalikes(fam))
	if not kin.is_empty() and not twins.is_empty() and foreign > 0 and rng.randf() < TWIN_PART:
		others = twins
	var taken := {}
	for i in foreign:
		var of: String = others[rng.randi() % others.size()]
		var pool: Array = families[of].parts.keys().filter(func(k): return not taken.has(of + k) and not slots.has(slot_group(of, k)))
		if pool.is_empty():
			continue
		var pid: String = pool[rng.randi() % pool.size()]
		_take_slot(of, pid, slots)
		taken[of + pid] = true
		var p := make_part(of, pid)
		p["alien"] = true
		parts.append(p)
	_assign_covers(parts, rng)
	return {"body": make_body(fam, age), "parts": parts}

## Where a part sits on the body; two parts never share a group (no two pairs of arms, no two faces).
static func slot_of(fam: String, pid: String) -> String:
	var r: Dictionary = rig.get("parts", {}).get(fam + "_" + pid, {})
	return r.get("slot", fam + "_" + pid)

static func slot_group(fam: String, pid: String) -> String:
	var s := slot_of(fam, pid)
	match s:
		"hip_r", "legs", "hips":
			return "legs"
		"face", "face_up":
			return s
		"brow", "head":
			return "head" if s == "head" else "brow"
	return s

static func _take_slot(fam: String, pid: String, slots: Dictionary) -> bool:
	var g := slot_group(fam, pid)
	if slots.has(g):
		return false
	slots[g] = true
	return true

static func _assign_covers(parts: Array, rng: RandomNumberGenerator) -> void:
	for i in parts.size():
		var want: String = part_def(parts[i].fam, parts[i].id).get("covers", "")
		if want == "":
			continue
		if want == "body":
			parts[i].covers = -1
		else:
			# cover the part that hits hardest: cutting the cover first is the worse deal
			var best := -1
			var bd := -1
			for j in parts.size():
				if j != i and parts[j].covers == -2 and int(parts[j].fx.get("dmg", 0)) * int(parts[j].fx.get("hits", 1)) > bd:
					bd = int(parts[j].fx.get("dmg", 0)) * int(parts[j].fx.get("hits", 1))
					best = j
			if best >= 0:
				parts[i].covers = best
				parts[i].decoy = want == "decoy"

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

static func name_of(d: Dictionary, lang := "ru") -> String:
	return d.get(lang, d.get("ru", "?"))

static func part_name(p: Dictionary, lang := "ru") -> String:
	return name_of(part_def(p.fam, p.id), lang)
