extends RefCounted
## What the game remembers between runs (user://meta.json): bestiary, explained rules, sold parts (the buyer's memory),
## found notes, story flags, settings. TROPHY_NOSAVE=1 keeps everything in memory (tests).

const PATH := "user://meta.json"

static var d := {}

static func defaults() -> Dictionary:
	return {
		"lang": "ru", "explain": true, "vol_sfx": 0.8, "vol_amb": 0.6, "vol_music": 0.6,
		"prologue": false, "runs": 0, "wins": 0, "deaths": 0, "chapter": 1,
		"rules": {},          # rule id -> the case it first fired on
		"bestiary": {},       # fam -> {weak, habit, parts: {pid: {seen, act}}}
		"clues": {},          # clue id -> true when the hunt it came from was finished (its meaning confirmed)
		"sold": [],           # [fam, pid] the buyer bought: they come back on monsters with your brand
		"sold_total": 0, "ever_sold": false, "first_offer": "",
		"notes": [],          # indices into story.notes
		"seen": {},           # story sheets already shown
		"dead_class": "",     # the class of the hunter the buyer picked up last
		"mastery": {"execut": 0, "alch": 0, "trap": 0, "bind": 0, "inq": 0},
		"run": {},            # the run in progress (saved mid-run)
		"beaten": [],         # great beasts brought down at least once
		"years": 0,           # "Глухие годы": the highest difficulty level opened
		"wall": [],           # trophies hung on the wall: [fam, pid, boss-or-""]
		"endings": [],        # endings seen: burn, give, take, none
		"daily": {},          # date -> best score
		"charms_seen": [],
		"events_seen": [],
		"ink": 0, "lessons": {}, "active_lesson": "",
	}

static func load_meta() -> void:
	d = defaults()
	if OS.has_environment("TROPHY_NOSAVE"):
		return
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		var got = JSON.parse_string(f.get_as_text())
		if got is Dictionary:
			for k in got:
				d[k] = got[k]

static func save() -> void:
	if OS.has_environment("TROPHY_NOSAVE"):
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))

static func lang() -> String:
	return d.get("lang", "ru")

## A rule is explained once, on the case where it first fired. Returns true if it is new.
static func rule(id: String, case_text: String) -> bool:
	if d.rules.has(id):
		return false
	d.rules[id] = case_text
	save()
	return true

static func know_weak(fam: String) -> void:
	_fam(fam).weak = true

static func know_habit(fam: String) -> void:
	_fam(fam).habit = true

static func know_part(fam: String, pid: String, what := "seen") -> void:
	var f := _fam(fam)
	if not f.parts.has(pid):
		f.parts[pid] = {}
	f.parts[pid][what] = true

static func knows_weak(fam: String) -> bool:
	return d.bestiary.has(fam) and d.bestiary[fam].get("weak", false)

static func knows_part(fam: String, pid: String, what := "seen") -> bool:
	if not d.bestiary.has(fam) or not d.bestiary[fam].parts.has(pid):
		return false
	var entry: Dictionary = d.bestiary[fam].parts[pid]
	return entry.get(what, false) or (what == "seen" and entry.get("act", false))

static func _fam(fam: String) -> Dictionary:
	if not d.bestiary.has(fam):
		d.bestiary[fam] = {"weak": false, "habit": false, "parts": {}}
	return d.bestiary[fam]

# ---------------------------------------------------------------- progression

## Chapters: 1 the Miller; 2 after the first beast; 3 after three different beasts; 4 (the seam) after five.
static func chapter() -> int:
	var n: int = d.get("beaten", []).size()
	if n >= 5:
		return 4
	if n >= 3:
		return 3
	if n >= 1:
		return 2
	return 1

static func bosses_open() -> Array:
	var out := ["miller", "vozhak", "matka"]
	if chapter() >= 2:
		out += ["hozyain", "barynya"]
	if chapter() >= 3:
		out += ["zvonar", "nyanka", "shinkar"]
	# beasts not yet beaten come first: a fresh one if there is any
	var fresh := out.filter(func(b): return not b in d.get("beaten", []))
	return fresh if not fresh.is_empty() and chapter() < 4 else out

## Classes: three open; the Conjurer after a run where you sewed nothing on and kept three trophies; the Inquisitor after the third beast.
static func classes_open() -> Array:
	var out := ["execut", "alch", "trap"]
	if d.get("open_bind", false) or chapter() >= 3:
		out.append("bind")
	if chapter() >= 3 or d.get("open_inq", false):
		out.append("inq")
	return out

## Mastery: every win and every three hunts give a point; points open the class's extra cards (see classes.json mastery).
static func add_mastery(cls: String, n: int) -> void:
	var m: Dictionary = d.get("mastery", {})
	m[cls] = int(m.get(cls, 0)) + n
	d.mastery = m

static func mastery(cls: String) -> int:
	return int(d.get("mastery", {}).get(cls, 0))

## Only one lesson is carried on a hunt. Buying ranks never changes a saved run.
const LESSONS := ["shelter","remedy","instinct"]
const COSTS := [1,3,6]

static func rank_of(id: String) -> int:
	return clampi(int(d.get("lessons",{}).get(id,0)),0,COSTS.size())

static func study(id: String) -> bool:
	var rank := rank_of(id)
	if id not in LESSONS or rank >= COSTS.size() or int(d.ink) < COSTS[rank]:
		return false
	d.ink = int(d.ink) - COSTS[rank]
	d.lessons[id] = rank + 1
	return equip(id)

static func equip(id: String) -> bool:
	if id != "" and (id not in LESSONS or rank_of(id) == 0):
		return false
	d.active_lesson = id
	save()
	return true
