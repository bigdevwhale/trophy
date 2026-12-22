extends Control
## The battle screen. The same nodes are laid out two ways: landscape (desktop) and portrait (phone).
## Fits without scrolling. A card is played by tapping it, then a plaque; or by dragging it onto a plaque.
## Rules are explained in the journal, once, on the case where they first fire.

const D = preload("res://game/data.gd")
const R = preload("res://game/run.gd")
const M = preload("res://game/meta.gd")
const T = preload("res://game/texts.gd")
const U = preload("res://game/ui.gd")
const CardW = preload("res://game/card.gd")
const MV = preload("res://game/monster_view.gd")
const Atmos = preload("res://game/atmos.gd")
const Leaf = preload("res://game/inspection.gd")
const Laurel = preload("res://game/laurel.gd")
const Coach = preload("res://game/coach.gd")

signal settings_asked
signal finished(result: String)

var b
var opts := {}
var mv
var journal: RichTextLabel
var journal_panel: PanelContainer
var status: HBoxContainer
var status_bg: ColorRect
var gear: Button
var hand_box: Control
var _flight := preload("res://game/card_motion.gd").new()
var belt_box: HBoxContainer
var end_btn: Button
var reserve_btn: Button
var threat: PanelContainer
var _readings := []
var _forecast := {}
var hint: Label
var piles: Label         # how many cards are left in the satchel and how many lie spent
var _pulse: Tween
var jlast_box: PanelContainer
var _log_over: Control
var _sel := -1
var _sel_zone := "hand"
var _ev_seen := 0
var _pages := [""]
var _reply_turn := -1
var _turn_loss := 0
var _entries := []
var _page_index := 0
var _over: Control
var portrait := false
var _last_play := ""
var _played_id := ""
var coach
const LAIR_ART := {"miller": "sc_lair_miller"}
var _lesson_focus: Panel
var _banner: PanelContainer

## A short, non-blocking cue. The journal and status strip keep the details.
func _announce(copy: String, danger := false) -> void:
	if is_instance_valid(_banner):
		_banner.queue_free()
	_banner = PanelContainer.new()
	_banner.size = Vector2(minf(398,get_viewport_rect().size.x-28),0)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_stylebox_override("panel",U.Binding.new("primary" if danger else "button","normal",Vector4(24,7,24,7)))
	var line := U.hand(copy,20,Color("ffe1c1") if danger else U.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(line)
	add_child(_banner)
	_place_banner()
	_banner.modulate.a = 0.0
	var anim := _banner.create_tween()
	anim.tween_property(_banner,"modulate:a",1.0,0.18)
	anim.tween_interval(1.35)
	anim.tween_property(_banner,"modulate:a",0.0,0.4)
	anim.tween_callback(_banner.queue_free)

func _place_banner() -> void:
	if not is_instance_valid(_banner) or mv.size.x < 32:
		return
	var width := minf(398,mv.size.x-28)
	_banner.offset_left = (mv.size.x-width)*0.5
	_banner.offset_right = _banner.offset_left+width
	# A wrapping label reports a tall minimum before its first container layout.
	var height := 44.0
	var area := Rect2(_banner.offset_left,0,width,height)
	var field: float = mv.size.y - mv.bottom_pad
	for at in [0.42,0.56,0.27,0.66,0.16,0.04]:
		area.position.y = field*at
		if not mv._plaques.values().any(func(pl): return pl.visible and area.intersects(pl.get_rect().grow(8))):
			break
	_banner.offset_top = area.position.y
	_banner.offset_bottom = _banner.offset_top + height

func _curse_text() -> String:
	var p: Dictionary = b.parts[b.omen_target()]
	return (T.L(["Отсеките часть «%s». ","Sever %s. "]) % D.part_name(p,M.lang())) + T.omen_tip(p.omen)

func setup(battle, o := {}) -> void:
	b = battle
	opts = o
	U.full(self)
	var table := U.backdrop("res://art/amber/table.png", 0.64)
	var surface: TextureRect = table.get_child(0)
	surface.resized.connect(func():
		surface.texture = U.tex(U.scene_art("res://art/amber/table.png",surface.size.y > surface.size.x * 1.05)))
	add_child(table)
	mv = MV.new()
	add_child(mv)
	var art: String = D.places.get(o.get("place", "pond"), {}).get("art", "pond")
	# A great beast fights in its own lair (art/bg/lair_<beast>.jpg; the Miller keeps his flooded mill).
	if b.body.get("age","") == "boss":
		var lair: String = LAIR_ART.get(b.body.fam, "lair_" + b.body.fam)
		if ResourceLoader.exists("res://art/bg/%s.jpg" % lair):
			art = lair
	mv.reveal_weakness = opts.get("tutorial",false)
	mv.setup(b, art)
	mv.target_chosen.connect(_on_target)
	mv.target_inspected.connect(_inspect_target)
	mv.card_dropped.connect(_on_drop)
	journal_panel = U.sheet()
	journal = U.rich("", 19, U.INK)
	journal.add_theme_font_override("normal_font", U.font("hand"))
	journal.add_theme_font_override("bold_font", U.font("title"))
	journal.add_theme_font_override("italics_font", U.font("hand"))
	journal.scroll_active = true
	journal.fit_content = false
	journal.scroll_following = true
	var journal_col := U.vbox(3)
	var title := U.title("Журнал боя" if M.lang() == "ru" else "Battle log", 22, U.RUST)
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	title.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_show_log())
	journal_col.add_child(title)
	journal_col.add_child(U.divider(124,false))
	journal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_link_entries(journal)
	journal_col.add_child(journal)
	journal_panel.add_child(journal_col)
	add_child(journal_panel)
	status_bg = ColorRect.new()
	status_bg.color = Color("2a1515ed")
	status_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_bg)
	status_bg.draw.connect(func(): U.Trim.rule(status_bg,2,8,Color("cd965d")))
	threat = PanelContainer.new()
	threat.add_theme_stylebox_override("panel", U.Binding.new("button","normal",Vector4(23,2,23,2)))
	var ru := M.lang() == "ru"
	var forecast_row := U.hbox(5)
	forecast_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forecast_row.add_child(U.icon_rect("blood",24))
	var lines := U.vbox(-4)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	for fs in [19,16]:
		var reading := U.title("",fs,U.BONE)
		reading.clip_text = true
		reading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lines.add_child(reading)
		_readings.append(reading)
	forecast_row.add_child(lines)
	var more := U.title("›",24,U.GOLD)
	more.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	forecast_row.add_child(more)
	threat.add_child(forecast_row)
	for child in forecast_row.find_children("*","Control",true,false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	threat.mouse_filter = Control.MOUSE_FILTER_STOP
	threat.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	threat.set_meta("reading",{"key":"forecast","title":"","icon":U.icon("guard"),"effects":[]})
	threat.gui_input.connect(_score_input.bind(threat))
	add_child(threat)
	status = U.hbox(16)
	add_child(status)
	gear = U.gear(func(): settings_asked.emit())
	gear.size = Vector2(44,44)
	add_child(gear)
	hand_box = Control.new()
	hand_box.add_to_group("coach_avoid")
	add_child(hand_box)
	add_child(_flight)
	belt_box = U.hbox(6)
	add_child(belt_box)
	jlast_box = PanelContainer.new()
	jlast_box.add_theme_stylebox_override("panel", U.Binding.new("button","normal",Vector4(5,2,5,4)))
	jlast_box.mouse_filter = Control.MOUSE_FILTER_STOP
	jlast_box.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_show_log())
	var history := U.hbox(0)
	history.alignment = BoxContainer.ALIGNMENT_CENTER
	history.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jlast_box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	jlast_box.add_child(history)
	var log_title := U.title("Журнал" if ru else "Journal",18,U.BONE)
	log_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	log_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	history.add_child(log_title)
	add_child(jlast_box)
	end_btn = U.seal_button(T.t("end_turn"), _end_turn, 18) if b.belt.is_empty() else U.round_seal(T.t("end_turn"), _end_turn, 88)
	add_child(end_btn)
	reserve_btn = U.button(T.t("use_reserve"), _use_reserve, 16)
	add_child(reserve_btn)
	hint = U.hand("", 19, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
	if opts.get("tutorial",false):
		hint.literal = true
		hint.add_theme_color_override("font_color",Color("ffe5ae"))
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.clip_text = true
	hint.mouse_filter = Control.MOUSE_FILTER_STOP
	hint.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hint.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var pile := hand_box if _sel_zone == "hand" else belt_box
			for card in pile.get_children():
				if card.index == _sel:
					_inspect_card(card)
					return
			_explain("Нажмите на карту, затем на метку зверя. Удерживайте карту для чтения. Карты защиты срабатывают сразу." if ru else "Tap a card, then a mark on the beast. Hold a card to read it. Guard cards take effect immediately.",hint))
	add_child(hint)
	piles = U.hand("", 17, U.BONE, HORIZONTAL_ALIGNMENT_CENTER, false)
	piles.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	piles.mouse_filter = Control.MOUSE_FILTER_STOP
	piles.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	piles.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_explain(piles.text + ("\nНовые карты приходят из сумки. Когда она опустеет, сброс перемешается." if ru else "\nYou draw from the satchel. When empty, the discard pile is shuffled back in."),piles))
	add_child(piles)
	add_child(Atmos.new().setup(Vector2(0.06, 1.0), 0.8, 0.0))
	coach = Coach.new()
	add_child(coach)
	end_btn.gui_input.connect(_hold_explain.bind(end_btn, "end"))
	reserve_btn.gui_input.connect(_hold_explain.bind(reserve_btn, "reserve"))
	mv._trophy_row.mouse_filter = Control.MOUSE_FILTER_STOP
	mv._trophy_row.gui_input.connect(_tap_explain.bind(mv._trophy_row, "trophies"))
	resized.connect(_layout)
	U.ambience("fight")
	U.fight_music(b.body.get("age", "") == "boss")
	_intro()
	_drain_events()
	_layout()
	_sync("open")

func _intro() -> void:
	if b.body.has("rival"):
		var foe: Dictionary = D.rivals[b.body.rival]
		_jline(T.nm(foe),U.RED,"blow",T.L(foe.trait))
		_announce(T.nm(foe),true)
	if b.h.pact != "":
		_jline(T.pact_name(b.h.pact),U.GOLD,"eye",T.pact_tip(b.h.pact))
	if b.h.mode != "":
		_jline(T.job_name(b.h.mode),U.GOLD,"candle",T.job_tip(b.h.mode))
	var place: Dictionary = D.places.get(opts.get("place", ""), {})
	if not place.is_empty():
		_jline("[i]%s.[/i] %s" % [T.nm(place), place.get("rule_" + M.lang(), "")], U.DIM)
	if b.time > 0:
		_jline("[i]%s: +%d %s[/i]" % [T.t("time")[b.time], b.time, "к ударам зверя" if M.lang() == "ru" else "to the beast's blows"], U.DIM)
	var rl: String = b.body.get("rule", "")
	if rl != "":
		# the great beast's rule is read out at the start of every fight with it
		for bk in D.bosses:
			if D.bosses[bk].get("rule", "") == rl:
				_jline("%s: %s" % [T.nm(D.bosses[bk]), D.bosses[bk].get("rule_" + M.lang(), "")], Color(0.95, 0.7, 0.5))
		if rl == "water":
			_rule("water", T.nm(D.bosses.miller))
	if not opts.get("tutorial", false) and not M.d.get("tips", {}).has("hold") and M.d.get("explain", true):
		hint.text = "Выберите карту. Удерживайте её для справки." if M.lang() == "ru" else "Choose a card. Hold it for details."
		M.d["tips"] = M.d.get("tips", {})
		M.d.tips["hold"] = true
	if opts.get("prediction","") != "":
		var correct: bool = opts.prediction == b.body.fam
		var verdict := T.L(["Угадали! +1 сила","Correct! +1 power"] if correct else ["Промах · −1 карта","Miss · −1 card"])
		hint.text = T.nm(D.families[b.body.fam]) + " · " + verdict
		_jline(hint.text,U.GOLD if correct else U.RED,"eye",T.L(["Верная догадка также раскрывает одну тень, если она есть.","A correct guess also reveals one shadow if present."]) if correct else "")
	for part in b.parts:
		if part.has("mutation") and not part.silhouette:
			_jline(D.part_name(part,M.lang())+" · "+T.mutation_name(part.mutation),U.GOLD,"eye",T.mutation_tip(part.mutation))
	if b.omen_live():
		var title := T.omen_name(b.parts[b.omen_target()].omen)
		_jline(title,U.RED,"blood",_curse_text())
		_announce(title,true)
		U.sfx("cursed",-4)
	var hb: String = b.body.get("habit", "")
	if D.families[b.body.fam].get("district",false):
		var species: Dictionary = D.families[b.body.fam]
		_jline(T.nm(species) + " · " + species["habit_" + M.lang()], U.GOLD)
	if hb in ["drain", "lie", "brood"]:
		_rule(hb, T.nm(D.families[b.body.fam]))
	for p in b.parts:
		if p.silhouette:
			_rule("silhouette", T.t("silhouette"))
			break
	for p in b.parts:
		if p.get("alien", false) and not p.silhouette:
			_rule("alien_part", D.part_name(p, M.lang()))
			break

# ---------------------------------------------------------------- layout

func _layout() -> void:
	for c in hand_box.get_children():
		_flight.stop(c)
	for c in _flight.get_children():
		c.queue_free()
	portrait = size.y > size.x * 1.05
	var w := size.x
	var h := size.y
	if mv.compact != portrait:
		mv.compact = portrait
		mv.refresh()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if portrait else TextServer.AUTOWRAP_OFF
	var lesson: bool = opts.get("tutorial",false)
	hint.max_lines_visible = 2 if portrait or lesson else 1
	hint.add_theme_constant_override("line_spacing", -3)
	hint.add_theme_font_size_override("font_size", 18 if portrait else 19)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if is_instance_valid(_over):
		_over.queue_free()
		_result_panel()
	if is_instance_valid(_log_over):
		_log_over.queue_free()
		_log_over = null
		if portrait or size.x < 1500:
			_show_log.call_deferred()
	var sh := 62.0
	var short_reserve: bool = portrait and b.belt.size() >= 3
	reserve_btn.text = T.t("reserve" if short_reserve else "use_reserve")
	if portrait:
		sh = 54.0
		var threat_h := 50.0
		var hint_h := 46.0
		var mh := minf(h * 0.54, maxf(h * 0.375, h - 424))
		mv.position = Vector2.ZERO
		mv.bottom_pad = 0.0
		mv.size = Vector2(w, mh)
		status_bg.position = Vector2(0, mh)
		status_bg.size = Vector2(w, sh + threat_h + 1)
		threat.position = Vector2(0, mh + sh)
		threat.size = Vector2(w - 104, threat_h)
		status.position = Vector2(8, mh + 2)
		status.size = Vector2(w - 62, sh - 4)
		journal_panel.visible = false
		jlast_box.visible = true
		jlast_box.position = Vector2(w - 102, mh + sh)
		jlast_box.custom_minimum_size = Vector2(98, threat_h)
		jlast_box.size = Vector2(98, threat_h)
		var hy := mh + sh + threat_h + 1
		hint.position = Vector2(16, hy)
		hint.size = Vector2(w - 32, hint_h)
		hand_box.position = Vector2(6, hy + hint_h + 2)
		hand_box.size = Vector2(w - 12, h - hy - hint_h - 2 - 96)
		end_btn.size = Vector2(174, 56) if b.belt.is_empty() else Vector2(88,88)
		_place_end_button()
		reserve_btn.position = Vector2(10, h - 66)
		reserve_btn.size = Vector2(98 if short_reserve else 150, 54)
		belt_box.position = Vector2(reserve_btn.get_rect().end.x + 10, h - 94)
		piles.position = Vector2(162,h-72)
		piles.size = Vector2(w-350,56)
	else:
		# The place takes most of the height; the status strip lies over its foot, the beast stands behind it.
		# The journal keeps a column only on wide screens; otherwise it folds into a button like on the phone,
		# so the beast and the hand get the room.
		var side_journal := w >= 1500
		var jw := clampf(w * 0.22, 280, 360) if side_journal else 0.0
		var mw := w - jw
		var lesson_space := 28 if lesson else 0
		var mh := h * 0.62 - lesson_space
		sh = 60.0
		mv.position = Vector2.ZERO
		mv.bottom_pad = sh
		mv.size = Vector2(mw, mh)
		journal_panel.visible = side_journal
		jlast_box.visible = not side_journal
		status_bg.position = Vector2(0, mh - sh)
		status_bg.size = Vector2(w, sh + 2)
		var tw := clampf(w * 0.24, 260, 340)
		if side_journal:
			journal_panel.position = Vector2(mw + 4, 8)
			journal_panel.size = Vector2(jw - 12, mh - sh - 12)
			threat.position = Vector2(mw, mh - sh)
			threat.size = Vector2(jw, sh)
			status.size = Vector2(mw - 70, sh - 6)
		else:
			jlast_box.custom_minimum_size = Vector2(110, sh - 4)
			jlast_box.size = Vector2(110, sh - 4)
			jlast_box.position = Vector2(w - 116, mh - sh + 2)
			threat.position = Vector2(w - 116 - tw - 6, mh - sh)
			threat.size = Vector2(tw, sh)
			status.size = Vector2(threat.position.x - 70, sh - 6)
		status.position = Vector2(12, mh - sh + 3)
		hint.position = Vector2(0, mh + 2)
		hint.size = Vector2(w, 26 + lesson_space)
		var left := 225 if b.belt.size() >= 3 else 150
		hand_box.position = Vector2(left, mh + 28 + lesson_space)
		hand_box.size = Vector2(w - left - 150, h - mh - 28 - lesson_space)
		end_btn.size = Vector2(142, 56) if b.belt.is_empty() else Vector2(110,110)
		end_btn.position = Vector2(w - 75 - end_btn.size.x/2, h - end_btn.size.y - 14)
		piles.position = Vector2(w - 150, mh + 30 + lesson_space)
		piles.size = Vector2(150, 44)
		reserve_btn.position = Vector2(12, h - 70)
		reserve_btn.size = Vector2(130, 54)
		belt_box.position = Vector2(12, mh + sh + 6)
	gear.position = Vector2(status.position.x + status.size.x + 2, status.position.y + (status.size.y - 44) / 2).round()
	_place_banner()
	_update_piles()
	var cards := hand_box.get_children()
	if not cards.is_empty() and (absf(cards[0].size.x - _card_w()) > 2 or lesson):
		_sync("resize")
		return
	_pile_layout()
	_layout_hand()

func _pile_layout() -> void:
	_flight.layout(size,portrait,not reserve_btn.visible and b.belt.is_empty(),hand_box.get_rect(),b.draw_pile.size(),b.discard.size())

func _update_piles() -> void:
	# In portrait the reserve button replaces the illustrated piles.
	piles.visible = not portrait or (reserve_btn.visible and b.belt.is_empty())
	var ru := M.lang() == "ru"
	var pattern := ("Сумка %d\nСброс %d" if ru else "Draw %d\nSpent %d") if portrait else ("Сумка %d · сброс %d" if ru else "Draw %d · spent %d")
	piles.text = pattern % [b.draw_pile.size(), b.discard.size()]

func _place_end_button() -> void:
	if portrait:
		if b.belt.is_empty():
			end_btn.position = Vector2(size.x-end_btn.size.x-12 if reserve_btn.visible else (size.x-end_btn.size.x)/2, size.y-72)
		else:
			end_btn.position = Vector2(size.x-98, size.y-94)

func _card_w() -> float:
	var n := maxi(5, b.hand.size())
	var cw := (hand_box.size.x - (n-1)*3) / n
	return clampf(minf(cw, (hand_box.size.y - 24) / 1.4), 70.0, 172.0)

## Keep the normal hand level. Larger hands fan out around the selected card.
func _layout_hand() -> void:
	var cards := hand_box.get_children()
	var n := cards.size()
	if n == 0:
		return
	var cw: float = cards[0].size.x
	var ch: float = cards[0].size.y
	var fan := n > 5
	var step := minf(cw+4, (hand_box.size.x - cw * (1.33 if fan else 1.04)) / maxf(1, n - 1))
	var total := cw + step * (n - 1)
	var x0 := (hand_box.size.x - total) / 2.0
	var mid := (n - 1) / 2.0
	var max_drop := minf(mid * mid * 4.0, 19.0) + cw * 0.12 if fan else 0.0
	for i in n:
		var c: Control = cards[i]
		var k := (i - mid)
		var ang := k * ((3.0 if portrait else 4.0) if fan else 0.0)
		var drop := minf(k * k * 4.0, 19.0) if fan else 0.0
		var y := maxf(ch * 0.10, (hand_box.size.y - ch - max_drop) / 2.0) + drop
		c.pivot_offset = Vector2(cw / 2, ch)
		if c.selected:
			y -= ch * 0.22
			ang = 0.0
			c.z_index = 10
			c.scale = Vector2.ONE * (1.2 if portrait else 1.10)
			# it grows about its foot, so its top must still clear the hint line above the hand
			y = maxf(y + ch * 0.06, maxf(ch * 0.10 + 7, ch * (c.scale.y - 1.0) + 3))
		else:
			c.z_index = 0
			c.scale = Vector2.ONE
		# a raised card grows about its foot: keep its whole face on the screen
		var edge := cw * (0.05 + (c.scale.x - 1.0) * 0.5)
		c.position = Vector2(clampf(x0 + i * step, edge, hand_box.size.x - cw - edge), y)
		c.rotation_degrees = ang

# ---------------------------------------------------------------- state -> screen

func _card_context(belt := false) -> Dictionary:
	return {"coat":b.coat, "faith":b.h.faith, "belt":belt, "guard_value":b.guard_value,
		"poison_plus":b.chv("poison_plus"), "trap_plus":b.chv("trap_plus"),
		"no_fire":b.place.get("no_fire",0)}

func _sync(reason := "", wait := 0.0) -> void:
	var old := []
	for c in hand_box.get_children():
		old.append(_flight.pose(c))
		hand_box.remove_child(c)
		c.queue_free()
	var cw := _card_w() if hand_box.size.x > 0 else 140.0
	var context := _card_context()
	var required := _lesson_card()
	for i in b.hand.size():
		var c = CardW.new()
		c.model = b.hand[i]
		c.setup(b.hand[i].id, cw, b.cost_of(b.hand[i]), "", context)
		c.index = i
		c.zone = "hand"
		var can := false
		for t in b.targets_for(b.hand[i]):
			if b.can_play(i, t):
				can = true
		c.set_state(_sel_zone == "hand" and _sel == i, can and (required == "" or c.id == required))
		c.picked.connect(_on_pick)
		c.inspected.connect(_inspect_card)
		hand_box.add_child(c)
	for c in belt_box.get_children():
		belt_box.remove_child(c)
		c.queue_free()
	for i in b.belt.size():
		if b.belt[i].used:
			continue
		var c = CardW.new()
		c.model = b.belt[i]
		c.setup(b.belt[i].id, 64.0, 0, "", _card_context(true))
		c.index = i
		c.zone = "belt"
		c.set_state(_sel_zone == "belt" and _sel == i, not b.targets_for(b.belt[i]).is_empty())
		c.picked.connect(_on_pick)
		c.inspected.connect(_inspect_card)
		belt_box.add_child(c)
	reserve_btn.visible = b.can_use_reserve()
	_place_end_button()
	end_btn.disabled = b.result != ""
	if opts.get("tutorial",false):
		end_btn.self_modulate = Color("aca097") if required != "" else Color.WHITE
	var ru := M.lang() == "ru"
	_update_piles()
	# nothing left worth playing: say so once and let the seal breathe
	var any := false
	for c in hand_box.get_children():
		if c.playable:
			any = true
	for c in belt_box.get_children():
		if c.playable:
			any = true
	var stuck: bool = b.result == "" and not any
	if _sel < 0 and b.result == "" and (hint.text == "" or hint.text.begins_with("Ход " if ru else "Turn ")):
		hint.text = ("Ход %d  ·  Выберите карту" if ru else "Turn %d  ·  Choose a card") % b.turn
	if stuck:
		hint.text = "Сыграть нечего – завершите ход." if ru else "Nothing left to play – end the turn."
	elif _sel < 0 and b.h.reap > 0:
		hint.text = ("Жатва · Удар в тело +%d" if ru else "Reaping · Body hit +%d") % b.h.reap
		if b.h.get("double_body",false):
			hint.text += "  ·  ×2"
	elif _sel < 0 and b.h.get("double_body",false):
		hint.text = "Второе дыхание · Удар в тело ×2" if ru else "Second Wind · Next body strike ×2"
	elif _sel < 0 and b.combo("reap") and b.h.new_loot >= 2 and not b.h.get("reaped",false):
		hint.text = "Жатва · Сыграйте карту защиты" if ru else "Reaping · Play a guard card"
	elif _sel < 0 and b.combo("storm") and b.h.materials.size() >= 2 and not b.h.get("storm",false):
		hint.text = "Гроза · Ударьте по слабости новым материалом" if ru else "Storm · Hit a weakness with a new material"
	elif _sel < 0 and b.h.last_stand:
		if b.h.guard_played:
			hint.text = "Для второго дыхания ударьте по слабости" if ru else "Hit a weakness for Second Wind"
		elif b.h.weak_played:
			hint.text = "Для второго дыхания сыграйте защиту" if ru else "Play guard for Second Wind"
		else:
			hint.text = "Второе дыхание · Защита + удар по слабости" if ru else "Second Wind · Guard + hit a weakness"
	_pulse_end(stuck)
	_status()
	mv.refresh()
	_update_threat()
	var valid := []
	var preview := {}
	var reactions := {}
	if _sel >= 0:
		var c = b.hand[_sel] if _sel_zone == "hand" and _sel < b.hand.size() else (b.belt[_sel] if _sel_zone == "belt" and _sel < b.belt.size() else null)
		if c:
			valid = b.targets_for(c)
			preview = b.damage_preview(_sel, _sel_zone == "belt", mv.reveal_weakness or M.knows_weak(b.body.fam),reactions)
			var prompt := T.t("tap_part")
			if not -1 in valid:
				prompt = "Выберите часть" if ru else "Choose a part"
			elif valid == [-1]:
				prompt = "Нажмите на тело" if ru else "Tap the body"
			var detail := T.card_text(c.id)
			if detail.length() > 25:
				detail = T.card_name(c.id)+"  ›"
			var material: String = b.coat if b.coat != "" else D.card(c.id).get("mat","")
			if not reactions.is_empty():
				var bonus: int = b.WEAK + b.chv("weak_plus")
				if reactions.values().has("foreign"):
					detail = ("%s · ! усиливает зверя" if ru else "%s · ! enrages the beast") % T.mat(material)
				else:
					detail = ("%s · +%d за слабость" if ru else "%s · +%d weakness") % [T.mat(material),bonus]
				prompt = "Выберите цель" if ru else "Choose target"
			if b.cyc >= 0 and b.parts[b.cyc].silhouette and preview.get(b.cyc,"") == "?":
				detail = "Урон по тени скрыт" if ru else "Damage to shadow unknown"
			if portrait:
				var name := T.card_name(c.id)
				if detail.begins_with(name+"  ›"):
					hint.text = name + "  ›\n" + prompt
				else:
					if valid.has(-1) and valid.size() > 1:
						prompt = "Выберите цель" if ru else "Choose target"
					hint.text = name + "  ·  " + prompt + "\n" + detail
			else:
				hint.text = prompt + "  ·  " + detail
	if b.result != "":
		hint.text = ""
	elif opts.get("tutorial",false):
		if required != "" and _sel >= 0:
			valid = [0]
			preview.erase(-1)
			preview.erase(1)
			reactions.erase(-1)
			reactions.erase(1)
		_lesson_hint(stuck)
	mv.set_valid(valid, preview, reactions)
	_layout_hand()
	_pile_layout()
	if reason != "resize" and b.result == "":
		var source := reserve_btn.get_rect().get_center() if reason == "reserve" else _flight.deck
		_flight.arrange(hand_box.get_children(),old,source,wait)

func _update_threat() -> void:
	_forecast = b.threat_preview()
	threat.visible = b.result == ""
	var ru := M.lang() == "ru"
	var actor := _target_name(b.cyc)
	if b.intents_hidden():
		actor = ""
	var loss: int = _forecast.get("loss",-1)
	var headline := "Потери неизвестны" if ru else "Unknown loss"
	var detail := "Удар скрыт" if ru else "Hidden strike"
	var color := U.GOLD
	if _forecast.has("attack"):
		detail = ("Удар на %d" if ru else "Strike for %d") % _forecast.attack
	if loss >= 0:
		var left := maxi(0, b.h.hp - loss)
		headline = ("Останется %d/%d" if ru else "%d/%d HP left") % [left, b.h.max]
		if loss == 0:
			headline = "Без потерь" if ru else "No HP lost"
		elif left == 0:
			headline = "Смертельный удар!" if ru else "Lethal strike!"
		color = Color("b9ebaa") if loss == 0 else (Color("ffae95") if left else Color("ff7566"))
		if loss==0 and _forecast.attack>0 and b.h.block>=_forecast.attack:
			detail = ("Защита поглотит %d" if ru else "Guard absorbs %d") % _forecast.attack
		elif _forecast.attack - b.h.block == loss and b.h.block > 0:
			detail = ("Удар %d, защита %d" if ru else "Strike %d, guard %d") % [_forecast.attack, b.h.block]
		elif _forecast.attack == loss:
			detail = ("Удар на %d" if ru else "Strike for %d") % loss
		else:
			detail = ("Потеря %d здоровья" if ru else "Lose %d HP") % loss
	if b.omen_live() and b.turn == b.DEADLINE:
		actor = ""
		detail = "Проклятие в конце хода!" if ru else "Curse at end of turn!"
	if b.h.mode != "" and b.turn == b.JOB_TURNS:
		actor = ""
		if b.h.mode == "watch":
			detail = "Выдержите последний удар" if ru else "Survive the last attack"
		else:
			detail = "Зверь вот-вот скроется" if ru else "The beast is escaping"
	if b.h.mode == "watch" and b.h.flame == 1 and loss != 0:
		actor = ""
		detail = "Защитите огонь!" if ru else "Protect the flame!"
	_readings[0].text = headline
	_readings[0].add_theme_color_override("font_color",color)
	_readings[1].text = (actor + " · " if actor.length() <= 10 and actor != "" else "") + detail

func _pulse_end(on: bool) -> void:
	if on == (_pulse != null):
		return
	if _pulse:
		_pulse.kill()
		_pulse = null
		end_btn.modulate = Color(1, 1, 1)
		return
	_pulse = create_tween().set_loops()
	_pulse.tween_property(end_btn, "modulate", Color(1.45, 1.2, 0.95), 0.6).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(end_btn, "modulate", Color(1, 1, 1), 0.6).set_trans(Tween.TRANS_SINE)

## Keep the three player resources in a fixed order. Group extra effects on narrow screens.
func _status() -> void:
	for c in status.get_children():
		status.remove_child(c)
		c.queue_free()
	var ru := M.lang() == "ru"
	status.add_theme_constant_override("separation", 3)
	_stat("hp", "Здоровье" if ru else "Health", "%d/%d" % [b.h.hp, b.h.max], U.ornament("heart"), Color("ffad97"))
	_stat("guard", "Защита" if ru else "Guard", str(b.h.block), U.ornament("guard"), Color("c2e6e5"))
	_stat("power", "Сила" if ru else "Power", str(b.h.power), U.ornament("power"), U.GOLD)
	var extra := []
	var bonus: int = b.ferocity() + b.time_bonus()
	if bonus > 0:
		extra.append(["blow", "К удару зверя" if ru else "Beast bonus", "+%d" % bonus])
	if b.streak > 0 and b.last_target != -99:
		extra.append(["onslaught", T.t("onslaught"), "+%d" % mini(b.streak * 2, 8)])
	if b.body.get("rule", "") == "water":
		extra.push_front(["water", "Вода" if ru else "Water", "%d / %d" % [b.water, (int(b.water / 3) + 1) * 3]])
	if b.cls == "inq":
		extra.push_front(["faith", "Вера" if ru else "Faith", str(b.h.faith)])
	if b.h.get("debt", 0) > 0:
		extra.append(["debt", "Долг" if ru else "Debt", str(b.h.debt)])
	if b.h.get("infect", 0) > 0:
		extra.append(["infect", "Зараза" if ru else "Infection", str(b.h.infect)])
	if b.rule() == "manners" and b.rule_part_alive():
		extra.append(["manners", "Карты" if ru else "Cards", "%d/3" % b.played])
	if b.rule() == "toll":
		var every: int = b.toll_every()
		extra.append(["toll", "Набат" if ru else "Toll", "%d/%d" % [b.toll % every, every]])
	if b.omen_live():
		extra.push_front(["omen","Проклятие" if ru else "Curse",("Ход %d/%d" if ru else "Turn %d/%d") % [b.turn,b.DEADLINE]])
	if b.h.last_stand or b.h.get("double_body",false):
		var progress := "×2" if b.h.get("double_body",false) else ("1/2" if b.h.weak_played or b.h.guard_played else "0/2")
		extra.insert(1 if b.omen_live() else 0,["rally","Дыхание" if ru else "Rally",progress])
	if b.h.mode == "chase":
		extra.push_front(["job",T.job_name(b.h.mode),"%d/%d" % [b.turn,b.JOB_TURNS]])
	if b.h.reap > 0:
		extra.append(["reap","Жатва" if ru else "Reaping","+%d" % b.h.reap])
	elif b.combo("storm") and b.h.materials.size() >= 2 and not b.h.get("storm",false):
		extra.append(["storm","Гроза" if ru else "Storm","2/3"])
	if b.h.mode == "watch":
		_stat("job",T.job_name("watch"),"%d/%d" % [b.turn,b.JOB_TURNS],null,U.GOLD)
		_stat("flame","Огонь" if ru else "Flame","%d/2" % b.h.flame,U.icon("stat_flame"),Color("ffaf80"),extra)
		return
	for i in mini(2, extra.size()):
		var item: Array = extra[i]
		if i == 1 and extra.size() > 2:
			_stat("", "Эффекты" if ru else "Effects", str(extra.size()-1), null, U.GOLD, extra.slice(1))
		else:
			_stat(item[0], item[1], item[2], U.icon("blow") if item[0] == "blow" else null, Color("ffbc8f"))

func _stat(key: String, caption: String, value: String, icon: Texture2D, color: Color, effects := []) -> void:
	var box := U.vbox(-3)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var primary := key in ["hp","guard","power"]
	var row := U.hbox(4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	if icon:
		var image := TextureRect.new()
		image.texture = icon
		image.custom_minimum_size = Vector2.ONE * (32 if primary else 22)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(image)
	var amount := U.title(value,22 if primary else 19,color)
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(amount)
	if key == "hp":
		var life := Control.new()
		life.custom_minimum_size = Vector2(76,9)
		life.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		life.draw.connect(func():
			U.Trim.life(life,Vector2(6,4.5),64,float(b.h.hp)/maxf(1,b.h.max)))
		box.add_child(life)
	if not primary:
		box.add_child(U.title(caption + " ›", 14, U.BONE))
	box.accessibility_name = caption+" "+value
	status.add_child(box)
	for child in box.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_meta("reading",{"key":key,"title":caption+"  "+value,"icon":icon if icon else _stat_icon(key),"effects":effects})
	box.gui_input.connect(_score_input.bind(box))

func _stat_icon(key: String) -> Texture2D:
	var glyph: String = {"onslaught":"blow","water":"blood","faith":"emblem_inq","debt":"silver","infect":"blood","manners":"seal","toll":"candle"}.get(key,"eye")
	return U.icon(glyph)

func _score_input(e: InputEvent, cell: Control) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not coach.busy():
		_brief(cell)

func _score_cell(index: int) -> Control:
	return threat if index < 0 else status.get_child(index)

func _switch_score(pos: Vector2, index: int) -> void:
	for cell in status.get_children()+[threat]:
		if cell != _score_cell(index) and cell.is_visible_in_tree() and cell.get_global_rect().has_point(pos):
			_brief(cell)
			return

func _brief(cell: Control) -> void:
	var ru := M.lang()=="ru"
	var index := -1 if cell==threat else cell.get_index()
	var info: Dictionary = cell.get_meta("reading")
	var copy := _brief_text(info.key)
	if not info.effects.is_empty():
		var lines := PackedStringArray()
		if info.key == "flame":
			lines.append(copy)
		for item in info.effects:
			lines.append(item[1]+"  "+item[2])
		copy = "\n".join(lines)
	var title: String = info.title
	if cell==threat:
		title = "Конец хода" if ru else "End of turn"
	coach.run([{"brief":title,"icon":info.icon,"text":copy,"above":status,
		"at":func(): return _score_cell(index).get_global_rect(),
		"more":_score_details.bind(index),"switch_to":_switch_score.bind(index)}])

func _brief_text(key: String) -> String:
	var ru := M.lang()=="ru"
	var known := _forecast.has("loss")
	var left := maxi(0,b.h.hp-_forecast.get("loss",0))
	match key:
		"job":
			return T.job_tip(b.h.mode)
		"flame":
			return "Каждый ответ зверя с потерей здоровья гасит одно деление. При нуле останется полплаты." if ru else "Each enemy turn that costs health dims the flame once. At zero you get half pay."
		"storm":
			return T.storm_tip()+"\n"+" · ".join(b.h.materials.map(func(mat): return T.mat(mat)))
		"reap":
			return T.reap_tip()
		"omen":
			return _curse_text()
		"rally":
			return T.rule_text("rally")
		"hp":
			if not known:
				return "При нуле охота закончится. Потери пока неизвестны." if ru else "At zero the hunt ends. Health loss is unknown."
			if left==0:
				return "Удар смертельный. Нужна защита или надо сорвать атаку." if ru else "Lethal hit. Gain guard or stop the attack."
			if left==b.h.hp:
				return "В конце хода вы не потеряете здоровье." if ru else "You will lose no health this turn."
			return ("После хода зверя — %d из %d." if ru else "After the beast acts, you’ll have %d of %d HP.") % [left,b.h.max]
		"guard":
			if b.h.pact == "mirror":
				return T.pact_tip("mirror")
			if b.h.block==0:
				return "Защиты нет. Сыграйте карту со щитом, чтобы смягчить удар." if ru else "No guard. Shield cards reduce incoming damage."
			return "Поглощает урон. В начале вашего хода защита сгорит." if ru else "Absorbs damage. Unused guard expires when your turn starts."
		"power":
			if _sel>=0 and _sel_zone=="hand" and _sel<b.hand.size():
				var cost: int = b.cost_of(b.hand[_sel])
				if cost<=b.h.power:
					return ("Карта стоит %d. После оплаты останется %d." if ru else "The card costs %d. You’ll have %d power left.") % [cost,b.h.power-cost]
				if b.cls=="bind":
					return ("За недостающую силу заплатите здоровьем — %d." if ru else "Missing power will cost %d HP.") % ((cost-b.h.power)*b.BLOOD)
			return "Сила тратится на карты. Цена указана на печати." if ru else "Spend power to play cards. Each seal shows the cost."
		"forecast":
			if not known:
				return "Точные потери скрыты. До конца хода можно усилить защиту." if ru else "Exact loss is hidden. You can still add guard."
			var line := ("Удар %d  ·  Защита %d\n" if ru else "Attack %d  ·  Guard %d\n") % [_forecast.attack,b.h.block]
			if left==0:
				return line+("Этот ход будет смертельным." if ru else "Ending the turn now is lethal.")
			return line+(("Здоровье  %d → %d" if ru else "Health  %d → %d") % [b.h.hp,left])
		"water":
			return ("До затопления следующей карты — %d." if ru else "%d until another card floods.") % (3-b.water%3)
		"faith":
			return "Молитва тратит веру на удар по телу. Отсечение обнулит веру." if ru else "Prayer spends faith to hit the body. Severing a part resets faith."
		"blow":
			return "Ночь и свирепость усиливают удары. Бонус уже учтён." if ru else "Night and ferocity strengthen attacks. The bonus is already included."
		"onslaught":
			return "Бейте подряд в одну цель, чтобы увеличить урон." if ru else "Hit the same target repeatedly to increase damage."
		"toll":
			return ("До набата осталось карт — %d. Удар пройдёт сквозь защиту." if ru else "%d cards until the bell strikes through guard.") % (b.toll_every()-b.toll%b.toll_every())
		"manners":
			return ("Пока цела Вуаль, можно сыграть ещё %d." if ru else "While the Veil holds, you can play %d more.") % maxi(0,3-b.played)
		"debt","infect":
			return Coach.txt(D.tutorial.status[key])
	return ""

func _status_help(key: String) -> String:
	if key in ["omen","rally","job","storm","reap","flame"] or (key == "guard" and b.h.pact == "mirror"):
		return _brief_text(key)
	return Coach.txt(D.tutorial.status[key])

func _score_details(index: int) -> void:
	if index<0:
		_forecast_page()
		return
	var box := _score_cell(index)
	var info: Dictionary = box.get_meta("reading")
	if info.effects.is_empty():
		_explain(_status_help(info.key),box,info.title,info.icon)
	else:
		var steps := []
		for item in info.effects:
			var page := {"kicker":info.title,"title":item[1]+"  "+item[2],"art":[_stat_icon(item[0])],"rows":[Leaf.row("eye","",_status_help(item[0]))]}
			steps.append({"page":page,"at":box})
		coach.run(steps)

func _link_entries(r: RichTextLabel) -> void:
	r.meta_underlined = false
	r.add_theme_constant_override("line_separation",3)
	r.meta_clicked.connect(func(value):
		if str(value).begins_with("term_"):
			get_tree().call_group("term_guide","show_term",str(value).trim_prefix("term_"),Rect2(get_global_mouse_position(),Vector2.ZERO))
			return
		var entry: Dictionary = _entries[int(value)]
		_explain(entry.detail, null, entry.title, U.icon(entry.icon)))

func _close_log() -> void:
	if is_instance_valid(_log_over):
		_log_over.queue_free()
		_log_over = null

func _show_log() -> void:
	if _log_over or coach.busy():
		return
	U.sfx("page")
	_log_over = Control.new()
	U.full(_log_over)
	var dim := ColorRect.new()
	dim.color = Color(0,0,0,0.68)
	U.full(dim)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_close_log())
	_log_over.add_child(dim)
	var pan := U.sheet()
	pan.add_theme_stylebox_override("panel", U.Binding.new("book","normal",Vector4(72,38,53,50)))
	var width := minf(610,size.x)
	pan.size = Vector2(width,minf(760,size.y-28))
	pan.position = (size-pan.size)/2
	_log_over.add_child(pan)
	var col := U.vbox(6)
	pan.add_child(col)
	var ru := M.lang()=="ru"
	col.add_child(U.title("Журнал боя" if ru else "Battle log",29,U.RUST))
	col.add_child(U.divider(185,false))
	var reader := preload("res://game/reader.gd").new()
	reader.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(reader)
	var r := U.rich("", 19, U.INK)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_link_entries(r)
	reader.scroll.add_child(r)
	var nav := U.hbox(5)
	col.add_child(nav)
	var prev := U.button("←",func(): pass,20)
	var page := U.title("",20,U.RUST)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var following := U.button("→",func(): pass,20)
	nav.add_child(prev)
	nav.add_child(page)
	nav.add_child(following)
	var turn := func(index: int):
		_page_index = clampi(index,0,_pages.size()-1)
		r.text = _pages[_page_index] if not _pages[_page_index].is_empty() else ("Ход начался. Выберите карту." if ru else "Turn started. Choose a card.")
		page.text = ("Ход %d / %d" if ru else "Turn %d / %d") % [_page_index+1,_pages.size()]
		prev.disabled = _page_index == 0
		following.disabled = _page_index == _pages.size()-1
		reader.scroll.scroll_vertical = 0
	prev.pressed.connect(func(): turn.call(_page_index-1))
	following.pressed.connect(func(): turn.call(_page_index+1))
	col.add_child(U.seal_button("К бою" if ru else "Return to fight",_close_log,19))
	add_child(_log_over)
	move_child(coach,-1)
	turn.call(_pages.size()-1 if not _pages[-1].is_empty() else _pages.size()-2)

# ---------------------------------------------------------------- input

func _on_pick(c) -> void:
	if b.result != "":
		return
	var required := _lesson_card()
	if required != "" and c.id != required:
		_lesson_hint(false,true)
		return
	if _sel == c.index and _sel_zone == c.zone:
		_sel = -1
		hint.text = ""
		_sync()
		return
	if not c.playable:
		var cost: int = c.cost
		_sel = -1
		_sync()
		if b.manners_full():
			hint.text = "Лимит карт исчерпан." if M.lang() == "ru" else "Card limit reached."
		elif cost > b.h.power:
			hint.text = "Не хватает силы." if M.lang() == "ru" else "Not enough power."
		else:
			hint.text = "Сейчас карту сыграть нельзя." if M.lang() == "ru" else "Cannot play this card now."
		return
	_sel = c.index
	_sel_zone = c.zone
	var card = b.hand[_sel] if c.zone == "hand" else b.belt[_sel]
	var ts: Array = b.targets_for(card)
	if ts == [-2]:
		_play(-2)
		return
	hint.text = T.t("tap_part")
	_sync()

func _on_target(t: int) -> void:
	if _sel < 0:
		_inspect_target(t)
		return
	_play(t)

func _on_drop(data: Dictionary, t: int) -> void:
	var pile: Array = b.hand if data.zone == "hand" else b.belt
	if data.card < 0 or data.card >= pile.size() or (data.has("model") and not is_same(pile[data.card],data.model)):
		return
	_sel = int(data.card)
	_sel_zone = data.zone
	_play(t,true)

func _cast_card(t: int, id: String, dragged: bool) -> float:
	var zone := hand_box if _sel_zone == "hand" else belt_box
	for c in zone.get_children():
		if c.index != _sel:
			continue
		var effect: Dictionary = D.card(id)
		var dest: Vector2
		if t >= -1:
			dest = mv.position + mv._anchor_px.get(t,mv.fig_rect.get_center())
		else:
			var slot := 1 if effect.has("block") else (0 if effect.has("heal") else 2)
			dest = status.position + status.get_child(slot).get_rect().get_center()
		return _flight.play(c,dest,_sel_zone == "belt" or effect.get("exhaust",false),dragged)
	return 0.0

func _play(t: int, dragged := false) -> void:
	var required := _lesson_card()
	if required != "" and (b.hand[_sel].id != required or t != (-2 if required == "uklon" else 0)):
		if b.hand[_sel].id != required:
			_sel = -1
		_sync()
		_lesson_hint(false,true)
		return
	var guard_before: int = b.h.block
	var ok := false
	var id := ""
	if _sel_zone == "hand" and _sel < b.hand.size():
		id = b.hand[_sel].id
		ok = b.play(_sel, t)
	elif _sel_zone == "belt" and _sel < b.belt.size():
		id = b.belt[_sel].id
		ok = b.play_belt(_sel, t)
	if not ok:
		_sel = -1
		_sync()
		hint.text = "Эту карту нельзя применить здесь." if M.lang() == "ru" else "Cannot use this card here."
		if id != "" and b.cost_of({"id": id, "tax": 0}) > b.h.power:
			hint.text = "Не хватает силы." if M.lang() == "ru" else "Not enough power."
		return
	_played_id = id
	_last_play = T.card_name(id) + (" → " + _target_name(t) if t != -2 else "")
	U.sfx("card")
	var landing := _cast_card(t,id,dragged)
	_sel = -1
	hint.text = ""
	_drain_events(landing)
	if b.h.block > guard_before and D.card(id).has("block"):
		var gained := ("Защита +%d" if M.lang()=="ru" else "Guard +%d") % (b.h.block-guard_before)
		_jline(T.card_name(id) + "  ·  " + gained, U.BONE, "guard", T.card_text(id,_card_context(_sel_zone=="belt")))
	_sync("play",landing)
	_check_end()

func _end_turn() -> void:
	if b.result != "" or coach.busy():
		return
	if _lesson_card() != "":
		_lesson_hint(false,true)
		return
	_sel = -1
	_last_play = T.t("end_turn")
	var tut_end: bool = opts.get("tutorial", false) and b.turn == 1
	var before: Array = b.discard.duplicate()
	var keep := mini(2,b.hand.size()) if b.h.roots > 0 else 0
	b.end_turn()
	var cards := hand_box.get_children()
	for i in cards.size():
		var card = cards[i]
		if i >= cards.size()-keep and b.hand.any(func(entry): return is_same(entry,card.model)):
			continue
		_flight.discard(card,i*0.026)
	hint.text = ""
	_drain_events()
	var wait := 0.17 if cards.size()>keep else 0.0
	# A card from the discard pile can reappear immediately, even with no draw pile left.
	if b.result=="" and before.any(func(old): return b.draw_pile.any(func(c): return is_same(c,old)) or b.hand.any(func(c): return is_same(c,old))):
		_flight.reshuffle(wait)
		wait += 0.29
	_sync("turn",wait)
	_check_end()
	if tut_end and b.result == "":
		_pulse_journal()

func _use_reserve() -> void:
	if not coach.busy() and b.use_reserve():
		_sel = -1
		hint.text = ""
		_last_play = T.t("use_reserve")
		_rule("reserve", T.t("reserve"))
		_drain_events()
		_sync("reserve")

func _target_name(t: int) -> String:
	if t == -1:
		if b.body.has("rival"):
			return T.nm(D.rivals[b.body.rival])
		return T.t("body")
	if t >= 0 and t < b.parts.size():
		return (("Тень %d" if M.lang()=="ru" else "Shadow %d") % [t+1]) if b.parts[t].silhouette else D.part_name(b.parts[t], M.lang())
	return ""

# ---------------------------------------------------------------- events -> journal, rules, animation

func _land_hit(target: int, damage: int) -> void:
	U.sfx("hit")
	mv.flash(target, damage)

func _drain_events(landing := 0.0) -> void:
	var ru := M.lang() == "ru"
	var hits := []
	var storm := false
	while _ev_seen < b.ev.size():
		var e: Dictionary = b.ev[_ev_seen]
		_ev_seen += 1
		match e.t:
			"flame":
				var alert := T.L(["Огонь гаснет!","The flame is fading!"] if e.left else ["Огонь погас","The flame went out"])
				_announce(alert,true)
				_jline(alert,U.RED,"stat_flame",T.job_tip("watch"))
				U.sfx("breath")
			"mend":
				_jline(("Старый Корень · +%d здоровья" if ru else "Old Root · +%d HP") % e.n,U.GOLD,"stat_hp")
			"storm":
				storm = true
				var surge := ("Гроза · Удар по всем частям · +2 силы" if ru else "Storm · Hit all parts · +2 power")
				_announce(surge)
				_jline(surge+" · "+("карт +%d" if ru else "+%d cards") % e.draw,U.GOLD,"fire",T.storm_tip())
				U.sfx("bell")
			"reap_hit":
				_jline(("Жатва · +%d в тело" if ru else "Reaping · +%d to body") % b.REAP_DMG,U.GOLD,"blow")
			"chase","watch":
				_jline(T.job_name(e.t)+" · "+("Зверь ушёл" if ru else "Escaped") if e.t=="chase" else ("Дозор окончен" if ru else "Vigil complete"),U.GOLD)
			"rally":
				var surge := ("Второе дыхание · +2 силы · карт +%d" if ru else "Second Wind · +2 power · +%d cards") % e.draw
				_announce(surge)
				_jline(surge,U.GOLD,"fire",T.rule_text("rally"))
				U.sfx("bell",-4)
				hand_box.modulate = Color(1.65,1.42,1.05)
				create_tween().tween_property(hand_box,"modulate",Color.WHITE,0.85)
			"double_body":
				_jline(("Второе дыхание · %d урона в тело" if ru else "Second Wind · %d body damage") % e.n,U.GOLD,"fire")
				U.sfx("thump",-3)
			"omen_broken","omen_fired":
				var failed: bool = e.t == "omen_fired"
				var verdict := T.omen_name(e.kind)+" · "+(T.omen_effect(e.kind) if failed else ("Проклятие снято!" if ru else "Curse broken!"))
				_announce(verdict,failed)
				_jline(verdict,U.RED if failed else U.GOLD,"blood")
				U.sfx("cursed" if failed else "bell")
			"harvest":
				var source := T.L(["Все трофеи","Full haul"]) if e.source == "haul" else T.mutation_name(e.source)
				if e.source == "remedy":
					source = T.lesson_name("remedy")
				if e.source == "reap":
					source = ("Жатва · +%d в тело" if ru else "Reaping · +%d to body") % b.REAP_DMG
					_announce(("Гроза → Жатва · +%d в тело" if ru else "Storm → Reaping · +%d to body") % b.REAP_DMG if storm else source)
				var msg := source
				if e.heal > 0:
					msg += (" · +%d здоровья" if ru else " · +%d HP") % e.heal
				elif e.source == "sap":
					msg += " · полное здоровье" if ru else " · full HP"
				if e.guard > 0:
					msg += (" · +%d защиты" if ru else " · +%d guard") % e.guard
					if e.deferred:
						msg += " на следующий ход" if ru else " next turn"
				_jline(msg,U.GOLD,"brand_own",T.reap_tip() if e.source=="reap" else "")
				hint.text = msg
				U.sfx("coin",-4)
			"momentum":
				_jline(T.nm(D.charms.raven_feather) + (" · +1 сила и карта" if ru else " · +1 power and card"),U.GOLD,"brand_own")
			"charm_hit":
				_jline(T.nm(D.charms[e.id]) + ((" · +%d к урону" if ru else " · +%d damage") % e.n),U.GOLD,"brand_own")
			"habit":
				var species: Dictionary = D.families[b.body.fam]
				_jline(species["habit_" + M.lang()], U.GOLD)
			"play", "belt":
				hits = []
			"reserve":
				_jline(T.t("use_reserve"),U.GOLD,"satchel",Coach.txt(D.tutorial.status.reserve))
			"hit":
				hits.append(int(e.dmg))
				if landing > 0:
					var timing := create_tween()
					timing.tween_interval(landing+minf(0.18,(hits.size()-1)*0.055))
					timing.tween_callback(_land_hit.bind(int(e.target),int(e.dmg)))
				else:
					_land_hit(int(e.target),int(e.dmg))
				if int(e.target) >= 0:
					_rule("hit_part", _last_play)
			"natisk":
				_rule("natisk", _last_play)
			"weak":
				var bonus: int = b.WEAK + b.chv("weak_plus")
				_jline(("%s  ·  +%d за слабость" if ru else "%s  ·  +%d weakness") % [T.mat(e.mat).capitalize(),bonus],U.GOLD,e.mat,_material_help(e.mat))
				_rule("weak", _last_play)
				_learn_weak(int(e.target))
			"foreign":
				_jline(("%s  ·  0 урона, свирепость +1" if ru else "%s  ·  0 damage, ferocity +1") % T.mat(e.mat).capitalize(),U.RED,e.mat,_material_help(e.mat))
				_rule("foreign", _last_play)
			"covered":
				_rule("cover", _last_play)
			"cut":
				var p: Dictionary = b.parts[int(e.part)]
				mv.animate_cut(int(e.part))
				U.sfx("cut")
				get_tree().create_timer(0.45).timeout.connect(func(): U.sfx("thump", -3))
				_jline(("Отрублено: %s.%s" if ru else "%s severed.%s") % [D.part_name(p, M.lang()), (" Трофей." if ru else " A trophy.") if e.trophy else ""], U.GOLD)
				if e.trophy and p.has("relic"):
					_jline(("Редкий трофей · " if ru else "Rare trophy · ") + T.nm(D.relics[p.relic]),U.GOLD)
				if not opts.get("practice",false):
					M.know_part(p.fam, p.id)
				_rule("trophy", D.part_name(p, M.lang()))
				if not opts.get("tutorial", false):
					_rule("ferocity", D.part_name(p, M.lang()))
					_rule("bleed", D.part_name(p, M.lang()))
			"bleed":
				_jline(("Кровь: тело −%d." if ru else "Bleeding: body −%d.") % int(e.dmg), Color(0.75, 0.35, 0.3))
				mv.flash(-1, int(e.dmg), "bleed")
			"act":
				if _reply_turn != _pages.size():
					_reply_turn = _pages.size()
					_pages[-1] += "[center][color=#823421]— %s —[/color][/center]\n" % ("Ответ зверя" if ru else "Beast responds")
				var p2: Dictionary = b.parts[int(e.part)]
				if not opts.get("practice",false):
					M.know_part(p2.fam, p2.id, "act")
				_jline(("Бьёт: %s." if ru else "%s strikes.") % D.part_name(p2, M.lang()), U.DIM)
			"hurt":
				_turn_loss += int(e.dmg)
				_jline(("Вы теряете %d здоровья." if ru else "You lose %d.") % int(e.dmg), Color(0.95, 0.65, 0.55),"blood",Coach.txt(D.tutorial.status.hp))
				U.sfx("hurt")
				_shake()
			"blocked":
				_jline(("Удар не прошёл." if ru else "The blow is stopped."), U.DIM, "guard",Coach.txt(D.tutorial.status.guard))
				U.sfx("blocked")
			"agony":
				_jline(("Агония: тело бьёт само." if ru else "Agony: the body strikes by itself."), Color(0.9, 0.5, 0.4))
				_rule("agony", T.t("body"))
			"curse":
				_jline(("В сумку легла Порча." if ru else "A Hex went into your satchel."), Color(0.7, 0.55, 0.8))
				U.sfx("cursed")
				_rule("curse", T.nm(D.families[b.body.fam]))
			"knock":
				_jline(("Выбито из рук: %s." if ru else "Knocked away: %s.") % T.card_name(e.card), Color(0.6, 0.75, 0.8))
				_rule("knock", T.card_name(e.card))
			"drown":
				_jline(("Вода утопила: %s." if ru else "The water drowned: %s.") % T.card_name(e.card), Color(0.55, 0.75, 0.8))
				U.sfx("water")
			"regrow":
				_jline(("Отросло: %s." if ru else "%s grew back.") % D.part_name(b.parts[int(e.part)], M.lang()), Color(0.8, 0.6, 0.5))
				_rule("regrow", D.part_name(b.parts[int(e.part)], M.lang()))
			"trap_fire":
				_rule("trap", D.part_name(b.parts[int(e.part)], M.lang()))
			"cancel", "skip":
				_jline(("Удар сорван." if ru else "The blow is broken."), U.GOLD)
			"reaction":
				_jline(("Реакция!" if ru else "Reaction!"), U.GOLD)
				_rule("alch", _last_play)
			"belt_used":
				pass
			"anchored":
				_jline(("Тело не тронуть: держат якоря." if ru else "The body cannot be touched: the anchors hold it."), Color(0.7, 0.75, 0.85))
				_rule("anchors", T.nm(D.families[b.body.fam]))
			"slip":
				_jline(("Удар соскользнул по гладкой коже." if ru else "The blow slid off the smooth skin."), U.DIM)
			"evade":
				_jline(("Мимо: крылья увели удар." if ru else "A miss: the wings carried it off."), U.DIM)
			"mirror":
				_jline(("Зеркало вернуло удар." if ru else "The mirror returned the blow."), Color(0.8, 0.8, 0.9))
			"fly":
				_jline(("В полёте: телу – лишь половина урона." if ru else "In flight: the body took half."), U.DIM)
			"dodge":
				_jline(("Тяжёлый удар прошёл мимо." if ru else "It dodged the heavy blow."), U.DIM)
			"revive":
				_jline(("Второе сердце: тело встало снова." if ru else "The second heart: the body rose again."), Color(0.9, 0.5, 0.4))
				_shake()
			"grow":
				_rule("grow", T.nm(D.families[b.body.fam]))
			"postmortem":
				_jline(("Отрубленное бьёт: %s." if ru else "%s strikes even severed.") % D.part_name(b.parts[int(e.part)], M.lang()), Color(0.85, 0.6, 0.5))
				_rule("postmortem", T.nm(D.families[b.body.fam]))
			"deal":
				_jline(("В руке «Договор»." if ru else "A Contract in your hand."), Color(0.85, 0.55, 0.4))
				_rule("deal", T.card_name("dogovor"))
			"collect":
				_jline(("Долг взыскан: −%d." if ru else "Debt collected: −%d.") % int(e.dmg), Color(0.95, 0.5, 0.4))
			"infect":
				_jline(("Зараза: −%d." if ru else "Infection: −%d.") % int(e.dmg), Color(0.7, 0.75, 0.5))
			"steal":
				_jline(("Украдено: %s." if ru else "Stolen: %s.") % T.card_name(e.card), Color(0.75, 0.7, 0.85))
			"grab":
				_jline(("Рука держит карту из сумки." if ru else "The hand holds a card from your satchel."), U.DIM)
			"released":
				_jline(("Рука отпустила карту." if ru else "It let the card go."), U.DIM)
			"shroud":
				_jline(("Саван: части снова в тени." if ru else "The shroud: the parts are in shadow again."), U.DIM)
			"night":
				_jline(("Ночь глубже." if ru else "The night deepens."), Color(0.6, 0.65, 0.8))
			"strip_block":
				_jline(("Защиту сорвало." if ru else "Your guard is torn away."), U.DIM)
			"toll":
				_jline(("Колокол: удар сквозь защиту." if ru else "The bell: a blow through your guard."), Color(0.9, 0.6, 0.45))
				_rule("toll", T.nm(D.bosses.zvonar))
				_shake()
			"thicket":
				_jline(("Чаща прячет часть." if ru else "The thicket hides a part."), U.DIM)
			"lull":
				_jline(("Карта засыпает." if ru else "A card falls asleep."), Color(0.7, 0.7, 0.85))
			"blood":
				_jline(("Кровью: −%d." if ru else "In blood: −%d.") % int(e.n), Color(0.9, 0.4, 0.35))
				_rule("blood", T.nm(D.classes.bind))
			"faith":
				pass
			"hallowed":
				_jline(("Освящённая рана не затягивается." if ru else "The hallowed wound does not close."), Color(0.95, 0.88, 0.6))
			"faith_lost":
				_jline(("Рубка сбила молитву: вера пропала." if ru else "The cut broke the prayer: your faith is gone."), Color(0.85, 0.7, 0.45))
			"turned":
				_jline(("Шёпот: %s бьёт собственное тело." if ru else "The whisper: %s strikes its own body.") % D.part_name(b.parts[int(e.part)], M.lang()), Color(0.75, 0.6, 0.85))
				mv.flash(-1, int(e.dmg))
			"overkill":
				_jline(("Перебор ушёл в тело: %d." if ru else "Overkill went into the body: %d.") % int(e.dmg), U.GOLD)
			"prayer":
				_jline(("Молитва: %d в тело." if ru else "Prayer: %d into the body.") % int(e.dmg), Color(0.95, 0.88, 0.6))
				_rule("prayer", T.nm(D.classes.inq))
			"thorns":
				_jline(("Колючки." if ru else "Thorns."), U.DIM)
			"lock", "door", "swap", "roots", "debt", "heal_body", "joints":
				pass
			"dawn":
				_jline(("Светает. Зверь уходит в туман." if ru else "Dawn. The beast goes into the fog."), Color(0.85, 0.8, 0.6))
			"fled":
				_rule("flee", T.nm(D.families[b.body.fam]))
			"turn":
				while _pages.size() < int(e.n):
					var loss := ("Потеряно здоровья · %d" if ru else "Health lost · %d") % _turn_loss
					_pages[-1] += "[center][b][color=#823421]%s[/color][/b][/center]" % U.InlineLabel.G.rich(loss,21)
					_turn_loss = 0
					_pages.append("")
				journal.append_text("[center][b][color=#823421]— %s %d —[/color][/b][/center]\n" % ["Ход" if ru else "Turn",e.n])
				if b.h.last_stand:
					_rule("rally",T.rule_name("rally"))
				if b.omen_live() and int(e.n) == b.DEADLINE:
					_announce("Последний ход до проклятия!" if ru else "Last turn to break the curse!",true)
					U.sfx("breath")
				if int(e.n) > 1 and b.cls == "execut" and b.h.power > 3:
					_rule("execut", ("сила %d" if ru else "power %d") % b.h.power)
		if e.t == "belt":
			_rule("alch", T.card_name(e.card))
	if not hits.is_empty() and _last_play != "":
		var s := " + ".join(hits.map(func(x): return str(x)))
		var detail := T.card_text(_played_id) if not _played_id.is_empty() else ""
		_jline(("%s  ·  %s урона" if ru else "%s  ·  %s damage") % [_last_play, s], U.BONE, "blow",detail)
	_played_id = ""
	_last_play = ""

func _learn_weak(t: int) -> void:
	if opts.get("practice",false):
		return
	if t == -1:
		M.know_weak(b.body.fam)
	elif t >= 0:
		M.know_weak(b.parts[t].fam)

## The same entries drive the continuous sidebar and the turn-by-turn book.
func _jline(copy: String, col: Color, icon := "eye", detail := "") -> void:
	var ink := "823421" if col.r > col.b + 0.2 else "342517"
	var path := U.icon(icon).resource_path
	var plain := copy.replace("[i]","").replace("[/i]","")
	var idx := _entries.size()
	var heading := ("Ход %d" if M.lang()=="ru" else "Turn %d") % _pages.size()
	_entries.append({"title":heading, "icon":icon, "detail":plain if detail.is_empty() else plain+"\n"+detail})
	var entry := "[url=%d][img=20x20]%s[/img]  [color=#%s]%s  ›[/color][/url]\n" % [idx,path,ink,U.InlineLabel.G.rich(copy,21)]
	_pages[-1] += entry + "\n"
	journal.append_text(entry)
	_pulse_journal()

## A brief glow indicates that a new journal entry is available.
func _pulse_journal() -> void:
	jlast_box.modulate = Color(1.5, 1.3, 1.0)
	create_tween().tween_property(jlast_box, "modulate", Color(1, 1, 1), 0.8)

## A rule fires for the first time: one line in the journal, highlighted once.
func _rule(id: String, case_text: String) -> void:
	if opts.get("practice",false):
		return
	if opts.get("tutorial", false) and not id in ["hit_part", "trophy", "weak"]:
		return
	if not M.d.get("explain", true):
		M.rule(id, case_text)
		return
	if not M.rule(id, case_text):
		return
	# Guillemets keep the rule's name a word: the glossary would otherwise swap it for a bare icon.
	_jline(("Новое правило: «%s»" if M.lang()=="ru" else "New rule: «%s»") % T.rule_name(id), U.GOLD, "eye", T.rule_text(id))
	var tw := create_tween()
	journal_panel.modulate = Color(1.4, 1.2, 0.9)
	tw.tween_property(journal_panel, "modulate", Color(1, 1, 1), 1.2)

func _shake() -> void:
	var tw := create_tween()
	var o: Vector2 = mv.position
	for k in 4:
		tw.tween_property(mv, "position", o + Vector2(randf_range(-6, 6), randf_range(-4, 4)), 0.04)
	tw.tween_property(mv, "position", o, 0.05)

func _check_end() -> void:
	if b.result == "" or _over != null:
		return
	if not opts.get("practice",false):
		M.save()
	if opts.get("tutorial",false):
		_lesson_mark(null)
	coach.stop()
	# Floating damage has a higher z-index than the paper. Stop showing the
	# battlefield as soon as the result takes over, including on rotation.
	mv.hide()
	_flight.hide()
	U.sfx("bell" if b.result == "win" else "breath")
	journal_panel.modulate = Color(0.55,0.55,0.55)
	_result_panel()

func _result_panel() -> void:
	var ru := M.lang()=="ru"
	var won: bool = b.result=="win"
	var place: String = D.places.get(opts.get("place",""),{}).get("art","sc_night")
	_over = Control.new()
	U.full(_over)
	add_child(_over)
	_over.add_child(U.backdrop(U.scene_art("res://art/bg/"+place+".jpg",portrait),0.58))
	_over.add_child(Atmos.new().setup(Vector2(0.5,0.22),0.8 if won else 0.1,0.75))
	var center := CenterContainer.new()
	U.full(center)
	_over.add_child(center)
	var spread := size.x >= 850 and not portrait
	var compact := size.y < 800 and not spread
	var layout := BoxContainer.new()
	layout.vertical = not spread
	layout.add_theme_constant_override("separation",42 if spread else 12)
	center.add_child(layout)
	var hero := U.vbox(6)
	hero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	layout.add_child(hero)
	var verdict: String = T.t(b.result)
	if b.h.mode == "watch" and won:
		verdict = "Дозор окончен" if ru else "Vigil complete"
	elif b.h.mode == "watch" and b.result == "fled":
		verdict = "Огонь погас" if ru else "Flame lost"
	var species: Dictionary = D.rivals.get(b.body.get("rival",""),D.families[b.body.fam])
	for boss in D.bosses.values():
		if boss.body == b.body.fam:
			species = boss
			break
	var accent := U.GOLD if won else Color("edaa95")
	hero.add_child(U.title(verdict,37 if compact else 43,accent))
	var edge := 160 if compact else (265 if spread else 242)
	if compact and b.result=="fled" and not b.trophies.is_empty():
		edge = 115
	hero.add_child(Laurel.new().setup(U.tex(U.family_portrait(b.body.fam)),edge,won,Color(species.get("tint","ffffff"))))
	hero.add_child(U.title(T.nm(species),28))
	var v := U.vbox(8 if compact else 14)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.custom_minimum_size.x = minf(390,size.x-36)
	layout.add_child(v)
	v.add_child(U.divider(280))
	var row := U.hbox(6)
	v.add_child(row)
	var metrics := [["Ходов" if ru else "Turns",b.turn],["Лучший удар" if ru else "Best hit",b.stats.big],["Трофеи" if ru else "Trophies",b.trophies.size()]]
	for metric in metrics:
		var col := U.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(U.title(str(metric[1]),30,accent))
		col.add_child(U.hand(metric[0],18,U.BONE,HORIZONTAL_ALIGNMENT_CENTER,false))
		row.add_child(col)
	if not b.trophies.is_empty() and b.result!="lose":
		var prizes := U.hbox(4)
		prizes.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(prizes)
		for tr in b.trophies:
			var width := minf(82,(v.custom_minimum_size.x-8)/b.trophies.size()-4)
			var col := U.vbox(3)
			col.custom_minimum_size.x = width
			col.add_child(Laurel.new().setup(Leaf.part_art(tr[0],tr[1])[0],width,won))
			col.add_child(U.hand(D.part_name({"fam":tr[0],"id":tr[1]},M.lang()),17,U.BONE,HORIZONTAL_ALIGNMENT_CENTER))
			prizes.add_child(col)
	var line := ""
	if b.result == "fled":
		line = "Вы пропустили урон в двух ответах зверя. Плата снижена вдвое." if ru else "You took damage on two enemy turns. You earn half pay."
		if b.h.mode!="watch":
			line = "Время вышло. Приказ выплатит половину." if ru else "Time ran out. The Prikaz pays half."
	elif won and b.h.mode == "watch":
		line = ("Огонь сохранён · %d из 2" if ru else "Flame saved · %d of 2") % b.h.flame
	elif won and b.h.get("storm",false) and b.h.get("reaped",false):
		line = "Гроза и Жатва за один бой" if ru else "Storm and Reap in one fight"
	elif won and b.full_haul():
		line = "Собраны все трофеи" if ru else "All trophies collected"
	var next := T.t("next")
	if opts.get("tutorial",false):
		if not won:
			next = "Повторить бой" if ru else "Retry fight"
			line = "Перед концом хода проверьте прогноз. Защита действует один ход." if ru else "Check the forecast before ending your turn. Guard lasts one turn."
		else:
			next = "К Скупщику" if ru else "Meet the Buyer"
			if not b.full_haul():
				line = "Трофей можно продать или оставить." if ru else "Sell your trophy or keep it."
	if line != "":
		v.add_child(U.hand(line,20,accent,HORIZONTAL_ALIGNMENT_CENTER))
	if not won:
		v.add_child(U.button("Последний ход" if ru else "Last turn",_show_log,19))
	v.add_child(U.seal_button(next,func(): finished.emit(b.result),22))
	move_child(coach,-1)

# ---------------------------------------------------------------- the mentor: tutorial and what things mean

func _plaque(t: int) -> Control:
	return mv._plaques.get(t, null)

# Only the fixed opening hand is guided. After the first trophy all moves are legal.
func _lesson_card() -> String:
	if not opts.get("tutorial",false) or b.result != "" or b.turn != 1 or not b.trophies.is_empty():
		return ""
	return ["sol","uklon","udar"][b.played] if b.played < 3 else ""

func _lesson_mark(target: Control) -> void:
	if is_instance_valid(_lesson_focus):
		_lesson_focus.hide()
		_lesson_focus.queue_free()
	if not target:
		return
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color.TRANSPARENT
	edge.border_color = Color("ffdb82")
	edge.set_border_width_all(3)
	edge.set_corner_radius_all(5 if target is CardW else 14)
	edge.draw_center = false
	_lesson_focus = Panel.new()
	_lesson_focus.mouse_filter = MOUSE_FILTER_IGNORE
	_lesson_focus.add_theme_stylebox_override("panel", edge)
	target.add_child(_lesson_focus)
	U.full(_lesson_focus)
	_lesson_focus.grow_horizontal = GROW_DIRECTION_BOTH
	_lesson_focus.grow_vertical = GROW_DIRECTION_BOTH
	_lesson_focus.offset_left = -2
	_lesson_focus.offset_right = 2
	_lesson_focus.offset_top = -2
	_lesson_focus.offset_bottom = 2
	var pulse := _lesson_focus.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_lesson_focus,"modulate:a",0.48,0.65)
	pulse.tween_property(_lesson_focus,"modulate:a",1.0,0.65)

func _lesson_hint(stuck: bool, redirect := false) -> void:
	var lines: Dictionary = D.tutorial.fight
	var required := _lesson_card()
	var focus: Control
	var copy := ""
	if required != "":
		for card in hand_box.get_children():
			if card.id == required:
				focus = card
				break
		if _sel >= 0:
			focus = _plaque(0)
		match required:
			"sol":
				copy = Coach.txt(lines.salt) % b.h.power if _sel < 0 else Coach.txt(lines.arms)
			"uklon":
				var base := int(D.card("uklon").block)
				copy = Coach.txt(lines.guard) % [base,b.guard_value(base)]
			"udar":
				copy = Coach.txt(lines.strike if _sel < 0 else lines.trophy)
		if redirect:
			var action := _target_name(0) if _sel >= 0 else T.card_name(required)
			copy = Coach.txt(lines.redirect) % action
	elif _sel >= 0:
		if -1 not in b.targets_for(b.hand[_sel]):
			focus = _plaque(1)
			copy = Coach.txt(lines.cleaver)
		else:
			focus = _plaque(-1)
			copy = Coach.txt(lines.aim if b.alive(1) else lines.finish)
	elif stuck:
		focus = end_btn
		copy = Coach.txt(lines.first_end if b.turn == 1 and b.played == 3 else lines.end)
	elif b.turn == 1:
		copy = Coach.txt(lines.extra)
	elif b.full_haul():
		copy = Coach.txt(lines.finish)
	elif b.turn > 2 and b.played == 0:
		copy = Coach.txt(lines.risk) % [b.HAUL_GUARD,b.AGONY + b.parts.size()]
	else:
		copy = Coach.txt(lines.free)
	_lesson_mark(focus)
	hint.text = copy
	var fs := 18 if portrait else 19
	var font := hint.get_theme_font("font")
	while fs > 15 and font.get_multiline_string_size(copy,HORIZONTAL_ALIGNMENT_CENTER,-1,fs).x > hint.size.x - 6:
		fs -= 1
	hint.add_theme_font_size_override("font_size",fs)


func _tap_explain(e: InputEvent, c: Control, key: String) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var note := Coach.txt(D.tutorial.status[key])
		if b.chv("contract") > 0:
			note += "\n" + T.haul_tip()
		if opts.get("prize","") != "":
			note += "\n" + T.L(["За победу со всеми трофеями — ","Win with all trophies for "]) + T.nm(D.charms[opts.prize])
		_explain(note,c,T.t("trophies"),U.icon("satchel"))

## Buttons keep their tap; a long press on them explains them.
var _hold_n := 0
func _hold_explain(e: InputEvent, c: Button, key: String) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_hold_n += 1
		if e.pressed:
			var my := _hold_n
			get_tree().create_timer(0.5).timeout.connect(func():
				if my == _hold_n and c.is_pressed() and not coach.busy():
					c.disabled = true
					coach.finished.connect(func(): c.disabled = b.result != "", CONNECT_ONE_SHOT)
					_explain(Coach.txt(D.tutorial.status[key]),c,c.text.replace("\n"," "),U.icon("seal" if key=="end" else "satchel")))

func _material_help(mat: String) -> String:
	return T.material_help(mat,b.WEAK+b.chv("weak_plus"),b.place.get("no_fire",0) != 0)

func _leaf(page: Dictionary, at = null) -> void:
	if coach.busy():
		return
	U.sfx("page",-6)
	page.footer = ("К журналу" if M.lang()=="ru" else "Back to journal") if is_instance_valid(_log_over) else ("К бою" if M.lang()=="ru" else "Back to battle")
	coach.run([{"page":page,"at":at}])

func _explain(text: String, at, heading := "", glyph: Texture2D = null) -> void:
	var ru := M.lang()=="ru"
	var title := heading if not heading.is_empty() else ("Как играть" if ru else "How to play")
	var rows := []
	var entry := at == null and not heading.is_empty()
	var split := text.split("\n",false)
	for i in split.size():
		var label := ""
		if entry and split.size()>1:
			label = ("Событие" if ru else "Event") if i==0 else ("Правило" if ru else "Rule")
		rows.append(Leaf.row("eye" if i==0 else "candle",label,split[i]))
	var kicker := ("Журнал боя" if ru else "Battle log") if entry else ("Ход %d" if ru else "Turn %d") % b.turn
	_leaf({"title":title,"kicker":kicker,"art":[glyph if glyph else U.icon("eye")],"rows":rows},at)

func _forecast_page() -> void:
	var ru := M.lang()=="ru"
	var next := "Удар скрыт" if ru else "Hidden strike"
	var rows := []
	if _forecast.has("attack"):
		next = ("Удар на %d" if ru else "Strike for %d") % _forecast.attack
	var left: int = maxi(0,b.h.hp-_forecast.get("loss",0))
	var known := _forecast.has("loss")
	var title := ("Останется %d/%d" if ru else "%d/%d HP left") % [left,b.h.max] if known else ("Исход скрыт" if ru else "Uncertain")
	var shield := ("Защита %d" if ru else "Guard %d") % b.h.block
	var outcome := "Точные потери пока неизвестны." if ru else "The exact health loss is unknown."
	if known:
		outcome = ("Потеря здоровья · %d" if ru else "Health lost · %d") % _forecast.loss
		if left == 0:
			outcome = "Смертельный удар!" if ru else "Lethal strike!"
		elif _forecast.loss==0:
			outcome = "Здоровье сохранится." if ru else "No health lost."
	rows.append(Leaf.row("blow",next+"  ·  "+shield,outcome))
	if b.omen_live():
		rows.append(Leaf.row("blood",T.omen_name(b.parts[b.omen_target()].omen),_curse_text()))
	var place: Dictionary = D.places.get(opts.get("place", ""), {})
	if not place.is_empty():
		rows.append(Leaf.row("eye",T.nm(place),place.get("rule_"+M.lang(),""),Leaf.GREEN))
	var page := {"title":title,"art":[U.icon("guard")],"rows":rows,"kicker":"Конец хода" if ru else "End of turn"}
	if known:
		page.merge({"hp":left,"maximum":b.h.max,"subtitle":("Сейчас %d" if ru else "Currently %d") % b.h.hp})
	_leaf(page,threat)

func _inspect_target(t: int) -> void:
	if t < -1 or t >= b.parts.size() or coach.busy():
		return
	var ru := M.lang()=="ru"
	var body := t == -1
	var p: Dictionary = b.body if body else b.parts[t]
	var hidden: bool = not body and p.silhouette
	var acting: bool = b.cyc==t and b.result==""
	var rows := []
	var page := {"title":_target_name(t),"hp":maxi(0,p.hp),"maximum":p.max,"rows":rows}
	if b.body.has("rival") and (body or t == 0):
		var foe: Dictionary = D.rivals[b.body.rival]
		rows.append(Leaf.row("blow",T.nm(foe),T.L(foe.trait) if b.signature_live(b.body.rival) else ("Повадка сорвана." if ru else "Trait disabled.")))
	if b.omen_live() and t == b.omen_target():
		rows.append(Leaf.row("blood",T.omen_name(p.omen),_curse_text()))
	if p.has("relic"):
		var cd: Dictionary = D.relics[p.relic]
		rows.append(Leaf.row("brand_own",("Редкий трофей · " if ru else "Rare trophy · ") + T.nm(cd),cd["desc_" + M.lang()],Leaf.GREEN))
	if p.get("brand","") == "own":
		rows.append(Leaf.row("silver",T.t("brand_own"),("Верните трофей и получите %d монет." if ru else "Reclaim the trophy for %d silver.") % R.RECLAIM))
	var meter := ("Здоровье" if ru else "Health") if body else ("Прочность" if ru else "Strength")
	page.subtitle = "%s   %d / %d" % [meter,page.hp,p.max]
	if hidden:
		page.kicker = "Неизвестная часть" if ru else "Unknown part"
		page.art = [U.icon("eye")]
		if acting:
			rows.append(Leaf.row("blow","Действует сейчас" if ru else "Acting now","Сила удара скрыта." if ru else "Attack strength is hidden."))
		rows.append(Leaf.row("eye","Нет улик" if ru else "No clues",Coach.txt(D.tutorial.inspect.sil),Leaf.GREEN))
		_leaf(page,_plaque(t))
		return
	page.kicker = T.nm(D.families[p.fam])
	page.art = [U.tex(U.family_portrait(p.fam))] if body else Leaf.part_art(p.fam,p.id)
	if p.has("mutation") and not p.regrown:
		rows.append(Leaf.row("eye",T.mutation_name(p.mutation),T.mutation_tip(p.mutation),Leaf.GREEN))
	var details := []
	if body:
		if D.families[p.fam].get("district",false):
			rows.append(Leaf.row("eye","Повадка" if ru else "Habit",D.families[p.fam]["habit_" + M.lang()]))
		if p.armor>0:
			details.append(Coach.txt(D.tutorial.inspect.armor) % p.armor)
		if b.bleeding()>0:
			details.append(Coach.txt(D.tutorial.inspect.bleed) % b.bleeding())
		if not acting:
			rows.append(Leaf.row("blood","Исход боя" if ru else "End of battle",Coach.txt(D.tutorial.inspect.body_note)))
	else:
		if p.covers != -2 and b.alive(t):
			details.append(Coach.txt(D.tutorial.inspect.covers) % _target_name(p.covers))
		if p.poison>0:
			details.append(("Яд · %d" if ru else "Poison · %d") % p.poison)
		if not p.traps.is_empty():
			details.append(("Капканы · %d" if ru else "Traps · %d") % p.traps.size())
		if p.get("alien",false):
			details.append("Чужая часть" if ru else "Foreign part")
		if p.get("brand","")!="":
			details.append(T.t("brand_"+p.brand))
	if acting or not body:
		var action := "В ход зверя" if ru else "Beast’s turn"
		var effect := Coach.txt(D.tutorial.inspect.body_note) if body else T.part_text(p,not acting).replace("в след. ход","в следующий ход")
		if acting:
			if not body and p.skip>0:
				action = "Пропустит ход" if ru else "Skips this turn"
				effect = ""
			elif not body and p.turned>0:
				action = "Ударит по зверю" if ru else "Attacks the beast"
				effect = ""
			elif not body and p.traps.any(func(tr): return tr.get("cancel",0)>0):
				action = "Капкан сорвёт действие" if ru else "Trap cancels this action"
				effect = ""
			elif b.intents_hidden():
				action = "Удар скрыт" if ru else "Hidden strike"
			elif b.shown_intent()>0:
				action = ("Сейчас ударит на %d" if ru else "Next strike · %d") % b.shown_intent()
			else:
				action = "Без прямого урона" if ru else "No direct damage"
		if not effect.is_empty() or acting:
			rows.append(Leaf.row("blow",action,effect.left(1).to_upper()+effect.substr(1) if not effect.is_empty() else ""))
	if b.cover_of(t)>=0:
		details.append(Coach.txt(D.tutorial.inspect.covered))
	if not details.is_empty():
		rows.append(Leaf.row("guard","Особенности" if ru else "Traits"," · ".join(details)))
	if not body or mv.reveal_weakness or M.knows_weak(p.fam):
		var bonus: int = b.WEAK+b.chv("weak_plus")
		var weakness := ("%s   +%d к урону" if ru else "%s   +%d damage") % [T.mat(p.weak).capitalize(),bonus]
		if p.weak=="fire" and b.place.get("no_fire",0):
			weakness = "Огонь здесь без бонуса" if ru else "No fire bonus here"
		var warning := ("%s разозлит зверя и не нанесёт урона." if ru else "%s enrages the beast and deals no damage.") % T.mat(p.foreign).capitalize()
		rows.append(Leaf.row(p.weak,weakness,warning,Leaf.GREEN))
	else:
		rows.append(Leaf.row("eye","Слабость неизвестна" if ru else "Unknown weakness",Coach.txt(D.tutorial.inspect.weak_unknown),Leaf.GREEN))
	if _sel>=0 and mv._preview.has(t) and mv._preview[t]!="?":
		var chosen = b.hand[_sel] if _sel_zone=="hand" else b.belt[_sel]
		var loss := int(mv._preview[t])
		var result := ("Останется %d из %d" if ru else "%d of %d left") % [maxi(0,p.hp-loss),p.max]
		if loss >= p.hp and not body:
			result = "Часть будет отсечена." if ru else "This part will be severed."
		rows.push_front(Leaf.row("candle",("%s   ·   %d урона" if ru else "%s   ·   %d damage") % [T.card_name(chosen.id),loss],result))
	if not body:
		var reward := "Трофей" if ru else "Trophy"
		var tip := "Отсеките часть до гибели зверя." if ru else "Sever this part before the beast dies."
		if p.regrown:
			reward = "Отросшая часть" if ru else "Regrown part"
			tip = "Повторного трофея не будет." if ru else "No second trophy."
		elif b.body.habit=="postmortem":
			tip = "После отсечения ударит ещё раз." if ru else "It strikes once more after being severed."
		elif b.body.habit=="regrow":
			tip = "После отсечения часть отрастёт." if ru else "It grows back after severing."
		if p.on_cut.has("burst"):
			tip += (" При отсечении ударит на %d." if ru else " Deals %d on severing.") % p.on_cut.burst
		if b.chv("contract") > 0 and not p.regrown and b.trophies.size() == b.parts.size()-1:
			tip += " " + T.haul_tip()
			if opts.get("prize","") != "":
				tip += (" За победу — " if ru else " Win to earn ") + T.nm(D.charms[opts.prize]) + "."
		rows.append(Leaf.row("satchel",reward,tip))
	_leaf(page,_plaque(t))

func _inspect_card(c) -> void:
	var ru := M.lang()=="ru"
	var page := Leaf.card_page(c,b.WEAK+b.chv("weak_plus"),_card_context(c.zone=="belt"))
	if c.zone in ["hand","belt"] and c.index >= 0:
		var preview: Dictionary = b.damage_preview(c.index,c.zone=="belt",mv.reveal_weakness or M.knows_weak(b.body.fam),{})
		if preview.has(b.cyc) and preview[b.cyc] != "?":
			var effect := ("Урон по цели «%s» сейчас — %s." if ru else "Damage to %s now — %s.") % [_target_name(b.cyc),preview[b.cyc]]
			var strike: Dictionary = page.rows[0]
			if opts.get("tutorial",false) and b.played==0 and b.turn==1 and c.id in ["udar","sol"]:
				effect += "\n" + ("Соль  5 + 3 = 8   ·   Железо  6" if ru else "Salt  5 + 3 = 8   ·   Iron  6")
			strike.body = effect + ("\n" + strike.body if strike.body != "" else "")
	_leaf(page,c)

func handle_back() -> bool:
	if coach.busy():
		coach.next()
	elif is_instance_valid(_log_over):
		_close_log()
	elif _sel >= 0:
		_sel = -1
		hint.text = ""
		_sync()
	else:
		return false
	return true
