extends Control
## Screens and the flow between them: title -> prologue (first launch) -> the Prikaz hut -> a run:
## board -> trail -> packing -> fight -> reward -> ... village ... -> the Miller -> end of the run.
## Every screen is rebuilt from state, so turning the phone (or resizing the window) just redraws it.

const Fieldbook = preload("res://game/fieldbook.gd")
const Reader = preload("res://game/reader.gd")
const Leaf = preload("res://game/inspection.gd")
const Laurel = preload("res://game/laurel.gd")
const Panorama = preload("res://game/panorama.gd")
const Coach = preload("res://game/coach.gd")
const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const T = preload("res://game/texts.gd")
const U = preload("res://game/ui.gd")
const Glossary = preload("res://game/glossary.gd")
const R = preload("res://game/run.gd")
const B = preload("res://game/battle.gd")
const Bot = preload("res://game/bot.gd")
const CardW = preload("res://game/card.gd")
const Effects = preload("res://game/card_effects.gd")
const BV = preload("res://game/battle_view.gd")
const Atmos = preload("res://game/atmos.gd")
const REGION_MUSIC := {"swamp": "marsh", "forest": "forest", "manor": "manor"}

var run: R
var screen: Control
var _term_tip: ColorRect
var current := Callable()
var bview: Control
var battle
var portrait := false
var _layout_size := Vector2.ZERO
var _resize_pending := false
var _tut := {}
var _settings_from_hub := false
var _turn_page := Callable()
var _swipe_origin := Vector2.ZERO
var _swiping := false
var _back_ms := -1000
var _class_index := 0
var _order_index := 0
var _family_index := 0
var _last_turn := ""
var _last_entries := []
var _read_rules := {}
var _rule_index := 0
var _rule_menu := false
var _rule_group := 0
var _rule_from_title := false
var _from_contents := false
var _clue_index := 0
var _pack_zone := "bag"
var _pack_kind := ""        # packing filter: attack, guard, trap, skill or "" for all
var _pack_mat := ""         # packing filter: a material, "none", "clues" or "" for all
var _buyer_index := 0
var _buyer_mode := ""
var _shop_page := 0
var _shop_charms := false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_back()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_back()
	if is_instance_valid(_term_tip):
		return
	if e is InputEventScreenTouch and e.index == 0:
		if e.pressed:
			_swipe_origin = e.position
			_swiping = e.position.x < 22 or (not is_instance_valid(_modal_root) and not _coach_visible())
		else:
			_swiping = false
	elif e is InputEventScreenDrag and e.index == 0 and _swiping:
		var delta: Vector2 = e.position - _swipe_origin
		if absf(delta.y) > 40:
			_swiping = false
		elif absf(delta.x) > 72:
			_swiping = false
			if _swipe_origin.x < 22 and delta.x > 0:
				_back()
			elif _turn_page.is_valid() and not is_instance_valid(_modal_root) and not _coach_visible():
				screen.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
				_turn_page.call(-signi(int(delta.x)))

func _coach_visible() -> bool:
	return screen != null and screen.get_children().any(func(n): return n is Coach and n.visible)

func _back() -> void:
	if is_instance_valid(_term_tip):
		_hide_term()
		return
	var now := Time.get_ticks_msec()
	if now - _back_ms < 200:
		return
	_back_ms = now
	if is_instance_valid(_modal_root):
		_dismiss_modal()
		return
	for node in screen.get_children():
		if node is Coach and node.visible:
			node.stop()
			node.queue_free()
			return
	if bview and bview.handle_back():
		return
	if current == _title:
		_modal("Выйти из игры?" if _ru() else "Exit the game?", func(col):
			col.add_child(U.button("Выйти" if _ru() else "Exit", func(): get_tree().quit(), 20)))
	elif current == _rules and not _rule_menu and _from_contents:
		_rule_group = _rule_index / 6
		_rule_menu = true
		_rules()
	elif current == _rules and _rule_from_title:
		title()
	elif current == _family_gallery:
		_show(_bestiary)
	elif current in [_rules, _classes, _bestiary, _wall] or (current == _settings and _settings_from_hub):
		hub()
	elif current == _pack and run and not run.order.has("boss"):
		_show(_trail)
	elif current == _pro_pack:
		_pro_trail()
	elif current == _pro_trail:
		title()
	elif current == _hub or current == _settings:
		title()
	elif current in [_board, _trail, _village, _pack, _road, _fork, _guest, _tale] and run:
		_save_run()
		title()
	else:
		# Never roll back a played turn or a pending reward via navigation.
		_modal("Пауза" if _ru() else "Paused", func(col):
			col.add_child(U.button(T.t("settings"), _game_settings, 19))
			if bview:
				var place: Dictionary = D.places.get(bview.opts.get("place",""),{})
				var turn := ("Ход %d" if _ru() else "Turn %d") % bview.b.turn
				col.add_child(Panorama.new().setup(place.get("art","sc_night"),106,T.nm(place) if not place.is_empty() else turn,turn if not place.is_empty() else ""))
				_fact(col,"stat_hp","%d / %d" % [bview.b.h.hp,bview.b.h.max],"Завершите бой перед выходом, чтобы сохранить результат." if _ru() else "Finish the battle before leaving to keep its outcome.",U.RUST)
			if not run:
				col.add_child(U.button("В главное меню" if _ru() else "Title screen", title, 19))
			elif run.result != "":
				col.add_child(U.button(T.t("to_hub"), hub, 19)))


## The phone held upright gets a narrower logical screen. Wide windows keep 680 lines.
func _fit_scale() -> void:
	var ws := Vector2(get_window().size)
	if ws.x <= 0 or ws.y <= 0:
		return
	var tall := ws.y > ws.x * 1.05
	var base := 430 if tall else 680
	var want := Vector2i(base, base)
	if get_tree().root.content_scale_size != want:
		get_tree().root.content_scale_size = want

func _ready() -> void:
	add_to_group("term_guide")
	D.load_all()
	M.load_meta()
	_fit_scale()
	get_window().size_changed.connect(_fit_scale)
	U.full(self)
	resized.connect(_on_resize)
	portrait = size.y > size.x * 1.05
	title()

func _on_resize() -> void:
	# A rotation first resizes the viewport at the old scale. Let the window
	# finish updating content_scale_size before placing any absolute controls.
	if not _resize_pending:
		_resize_pending = true
		_reflow.call_deferred()

func _reflow() -> void:
	_hide_term()
	_resize_pending = false
	if size.x <= 0 or size.y <= 0 or size.is_equal_approx(_layout_size):
		return
	portrait = size.y > size.x * 1.05
	_layout_size = size
	_swiping = false
	var overlay := _modal_redraw
	var back_to := _modal_return
	# The battle owns its live hand, targeting and tutorial. It lays itself out on resize.
	if bview == null and current.is_valid():
		current.call()
	if overlay.is_valid():
		overlay.call()
		_modal_return = back_to

func _clear() -> void:
	_hide_term()
	_layout_size = size
	portrait = size.y > size.x * 1.05
	_swiping = false
	_turn_page = Callable()
	_modal_root = null
	_modal_redraw = Callable()
	_modal_return = Callable()
	if screen:
		screen.queue_free()
	screen = Control.new()
	U.full(screen)
	add_child(screen)
	bview = null

func _show(fn: Callable) -> void:
	if fn == _pack and current != _pack:
		_pack_zone = "bag"
	current = fn
	fn.call()

## Wide story paintings with a separate composition for narrow screens.
func _scene_art(path: String) -> String:
	return U.scene_art(path,portrait)

## A centred column over a background, scrolling if it is long (only the battle must fit without it).
## The candle light and the fog lie over it.
func _column(bg: String, dim := 0.55, maxw := 900.0, light := Vector2(0.1, 0.95)) -> VBoxContainer:
	_clear()
	if bg != "":
		screen.add_child(U.backdrop(_scene_art(bg), dim))
	var reader := Reader.new()
	screen.add_child(reader)
	U.full(reader)
	var sc := reader.scroll
	var mc := MarginContainer.new()
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var side := maxf(14.0, (size.x - maxw) / 2.0)
	mc.add_theme_constant_override("margin_left", int(side))
	mc.add_theme_constant_override("margin_right", int(side))
	mc.add_theme_constant_override("margin_top", 18)
	mc.add_theme_constant_override("margin_bottom", 32)
	sc.add_child(mc)
	var v := U.vbox(14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mc.add_child(v)
	_atmos(light,0.25,0.16)
	return v

func _atmos(light := Vector2(0.1, 0.95), warm := 1.0, fog := 0.8) -> void:
	screen.add_child(Atmos.new().setup(light, warm, fog))

func _h1(v: Control, text: String) -> void:
	v.add_child(U.heading(text, 38 if size.x > 600 else 32))

func _p(v: Control, text: String, size := 20, col := U.BONE) -> Label:
	var l := U.label(text, size, col)
	v.add_child(l)
	return l

## Handwriting on a sheet of paper.
func _sheet_note(v: Control, text: String, size := 24, literal := false) -> PanelContainer:
	var pan := U.sheet()
	var line := U.hand(text, size, U.INK)
	line.literal = literal
	pan.add_child(line)
	v.add_child(pan)
	return pan

func _ru() -> bool:
	return M.lang() == "ru"

# ---------------------------------------------------------------- painted scenes with places to tap

func _village_spot(at: Vector2, key: String, action: String, cb: Callable) -> void:
	var button := U.village_sign(key,T.t(key),action if M.d.explain else "",cb)
	screen.add_child(button)
	button.reset_size()
	var center := at * size
	var half := button.size / 2
	var bottom := 84 if run.trophies.is_empty() else 154
	button.position = center.clamp(half + Vector2(9,110), size - half - Vector2(9,bottom)) - half

var _modal_root: Control
var _modal_redraw := Callable()
var _modal_return := Callable()
var _open := ""

## A sheet laid over the scene. fill(col) builds its contents; tapping outside or "Закрыть" closes it.
func _open_overlay(shade := Color(0, 0, 0, 0.55)) -> void:
	_close_modal()
	for child in screen.get_children():
		if child is Reader:
			child.set_process_input(false)
	_modal_root = Control.new()
	U.full(_modal_root)
	screen.add_child(_modal_root)
	var dim := ColorRect.new()
	dim.color = shade
	U.full(dim)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_dismiss_modal())
	_modal_root.add_child(dim)

func _leaf_modal(page: Dictionary) -> void:
	_open_overlay()
	_modal_redraw = _leaf_modal.bind(page)
	U.sfx("page",-6)
	var leaf := Leaf.new()
	_modal_root.add_child(leaf)
	leaf.setup(page)
	leaf.fit(size)
	leaf.position = ((size-leaf.size)/2).round()
	leaf.modulate.a = 0.0
	leaf.create_tween().tween_property(leaf,"modulate:a",1.0,0.16)

func _modal(title: String, fill: Callable) -> void:
	_open_overlay()
	_modal_redraw = _modal.bind(title,fill)
	var w := minf(size.x - 20, 640)
	var pan := U.sheet()
	_modal_root.add_child(pan)
	var body := U.vbox(6)
	pan.add_child(body)
	var reader := Reader.new()
	body.add_child(reader)
	var sc := reader.scroll
	var col := U.vbox(4 if _open in ["shop","buyer"] else 8)
	col.custom_minimum_size.x = w - 68
	col.size.x = w - 68
	sc.add_child(col)
	var header := U.title(title, 27, U.INK)
	header.literal = true
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.custom_minimum_size.x = w - 68
	col.add_child(header)
	if _open not in ["shop","buyer"]:
		col.add_child(U.divider(220, false))
	fill.call(col)
	var caption := "Закрыть" if _ru() else "Close"
	if title == ("Разбор улики" if _ru() else "Clue details"):
		caption = "К карте местности" if _ru() else "Back to map"
	if title == ("Пауза" if _ru() else "Paused"):
		caption = ("Продолжить бой" if _ru() else "Resume fight") if bview else ("Продолжить" if _ru() else "Continue")
	elif current == _title:
		caption = "Остаться в игре" if _ru() else "Stay in game"
	var close := U.button(caption,_dismiss_modal,18)
	body.add_child(close)
	var fit := func():
		if not is_instance_valid(col) or not pan.is_inside_tree():
			return
		var h := minf(col.get_combined_minimum_size().y + 3, size.y - 184)
		reader.custom_minimum_size = Vector2(w - 68, h)
		pan.size = Vector2(w, h + 104)
		pan.position = Vector2((size.x - pan.size.x) / 2, maxf(54, (size.y - pan.size.y) / 2))
		pan.pivot_offset = pan.size / 2
	col.minimum_size_changed.connect(fit)
	fit.call()
	pan.scale = Vector2(0.96, 0.96)
	pan.pivot_offset = pan.size / 2
	pan.create_tween().tween_property(pan, "scale", Vector2(1, 1), 0.12)

func _dismiss_modal() -> void:
	var back_to := _modal_return
	_close_modal()
	if back_to.is_valid():
		back_to.call()
	else:
		if _open == "buyer":
			U.music("village")
		_open = ""

func _close_modal() -> void:
	_hide_term()
	_modal_redraw = Callable()
	_modal_return = Callable()
	if _modal_root and is_instance_valid(_modal_root):
		_modal_root.queue_free()
		for child in screen.get_children():
			if child is Reader:
				child.set_process_input(true)
	_modal_root = null

## The run's health, money, trophies and arsenal pinned to the top of a scene.
func _scene_bar() -> void:
	var bar := U.vbox(0)
	bar.position = Vector2(8, 6)
	bar.custom_minimum_size.x = size.x - 16
	screen.add_child(bar)
	_top_bar(bar)

func _save_run() -> void:
	M.d.run = run.to_dict() if run and run.result == "" else {}
	M.save()

# ---------------------------------------------------------------- title, settings

func title() -> void:
	run = null
	_show(_title)

func _title() -> void:
	U.music("title")
	_settings_from_hub = false
	_clear()
	U.ambience("wind")
	var art := "title-art" if portrait else "title-wide"
	screen.add_child(U.backdrop("res://art/amber/%s.png" % art))
	var saved_run: bool = not M.d.get("run", {}).is_empty()
	var shade_start := 0.48 if saved_run else 0.67
	U.wash(screen, PackedColorArray([Color("ffe5b300"),Color("31161500"),Color("1c0c0af9")]), PackedFloat32Array([0,shade_start,1]))
	if not portrait:
		U.wash(screen,PackedColorArray([Color("201110ce"),Color("26111000")]),PackedFloat32Array([0,0.68]),true)
	var mw := minf(size.x - 42, 356)
	var cx := maxf(mw/2+12,size.x * (0.5 if portrait else 0.265))
	var menu := U.vbox(9)
	screen.add_child(menu)
	menu.custom_minimum_size.x = mw
	if not M.d.get("run", {}).is_empty():
		menu.add_child(U.seal_button(T.t("continue"), _continue_run, 24))
		var saved: Dictionary = M.d.run
		var cls: String = saved.get("cls","")
		if D.classes.has(cls):
			var place: String = saved.get("order",{}).get("place","")
			var where := T.nm(D.places[place])+"  ·  " if D.places.has(place) else ""
			menu.add_child(U.hand("%s  ·  %s%s" % [T.nm(D.classes[cls]), where, str(int(saved.get("hp",0)))+" / "+str(int(saved.get("max_hp", D.classes[cls].hp)))],18,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER,false))
		menu.add_child(U.button("Новый забег" if _ru() else "New run", _begin, 22))
	else:
		var start := U.seal_button(T.t("begin"), _begin, 26)
		if _ru():
			start.add_theme_font_override("font", U.font("cover"))
		menu.add_child(start)
	if not M.d.prologue:
		menu.add_child(U.link(T.t("skip"), func():
			M.d.prologue = true
			M.save()
			hub(), 20))
	var links := U.hbox(4)
	menu.add_child(links)
	links.add_child(U.link("Обучение" if _ru() else "Tutorial", func():
		_tut = {"practice": M.d.prologue}
		_pro_trail(), 18))
	links.add_child(U.link(T.t("rules"), func():
		_rule_menu = false
		_from_contents = false
		_rule_from_title = true
		_show(_rules), 20))
	links.add_child(U.link(T.t("settings"), func(): _show(_settings), 20))
	for i in links.get_child_count():
		var link: Button = links.get_child(i)
		link.icon = U.ornament(["learn","book","gear"][i])
		link.add_theme_font_size_override("font_size", 17)
		link.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		link.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		link.add_theme_constant_override("icon_max_width", 23)
		link.add_theme_color_override("font_color", U.BONE)
	menu.reset_size()
	menu.position = Vector2(cx - mw/2, size.y - menu.size.y - size.y * 0.032)
	var head := U.vbox(-3)
	head.custom_minimum_size.x = mw
	screen.add_child(head)
	var ink := Color("421e18") if portrait else U.BONE
	var crest := U.image("res://art/amber/antlers.svg",Vector2(0,clampf(size.y*0.055,26,54)))
	if not portrait:
		crest.modulate = Color(3.2,5.0,5.2)
	head.add_child(crest)
	var fs := mini(85,roundi(size.y*0.103))
	var face := U.font("cover" if _ru() else "display")
	var word: String = T.t("title").to_upper()
	while face.get_string_size(word, HORIZONTAL_ALIGNMENT_CENTER,-1,fs).x > mw:
		fs -= 1
	var logo := U.title(word, fs, ink)
	logo.add_theme_font_override("font", face)
	head.add_child(logo)
	head.add_child(U.divider(218,not portrait))
	var region := U.title("БОЛОТНАЯ ВОЛОСТЬ" if _ru() else "THE MARSH DISTRICT", 14, ink)
	region.add_theme_font_override("font", U.font("display"))
	head.add_child(region)
	head.reset_size()
	head.position = Vector2(cx - head.size.x/2, maxf(4, size.y * (0.132 if portrait else 0.214) - head.size.y/2))

func _begin() -> void:
	if M.d.prologue:
		hub()
	else:
		prologue()

func _settings() -> void:
	var v := _column("res://art/bg/prikaz.jpg", 0.6, 460)
	v.add_theme_constant_override("separation",10)
	v.add_child(Panorama.new().setup("sc_workshop",135 if size.y>800 else 86,T.t("settings")))
	v.add_child(U.button(T.t("lang"), func():
		M.d.lang = "en" if M.lang() == "ru" else "ru"
		M.save()
		_settings(), 22))
	var explain := U.button(T.t("explain_on") if M.d.explain else T.t("explain_off"), func():
		M.d.explain = not M.d.explain
		M.save()
		_settings(), 20)
	explain.icon = U.icon("eye")
	explain.add_theme_constant_override("icon_max_width",28)
	explain.self_modulate = Color.WHITE if M.d.explain else Color(0.78,0.78,0.78)
	v.add_child(explain)
	v.add_child(U.button("Пройти обучение заново" if _ru() else "Replay the tutorial", func():
		M.d["tips"] = {}
		M.d.explain = true
		M.save()
		prologue(), 22))
	_volume_panel(v)
	v.add_child(U.seal_button(T.t("back"), hub if _settings_from_hub else title, 22))

## The settings that make sense in the middle of a hunt, over the scene. Nothing underneath is rebuilt.
func _game_settings() -> void:
	_modal(T.t("settings"), func(col):
		_volume_panel(col, true)
		var explain := U.button(T.t("explain_on") if M.d.explain else T.t("explain_off"), func(): pass, 19)
		explain.pressed.connect(func():
			M.d.explain = not M.d.explain
			M.save()
			explain.text = T.t("explain_on") if M.d.explain else T.t("explain_off"))
		col.add_child(explain))

## Three volumes. On the paper sheet each name stands over its slider, in ink and without the dark panel.
func _volume_panel(v: Control, stacked := false) -> void:
	var sound := U.vbox(0 if stacked else 6)
	if stacked:
		v.add_child(sound)
	else:
		var sound_panel := U.shade()
		sound_panel.add_theme_stylebox_override("panel", U.Binding.new("tag","normal",Vector4(23,21,23,21)))
		sound_panel.add_child(sound)
		v.add_child(sound_panel)
		sound.add_child(U.title("Громкость" if _ru() else "Volume",21,U.GOLD))
	for it in [
		["vol_sfx", "Звуки" if _ru() else "Sounds"],
		["vol_amb", "Ветер и тишина" if _ru() else "Wind and silence"],
		["vol_music", "Музыка" if _ru() else "Music"],
	]:
		var row := U.hbox(12)
		var l := U.title(it[1], 20, U.INK if stacked else U.BONE, HORIZONTAL_ALIGNMENT_LEFT)
		l.custom_minimum_size.x = 150
		(sound if stacked else row).add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 1
		sl.step = 0.05
		sl.value = float(M.d.get(it[0], M.defaults()[it[0]]))
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.custom_minimum_size.y = 40 if stacked else 48
		for style in ["slider","grabber_area","grabber_area_highlight"]:
			var rail := StyleBoxFlat.new()
			rail.bg_color = Color("574535", 0.45 if stacked else 1.0) if style == "slider" else (U.RUST if stacked else U.GOLD)
			rail.content_margin_top = 3
			rail.content_margin_bottom = 3
			rail.set_corner_radius_all(3)
			sl.add_theme_stylebox_override(style,rail)
		var key: String = it[0]
		sl.value_changed.connect(func(x):
			M.d[key] = x
			M.save()
			var snd := get_node_or_null("/root/Snd")
			if snd:
				snd.apply_volumes()
				if key != "vol_music":
					snd.play("drip" if key == "vol_amb" else "pick"))
		row.add_child(sl)
		var amount := U.title("%d%%" % roundi(sl.value*100),18,U.RUST if stacked else U.GOLD)
		amount.custom_minimum_size.x = 48
		amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.value_changed.connect(func(x): amount.text = "%d%%" % roundi(x*100))
		row.add_child(amount)
		sound.add_child(row)

# ---------------------------------------------------------------- story sheets

## Illustrated story with a slow camera move, skipped by a tap.
func story(sheets: Array, then: Callable) -> void:
	var queue := sheets.duplicate()
	var step := func(self_ref):
		if queue.is_empty():
			then.call()
			return
		var s: Array = queue.pop_front()
		current = func():
			var rest := queue.duplicate()
			rest.push_front(s)
			story(rest, then)
		U.sfx("page", -6)
		U.ambience("wind")
		_clear()
		var art := "res://art/bg/%s.png" % s[0]
		if not ResourceLoader.exists(art):
			art = "res://art/bg/%s.jpg" % s[0]
		if portrait:
			screen.add_child(U.backdrop(_scene_art("res://art/amber/table.png"),0.32))
		var bd := U.backdrop(_scene_art(art), 0.0)
		screen.add_child(bd)
		# the picture breathes: a very slow push in
		var pic: Control = bd.get_child(0)
		pic.pivot_offset = size / 2
		pic.scale = Vector2(1.0, 1.0)
		pic.create_tween().tween_property(pic, "scale", Vector2(1.06, 1.06), 14.0).set_trans(Tween.TRANS_SINE)
		_atmos(Vector2(0.5, 1.2), 0.08, 0.16)
		var tap := Button.new()
		tap.flat = true
		U.full(tap)
		tap.modulate.a = 0
		tap.pressed.connect(func(): self_ref.call(self_ref))
		screen.add_child(tap)
		# the line, handwritten on a torn sheet at the bottom
		var pan := U.sheet()
		screen.add_child(pan)
		var w := minf(size.x - 24, 760)
		var col := U.vbox(4)
		pan.add_child(col)
		var lab := U.hand(s[2] if not _ru() and s.size() > 2 else s[1], 27 if size.x > 600 else 25, U.INK, HORIZONTAL_ALIGNMENT_CENTER)
		lab.custom_minimum_size.x = w - 72
		col.add_child(lab)
		var nb := U.button(T.t("next"), func(): self_ref.call(self_ref), 18)
		nb.custom_minimum_size = Vector2(160, 46)
		nb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(nb)
		pan.custom_minimum_size = Vector2(w, 0)
		pan.reset_size()
		pan.position = Vector2((size.x - w) / 2, size.y - pan.size.y - 14)
		if portrait:
			# Frame the illustration in the space above the text.
			bd.offset_bottom = -maxf(0,pan.size.y-32)
			pic.pivot_offset = bd.size/2
		pan.modulate.a = 0
		pan.create_tween().tween_property(pan, "modulate:a", 1.0, 0.2)
	step.call(step)

func _sheet(key: String) -> Array:
	return D.story[key]

# ---------------------------------------------------------------- prologue: the warrant

func prologue() -> void:
	U.music("title")
	_tut = {"practice": M.d.prologue}
	var road: Array = D.story.prologue.road
	var opening := ["sc_uezd","Охотник Игнат пропал в Мокром. Приказ послал вас по его следу. До деревни осталась одна верста.","The hunter Ignat vanished in Mokroe. The Prikaz sent you after him. The village is a mile away."]
	story([opening,road[5]],_pro_trail)

func _pro_trail() -> void:
	current = _pro_trail
	var found: bool = _tut.get("found", false)
	var place: Dictionary = D.clues.places.well
	var info := func(v: VBoxContainer):
		var title := U.hbox(9)
		title.add_child(U.print_icon("feather",30))
		title.add_child(U.title(T.nm(place),24,U.RUST))
		v.add_child(title)
		if not found:
			v.add_child(U.label("Староста шепчет, что по ночам у колодца кто-то дышит. Мокро так." if _ru() else "The elder whispers about wet breathing by the well at night.",19,U.INK))
			v.add_child(U.divider(182,false))
			v.add_child(_ink_line("eye","Нажмите печать у колодца." if _ru() else "Tap the seal by the well.",U.TEAL,19))
		else:
			var c: Dictionary = D.clues.clues.f_dr1
			v.add_child(U.label(T.nm(c),19,U.INK))
			v.add_child(U.divider(182,false))
			if not _tut.has("guess"):
				v.add_child(U.hand("Кто оставил следы? За верный ответ получите +1 силы на первый ход." if _ru() else "Whose tracks are these? Guess right for +1 power on turn one.",19,U.RUST))
				var row := U.hbox(6)
				for fam in ["witch","drowned"]:
					var guess := U.button(T.nm(D.families[fam]),func():
						_tut.guess = fam
						_pro_trail(),17,true)
					guess.icon = U.tex(U.family_portrait(fam))
					guess.add_theme_constant_override("icon_max_width",32)
					guess.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					row.add_child(guess)
				v.add_child(row)
			else:
				var correct: bool = _tut.guess == "drowned"
				var reply := ("Верно! В первый ход у вас 4 силы." if _ru() else "Right! Start with 4 power.") if correct else ("Следы ведут из воды. Это утопленник." if _ru() else "The tracks lead out of the water. It’s one of the Drowned.")
				v.add_child(U.hand(reply,19,U.RUST))
				v.add_child(_ink_line("salt","Утопленник боится соли." if _ru() else "The drowned fear salt.",U.TEAL,19))
	var places := {"well": found}
	_map_screen(places, func(pid):
		if pid == "well" and not found:
			_tut.found = true
			if not _tut.get("practice",false):
				M.rule("trail", T.nm(place))
			_pro_trail(), info, U.seal_button(T.t("to_pack"), _pro_pack, 22) if _tut.has("guess") else null, false)

func _pro_pack() -> void:
	current = _pro_pack
	var v := _column("res://art/amber/table.png", 0.50, 960)
	v.add_child(U.title("2/7 · Сборы" if _ru() else "2/7 · Packing", 30))
	v.add_theme_constant_override("separation", 9)
	var bag := ["udar", "udar", "udar", "tesak", "tesak", "uklon", "uklon", "uklon", "krug"]
	var has_salt: bool = _tut.get("salt", false)
	var ready := "В начале хода берёте 5 карт. Удерживайте карту, чтобы прочесть описание. У пруда вода ослабляет защиту." if _ru() else "Draw 5 cards each turn. Hold a card to read it. At the pond, water weakens guard."
	var task := "В сумке 12 мест. Чем больше копий карты, тем чаще она попадает в руку. Возьмите соль против утопленника." if _ru() else "Your bag holds 12 cards. More copies make a card easier to draw. Pack salt against the drowned."
	_sheet_note(v, ready if has_salt else task, 19, true)
	v.add_child(_zone_head("satchel", "%s %d/12" % [T.t("bag"), bag.size() + (3 if has_salt else 0)]))
	var row := GridContainer.new()
	row.columns = (3 if has_salt else 2) if portrait else 5
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Allow for the column margins, scrollbar and protruding wax seals.
	var available := minf(size.x, 960) - 60.0 - 8.0 * (row.columns - 1)
	var width := minf(clampf((size.y - 410)/2.8, 84, 108), floorf(available / row.columns))
	if not portrait:
		width = minf(floorf(available / row.columns), 120.0)
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	var packed_ids := bag + (["sol", "sol", "sol"] if has_salt else [])
	for id in ["udar","tesak","uklon","krug"] + (["sol"] if has_salt else []):
		var packed := CardW.new().setup(id, width)
		packed.show_stack(packed_ids.count(id), id == "sol")
		packed.draggable = false
		packed.picked.connect(_read_card)
		packed.inspected.connect(_read_card)
		row.add_child(packed)
	v.add_child(row)
	if not has_salt:
		var salt_row := U.hbox(14)
		salt_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var c = CardW.new().setup("sol", 98.0)
		c.draggable = false
		c.inspected.connect(_read_card)
		c.picked.connect(func(_c):
			_tut.salt = true
			if not _tut.get("practice",false):
				M.rule("pack", T.card_name("sol"))
			_pro_pack())
		salt_row.add_child(c)
		c.set_state(true,true)
		var hint := U.hand("← Нажмите «Соль». В сумку попадут три копии." if _ru() else "← Tap Salt to pack three copies.", 21, U.GOLD)
		hint.custom_minimum_size.x = 225
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		salt_row.add_child(hint)
		v.add_child(salt_row)
	else:
		v.add_child(U.seal_button(T.t("to_fight"), func(): _pro_fight(bag + ["sol", "sol", "sol"]), 24))

func _pro_fight(bag: Array) -> void:
	var arms := D.make_part("drowned", "arms", {"hp": 12, "max": 12})
	var lungs := D.make_part("drowned", "lungs", {"hp": 10, "max": 10})
	var m := {"body": D.make_body("drowned", "young", {"hp": 34, "max": 34}), "parts": [arms, lungs]}
	if not _tut.get("practice",false):
		M.know_weak("drowned")
	var b := B.new()
	var bonus := int(_tut.get("guess","") == "drowned")
	b.setup({"cls": "", "hp": 30, "monster": m, "bag": bag, "place": "pond", "seed": 11, "draw": ["sol", "udar", "uklon", "sol", "krug"], "time": 0,
		"contract": true, "hunt_fx": {"power_first":bonus}})
	_battle_screen(b, {"place": "pond", "tutorial": true, "practice": _tut.get("practice",false)}, func(res):
		if res == "lose" or b.trophies.is_empty():
			_pro_fight(bag)
			return
		_tut.trophy = b.trophies[0]
		_tut.full = b.full_haul() and res == "win"
		_tut.turns = b.turn
		if _tut.get("practice",false):
			_pro_buyer()
			return
		U.music("title")
		story([D.story.prologue.buyer], _pro_buyer))

func _pro_buyer() -> void:
	U.ambience("wind")
	U.music("buyer")
	current = _pro_buyer
	_buyer_scene(_tut.trophy, _pro_choice.bind(true), _pro_choice.bind(false))

func _pro_choice(sell: bool) -> void:
	U.music("title")
	_tut.sold = sell
	if _tut.get("practice",false) or M.d.prologue:
		_pro_recap()
		return
	# Commit the offer and completion together so a restart cannot award it twice.
	M.d.first_bonus = R.FULL_PAY if _tut.full else 0
	M.d.first_offer = "sold" if sell else "kept"
	if sell:
		M.d.sold.append(_tut.trophy)
		M.d.sold_total += 1
		M.d.ever_sold = true
	else:
		M.d.kept_trophy = _tut.trophy
	M.d.prologue = true
	M.save()
	var reply := T.L(D.story.prologue.buyer_sold if sell else D.story.prologue.buyer_kept)
	story([["sc_buyer",reply,reply]], _pro_report)


## The Buyer on his porch, the trophy on its tag, two answers.
func _buyer_scene(t: Array, sell: Callable, keep: Callable) -> void:
	_clear()
	screen.add_child(U.backdrop(_scene_art("res://art/bg/sc_buyer.jpg"), 0.1))
	_atmos(Vector2(0.5, 1.2), 0.5, 0.5)
	var pname := T.nm(D.part_def(t[0], t[1]))
	var w := minf(size.x - 24, 640)
	var pan := U.sheet()
	var body := U.vbox(8)
	pan.add_child(body)
	var reader := Reader.new()
	body.add_child(reader)
	var col := U.vbox(7)
	col.custom_minimum_size.x = w-68
	reader.scroll.add_child(col)
	col.add_child(U.title("7/7 · " + T.t("buyer"), 27, U.INK))
	col.add_child(U.divider(160,false))
	_fact(col,"",pname,T.nm(D.families[t[0]]),U.TEAL,Leaf.part_art(t[0],t[1])[0])
	if _tut.get("full",false) and not M.d.prologue:
		col.add_child(U.hand(("Оба трофея! Приказ добавит %d монет к первой вылазке." if _ru() else "Both trophies! Start your first run with %d extra silver.") % R.FULL_PAY,18,U.TEAL,HORIZONTAL_ALIGNMENT_CENTER))
	var say := U.hand("Продайте за 20 монет или оставьте, чтобы в деревне превратить трофей в карту." if _ru() else "Sell for 20 coins or keep the trophy to turn it into a card in the village.", 21, U.INK, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(say)
	if _tut.get("practice",false):
		col.add_child(U.hand("Тренировка · Выбор не сохранится" if _ru() else "Practice · Choice will not be saved",18,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
	_fact(col,"brand_own","Ваше клеймо" if _ru() else "Your brand",_sale_warning(),U.RUST)
	var h := U.hbox(12)
	h.add_child(U.seal_button(T.t("sell") + ("  +20 монет" if _ru() else "  +20 coins"), sell, 18, true))
	h.add_child(U.button(T.t("keep"), keep, 20, true))
	body.add_child(h)
	screen.add_child(pan)
	var fit := func():
		reader.custom_minimum_size = Vector2(w-68,minf(size.y-144,col.get_combined_minimum_size().y+4))
		pan.reset_size()
		pan.position = Vector2((size.x-pan.size.x)/2,size.y-pan.size.y-16)
	col.minimum_size_changed.connect(fit)
	pan.minimum_size_changed.connect(fit)
	fit.call()

func _pro_report() -> void:
	story([D.story.prologue.report], _pro_recap)

func _pro_recap() -> void:
	current = _pro_recap
	var v := _column("res://art/bg/prikaz.jpg", 0.62, 630)
	var practice: bool = _tut.get("practice",false)
	v.add_child(Panorama.new().setup("pond",148 if portrait else 110,"Обучение пройдено" if _ru() else "Tutorial complete",("Ходов %d" if _ru() else "Turns %d") % _tut.turns))
	var paper := U.sheet()
	v.add_child(paper)
	var col := U.vbox(10)
	paper.add_child(col)
	_fact(col,"salt","Слабость" if _ru() else "Weakness","Следы выдали утопленника. Соль нанесла 8 урона вместо 5." if _ru() else "The tracks revealed a drowned one. Salt dealt 8 damage instead of 5.",U.TEAL)
	var haul := ("Оба трофея" if _ru() else "Both trophies") if _tut.full else ("Первый трофей" if _ru() else "First trophy")
	_fact(col,"satchel",haul,"Сбейте прочность части до нуля, пока тело живо. Так вы заберёте трофей." if _ru() else "Break a part before the body dies to claim it as a trophy.",U.TEAL)
	var choice := ("Продано за 20 монет" if _ru() else "Sold for 20 coins") if _tut.sold else ("Трофей оставлен" if _ru() else "Trophy kept")
	var result := "Тренировка окончена. Награды и выбор не переносятся в забег." if _ru() else "Practice complete. Rewards and choices do not carry over."
	if not practice:
		if _tut.sold:
			result = ("К первой вылазке получите %d монет." if _ru() else "Start your first run with %d extra coins.") % (20 + M.d.first_bonus)
		else:
			result = "Трофей будет у вас с начала первой вылазки." if _ru() else "You will start your first run with the trophy."
			if _tut.full:
				result += (" За оба трофея ещё %d монет." if _ru() else " Both trophies earn %d extra coins.") % M.d.first_bonus
	_fact(col,"stat_coins" if _tut.sold else "satchel",choice,result,U.RUST)
	if practice:
		v.add_child(U.seal_button("В главное меню" if _ru() else "Title screen",title,21))
	else:
		v.add_child(U.seal_button(T.t("to_hub"),hub,21))


## The mentor's first-visit notes for a screen.
func _tips(key: String) -> void:
	Coach.once(screen,key)

# ---------------------------------------------------------------- the Prikaz hut

func hub() -> void:
	run = null
	_show(_hub)

func _hub() -> void:
	U.music("village")
	_settings_from_hub = true
	_from_contents = false
	_rule_from_title = false
	_rule_menu = false
	var extras := []
	if int(M.d.runs) > 0:
		extras.append(["Скупщик?" if _ru() else "The Buyer?", func():
			story([["prikaz", T.L(D.story.dyak.ask), T.L(D.story.dyak.ask)]], hub)])
	if not M.d.get("wall", []).is_empty() or not M.d.get("endings", []).is_empty():
		extras.append([("Мастерская" if not M.d.get("endings", []).is_empty() else "Стена трофеев") if _ru() else ("The Workshop" if not M.d.get("endings", []).is_empty() else "Trophy Wall"), func(): _show(_wall)])
	_clear()
	U.ambience("wind")
	var bg := U.backdrop(_scene_art("res://art/bg/prikaz.jpg"), 0.03)
	screen.add_child(bg)
	var painting: TextureRect = bg.get_child(0)
	var crop := U.cover_rect(painting.texture.get_size(),Rect2(Vector2.ZERO,size),Vector2(0.50 if portrait else 0.30,0.46))
	painting.set_anchors_preset(Control.PRESET_TOP_LEFT)
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.position = crop.position
	painting.size = crop.size
	U.fade(screen, not portrait)
	_atmos(Vector2(0.79,0.66),0.18,0.09)
	# a new chapter is told once, the first time the hut is entered after it opens
	var ch := M.chapter()
	if ch > int(M.d.get("chapter_seen", 1)) and D.story.chapters.has(str(ch)):
		M.d.chapter_seen = ch
		M.save()
		story(D.story.chapters[str(ch)], hub)
		return
	# the clerk's word, on the warrant pinned at the top
	var lines: Array = D.story.dyak.start
	var line: Array = lines[mini(int(M.d.runs), lines.size() - 1)]
	var w := minf(size.x - 44, 436)
	var cx := maxf(w/2+12,size.x * (0.5 if portrait else 0.265))
	var head := U.vbox(1)
	screen.add_child(head)
	head.custom_minimum_size.x = w
	var chapter := U.title(("ГЛАВА  %s" if _ru() else "CHAPTER  %s") % ["I","II","III","IV"][clampi(ch-1,0,3)], 15, U.GOLD)
	chapter.add_theme_font_override("font", U.font("display"))
	head.add_child(chapter)
	head.add_child(U.title("Приказная изба" if _ru() else "The Prikaz Hut", 39))
	head.add_child(U.divider(252))
	head.position = Vector2(cx-w/2, size.y*0.05)
	var bottom := U.vbox(10)
	screen.add_child(bottom)
	bottom.custom_minimum_size.x = w
	bottom.size.x = w
	# Wrapped text gets its actual height only after the parent has assigned its width.
	var place_menu := func():
		bottom.size.y = bottom.get_combined_minimum_size().y
		bottom.position = Vector2(cx - w / 2, size.y * 0.965 - bottom.size.y)
	bottom.minimum_size_changed.connect(place_menu)
	if int(M.d.runs) > 0:
		var record := U.hand(("Вылазок %d   ·   Побед %d   ·   Поражений %d  ›" if _ru() else "Runs %d   ·   Wins %d   ·   Losses %d  ›") % [M.d.runs,M.d.wins,M.d.deaths],18,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		record.custom_minimum_size.x = w-10
		bottom.add_child(record)
		_info_tap(record,func():
			_modal("Летопись" if _ru() else "Chronicle",func(col):
				col.add_child(U.hand(record.text.trim_suffix("  ›"),22,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
				col.add_child(U.hand(("Продано Скупщику · %d" if _ru() else "Sold to the Buyer · %d") % M.d.sold_total,21,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))))
	var quote := U.hand(T.L(line), 23, U.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	quote.custom_minimum_size.x = w - 24
	quote.size.x = w - 24
	quote.add_theme_color_override("font_outline_color", Color("0b1112"))
	quote.add_theme_constant_override("outline_size", 4)
	bottom.add_child(quote)
	bottom.add_child(U.seal_button(T.t("hunt"), func(): _show(_classes), 25))
	var row := U.hbox(10)
	bottom.add_child(row)
	row.add_child(U.button(T.t("bestiary"), func(): _show(_bestiary), 21, true))
	row.add_child(U.button(T.t("rules"), func(): _show(_rules), 21, true))
	if not extras.is_empty():
		var second := U.hbox(10)
		bottom.add_child(second)
		for item in extras:
			second.add_child(U.button(item[0],item[1],18,true))
	var links := U.hbox(6)
	bottom.add_child(links)
	if int(M.d.runs) > 0 or int(M.d.ink) > 0:
		links.add_child(U.link(("Тетрадь · %d" if _ru() else "Notebook · %d") % int(M.d.ink),_notebook,19))
	links.add_child(U.link(T.t("settings"), func(): _show(_settings), 19))
	place_menu.call()

func _fact(col: Control, glyph: String, title: String, text: String, color := U.TEAL, art: Texture2D = null) -> void:
	var row := U.hbox(10)
	col.add_child(row)
	var image := TextureRect.new()
	image.texture = art if art else U.icon(glyph)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2.ONE*(56 if art else 35)
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if image.texture and U.uses_sheet(image.texture.resource_path):
		image.material = U.part_material()
	row.add_child(image)
	var lines := U.vbox(1)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	var nameplate := U.title(title,19,color,HORIZONTAL_ALIGNMENT_LEFT)
	nameplate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(nameplate)
	if text!="":
		lines.add_child(U.hand(text,18,U.INK))

func _notebook() -> void:
	_modal("Тетрадь Игната" if _ru() else "Ignat’s notebook",func(col):
		col.add_child(Panorama.new().setup("sc_ignat_notes",86))
		var balance := U.hbox(10)
		balance.add_child(_counter("ink",str(int(M.d.ink)),U.TEAL,21))
		var help := U.hand("Действует один урок. Смена бесплатна. В охоте дня уроки недоступны." if _ru() else "One active lesson. Switch for free. Lessons do not apply on daily hunts.",17,U.INK)
		help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		balance.add_child(help)
		col.add_child(balance)
		for id in M.LESSONS:
			var level := M.rank_of(id)
			var active: bool = id == M.d.active_lesson
			col.add_child(U.divider(168,false))
			var label := T.lesson_name(id) + "   " + str(level) + "/3"
			var glyph: String = {"shelter":"stat_guard","remedy":"stat_hp","instinct":"stat_sight"}[id]
			_fact(col,glyph,label,T.lesson_tip(id,maxi(1,level)),U.TEAL if active else U.RUST)
			var actions := U.hbox(6)
			col.add_child(actions)
			if level > 0:
				var switch := U.button(("Выбрано" if _ru() else "Active") if active else ("Выбрать" if _ru() else "Equip"),func():
					if M.equip(id):
						_notebook(),17,true)
				switch.disabled = active
				actions.add_child(switch)
			if level < M.COSTS.size():
				var cost: int = M.COSTS[level]
				var action := ("Изучить" if _ru() else "Learn") if level == 0 else ("Улучшить" if _ru() else "Upgrade")
				var study := U.button(action+" · "+str(cost)+(" чернил" if _ru() else " ink"),func():
					if M.study(id):
						U.sfx("seal")
						if current == _hub:
							_hub()
						_notebook(),17,true)
				study.disabled = int(M.d.ink) < cost
				actions.add_child(study)
		col.add_child(U.hand("Новый или улучшенный урок сразу станет активным." if _ru() else "Learning or upgrading equips the lesson immediately.",17,U.INK_SOFT,HORIZONTAL_ALIGNMENT_CENTER))
		_fact(col,"stat_ink","Как получить чернила" if _ru() else "Earning ink","1 капля за вылазку, даже при поражении. Ещё по капле за четыре охоты, победу над великим зверем и каждую победу со снятым проклятием." if _ru() else "Earn 1 ink per regular run, even on defeat. Earn 1 more for four hunts, for beating the great beast and for each curse broken in a victorious hunt."))

## The Prikaz roster. Locked hunters can be inspected before they are unlocked.
var _years := 0

func _choose_hunter(index: int) -> void:
	_class_index = index
	U.sfx("page")
	_classes()

func _classes() -> void:
	var wide := not portrait and size.x >= 870
	var short_phone := portrait and size.y < 850
	var v := _column("res://art/bg/prikaz.jpg", 0.55, 840 if wide else 750)
	v.add_theme_constant_override("separation",6)
	var header := U.hbox(18) if wide else U.vbox(6)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(header)
	if wide or short_phone:
		v.get_parent().add_theme_constant_override("margin_top",10)
		v.get_parent().add_theme_constant_override("margin_bottom",12)
		header.add_child(U.title(T.t("choose_class"),32))
	else:
		_h1(header, T.t("choose_class"))
	# "Глухие годы": the difficulty, as a row of wax seals
	var ymax := int(M.d.get("years", 0))
	if ymax > 0:
		_years = mini(_years, ymax)
		var difficulty := ("Глухие годы · %d   ›" if _ru() else "Silent years · %d   ›") % _years
		header.add_child(U.button(difficulty,func(): _difficulty(ymax),18))
	var open: Array = M.classes_open()
	var all := D.classes.keys()
	_class_index = clampi(_class_index, 0, all.size() - 1)
	_turn_page = func(step): _choose_hunter(posmod(_class_index + step,all.size()))
	var roster := U.hbox(8)
	roster.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(roster)
	var edge := minf(74, floorf((size.x - 28 - 8 * (all.size()-1)) / all.size()))
	for i in all.size():
		var id: String = all[i]
		var frame := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("62442be0") if i == _class_index else Color("171410d0")
		style.border_color = U.GOLD if i == _class_index else Color("8c714a99")
		style.set_border_width_all(2 if i == _class_index else 1)
		style.set_content_margin_all(4)
		style.set_corner_radius_all(4)
		frame.add_theme_stylebox_override("panel",style)
		roster.add_child(frame)
		var thumb := U.image("res://art/hunters/%s.png" % id,Vector2.ONE * (edge - 8))
		if not id in open and i != _class_index:
			thumb.modulate = Color(0.55,0.52,0.48)
		frame.add_child(thumb)
		_info_tap(frame,_choose_hunter.bind(i))
	v.add_child(_hunter_sheet(all[_class_index],open))
	var footer := U.hbox(10) if wide or short_phone else U.vbox(6)
	v.add_child(footer)
	if int(M.d.runs) > 0:
		var today := Time.get_date_string_from_system()
		var best := int(M.d.get("daily", {}).get(today, 0))
		footer.add_child(U.button(("Охота дня  ·  Рекорд %d" if _ru() else "Daily hunt  ·  Best %d") % best,func():
			_modal("Охота дня" if _ru() else "Daily hunt",func(col):
				col.add_child(Panorama.new().setup("sc_uezd",112,("Рекорд дня · %d" if _ru() else "Daily best · %d") % best,today))
				_fact(col,"stat_sight","Общие условия" if _ru() else "Shared challenge","Сегодня у всех охотников один класс, одни земли и один зверь." if _ru() else "All hunters share the same class, lands and beast today.")
				_fact(col,"stat_ink","Без уроков" if _ru() else "No lessons","Уроки из тетради Игната здесь не действуют." if _ru() else "Ignat’s lessons do not apply here.",U.RUST)
				col.add_child(U.seal_button(T.t("hunt"),_start_daily,19))),18,true))
	footer.add_child(U.button(T.t("back"), hub, 18,true))

func _hunter_sheet(id: String, unlocked: Array) -> PanelContainer:
	var hunter: Dictionary = D.classes[id]
	var paper := U.sheet()
	var body := U.vbox(9)
	paper.add_child(body)
	var layout: BoxContainer = U.vbox(5) if portrait else U.hbox(22)
	body.add_child(layout)
	var profile: BoxContainer = U.hbox(12) if portrait else U.vbox(3)
	profile.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(profile)
	var path := "res://art/hunters/%s.png" % id
	var edge := clampf(size.y * 0.19,130,166) if portrait else clampf(size.y*0.24,144,201)
	if portrait and size.y < 850:
		edge = 118
	var pic := U.image(path,Vector2.ONE * edge)
	profile.add_child(pic)
	_info_tap(pic,_enlarge_portrait.bind(T.nm(hunter),path))
	var identity := U.vbox(3)
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile.add_child(identity)
	identity.add_child(U.title(T.nm(hunter),27 if portrait else 29,U.INK))
	identity.add_child(U.hand(T.L(hunter.style),19,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
	identity.add_child(_counter("hp",str(int(hunter.hp)),U.TEAL,19))
	if portrait:
		layout.add_child(U.divider(216,false))
	var skills := U.vbox(6)
	skills.alignment = BoxContainer.ALIGNMENT_CENTER
	skills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(skills)
	var stats := {"carry":B.CARRY_CAP, "reaction":B.REACTION, "blood":B.BLOOD, "faith":B.FAITH_CAP}
	for skill in hunter.skills:
		var line := U.hbox(12)
		line.add_child(U.print_icon(skill.icon,42))
		var copy := U.vbox(0)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var skill_title := U.title(T.L(skill.name),20,U.RUST,HORIZONTAL_ALIGNMENT_LEFT)
		skill_title.literal = true
		copy.add_child(skill_title)
		copy.add_child(U.label(T.L(skill.text).format(stats),17,U.INK))
		line.add_child(copy)
		skills.add_child(line)
	if M.d.get("dead_class","") == id:
		body.add_child(U.hand("Прежний не вернулся." if _ru() else "The last one did not come back.",19,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
	if id not in unlocked:
		body.add_child(_ink_line("feather",_unlock_text(id),U.TEAL,17))
	else:
		var mastery := M.mastery(id)
		if mastery > 0:
			body.add_child(_ink_line("trophy",("Мастерство · %d" if _ru() else "Mastery · %d") % mastery,U.TEAL,17))
		if M.d.active_lesson != "":
			var learned: String = M.d.active_lesson
			var perk := _ink_line("feather",T.lesson_name(learned)+" · "+T.lesson_tip(learned,M.rank_of(learned)),U.TEAL,17)
			body.add_child(perk)
		body.add_child(U.seal_button(T.t("hunt"),_start_run.bind(id),20))
	return paper

func _ink_line(icon: String, text: String, color := U.INK, font_size := 17) -> HBoxContainer:
	var line := U.hbox(9)
	line.add_child(U.print_icon(icon,24))
	var label := U.label(text,font_size,color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(label)
	return line

func _difficulty(maximum: int) -> void:
	_modal("Глухие годы" if _ru() else "Silent Years",func(col):
		col.add_child(Panorama.new().setup("sc_chapter3",108,("Год %d" if _ru() else "Year %d") % _years))
		var grid := HFlowContainer.new()
		grid.alignment = FlowContainer.ALIGNMENT_CENTER
		col.add_child(grid)
		for y in maximum+1:
			var seal := U.round_seal(str(y),func():
				_years = y
				_show(_classes)
				_difficulty(maximum),54)
			if y != _years:
				seal.modulate = Color(0.64,0.61,0.58)
			grid.add_child(seal)
		if _years==0:
			col.add_child(U.title("Без осложнений" if _ru() else "No modifiers",21,U.TEAL))
		for i in range(1,_years+1):
			var change: String = (YEARS_RU if _ru() else YEARS_EN)[i]
			col.add_child(U.hand("%02d   %s" % [i,change],19,U.RUST if i==_years else U.INK)))

func _unlock_text(c: String) -> String:
	if c == "bind":
		return "Откроется, когда вы вернётесь с тремя непроданными трофеями." if _ru() else "Opens when you come back with three unsold trophies."
	return "Откроется после третьего великого зверя." if _ru() else "Opens after the third great beast."

const YEARS_RU := ["", "−3 здоровья", "оплата заказов ниже", "меньше серебра на старте", "молодых зверей не бывает", "великий зверь крепче", "начинаете раненым", "чаще бывают две чужие части", "порча в арсенале", "знахарка дороже", "звери злее", "меньше места в сумке", "всё сразу"]
const YEARS_EN := ["", "−3 health", "lower pay", "less silver to start", "no young beasts", "a tougher great beast", "you start wounded", "two foreign parts more often", "a hex in your arsenal", "the wise woman charges more", "fiercer beasts", "less room in the satchel", "all of it"]

func _years_text(y: int) -> String:
	var out := []
	for k in range(1, mini(y, 12) + 1):
		out.append((YEARS_RU if _ru() else YEARS_EN)[k])
	return ", ".join(out)

func _start_daily() -> void:
	var today := Time.get_date_string_from_system()
	var sd := absi(today.hash()) % 1000000
	var open: Array = M.classes_open()
	var c: String = open[sd % open.size()]
	run = R.new()
	run.start(c, sd, 0, true)
	_save_run()
	_arrive(_route)

func _start_run(c: String) -> void:
	_order_index = 0
	_clue_index = 0
	run = R.new()
	run.start(c, int(Time.get_unix_time_from_system()) % 100000 + int(M.d.runs) * 7, _years)
	_save_run()
	_arrive(_route)

## The district's arrival sheet.
func _arrive(then: Callable) -> void:
	U.music("village")
	var reg: String = run.region()
	var sh: Array = D.story.regions[reg].arrive if D.story.has("regions") else D.story.arrive.swamp
	story([sh], then)

func _continue_run() -> void:
	run = R.new()
	run.from_dict(M.d.run)
	_route()

## Goes to whatever the run's plan says is next.
func _route() -> void:
	_save_run()
	match run.node():
		"board":
			_show(_guest if run.guest_offer() != "" else _board)
		"hunt":
			if run.order.has("reward"):
				_reward(run.order.reward)
			elif run.order.has("prep"):
				_show(_pack)
			else:
				_show(_trail)
		"village":
			_show(_tale if run.village_tale() != "" else _village)
		"fork":
			_show(_fork)
		"road":
			if run.road_outcome.has("lines"):
				_road_result(run.road_outcome.lines)
			else:
				_show(_road)
		"boss":
			U.music(REGION_MUSIC[run.region()])
			run.boss_order()
			var lair: Array = D.story.lairs.get(run.boss, D.story.lair) if D.story.has("lairs") else D.story.lair
			story([lair], func(): _show(_pack))
		_:
			_run_end()

# ---------------------------------------------------------------- board, trail, packing

const TERMS := {
	"hp":["Здоровье","Health","При нуле охотник погибает. На листе охотника указано базовое здоровье до поправок за мастерство и сложность.","At zero health the hunter dies. The roster shows base health before mastery and difficulty modifiers."],
	"coins":["Серебряные монеты","Silver coins","Платят за охоту и трофеи. Монеты можно потратить в деревне или на переправе.","Earned on hunts and trophy sales. Spend them in the village or on the ferry."],
	"loot":["Трофеи","Trophies","Отсеките часть зверя до его гибели. Трофеи можно продать или превратить в карты.","Sever a part before the beast dies. Sell trophies or turn them into cards."],
	"deck":["Арсенал","Arsenal","Все карты охотника. На охоту берут 12 карт и до двух в запас.","All your cards. Take 12 cards on a hunt and up to two in reserve."],
	"charm":["Обереги","Charms","Действуют автоматически до конца вылазки.","Passive bonuses that last for this run."],
	"ink":["Чернила","Ink","Остаются после вылазки даже при поражении. Тратьте их в тетради Игната на уроки и улучшения.","Keep ink after a run, even on defeat. Spend it on lessons and upgrades in Ignat’s notebook."],
	"power_first":["Сила","Power","Сила на розыгрыш карт в первый ход. Цена карты указана на печати.","Power to play cards on the first turn. Each seal shows the cost."],
	"guard_first":["Защита","Guard","В первый ход поглощает урон от ударов зверя. Неиспользованная защита обычно сгорает.","Absorbs damage from the beast on turn one. Unused guard normally expires."],
	"draw_first":["Карты в руке","Opening hand","Меняет число карт, которые вы получите в начале боя.","Changes how many cards you draw at the start of battle."],
	"reveal_start":["Раскрытие теней","Reveal shadows","В начале боя вы увидите скрытые части зверя и их слабости.","Reveal hidden parts and their weaknesses at the start of battle."],
	"weak_plus":["Удар по слабости","Weakness hit","Прибавка к урону, если материал совпадает со слабостью цели.","Extra damage when the material matches the target’s weakness."],
	"part_plus":["Урон по частям","Part damage","Усиливает удары картами по частям зверя до конца боя.","Boosts card strikes against parts for the rest of the fight."]
}
const TERM_ICONS := {"power_first":"stat_power","guard_first":"stat_guard","draw_first":"stat_deck","reveal_start":"stat_sight","weak_plus":"fire","part_plus":"blow"}

func _hide_term() -> void:
	if is_instance_valid(_term_tip):
		_term_tip.queue_free()
		_term_tip = null

## A temporary note leaves the current page, scroll offset and selection intact.
func show_term(key: String, anchor: Rect2) -> void:
	if is_instance_valid(_term_tip) or not Glossary.INFO.has(key):
		return
	_swiping = false
	_term_tip = ColorRect.new()
	_term_tip.set_meta("definition",key)
	_term_tip.color = Color("0d0a0873")
	_term_tip.z_index = 4000
	U.full(_term_tip)
	add_child(_term_tip)
	_term_tip.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			_hide_term())
	var paper := U.sheet()
	_term_tip.add_child(paper)
	var col := U.vbox(5)
	paper.add_child(col)
	var top := U.hbox(10)
	col.add_child(top)
	top.add_child(U.icon_rect("stat_"+key,36))
	var heading := U.title(Glossary.title(key),25,U.RUST,HORIZONTAL_ALIGNMENT_LEFT)
	heading.literal = true
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	top.add_child(U.title("×",25,U.RUST))
	var body := U.ink(Glossary.INFO[key][2 if _ru() else 3],20)
	body.literal = true
	col.add_child(body)
	for node in [paper,col,top,heading,body]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.custom_minimum_size.x = minf(size.x-24,414)
	var place := func():
		paper.reset_size()
		var y := anchor.position.y-paper.size.y-12
		if y < 10:
			y = anchor.end.y+12
		paper.position = Vector2((size.x-paper.size.x)*0.5,clampf(y,10,size.y-paper.size.y-10)).round()
	paper.minimum_size_changed.connect(place)
	place.call()

func _counter(key: String, value: String, color: Color, fs := 20, custom := Callable()) -> HBoxContainer:
	var g := U.hbox(4)
	g.alignment = BoxContainer.ALIGNMENT_CENTER
	g.custom_minimum_size = Vector2(46,42)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.set_meta("term",key)
	g.accessibility_name = TERMS[key][0 if _ru() else 1]+" "+value
	var glyph: String = TERM_ICONS.get(key,"stat_"+key)
	var symbol := U.icon_rect(glyph,clampi(fs+9,24,34))
	if custom.is_valid():
		var glyphs := {"hp":"heart","coins":"coin","loot":"trophy","deck":"deck","charm":"charm"}
		if glyphs.has(key):
			symbol.texture = U.ornament(glyphs[key])
	g.add_child(symbol)
	var number := U.title(value,fs,color)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	g.add_child(number)
	_info_tap(g,custom if custom.is_valid() else _term_info.bind(key,value,glyph))
	return g

func _term_info(key: String, value: String, glyph: String) -> void:
	var back_to := _modal_redraw
	var term: Array = TERMS[key]
	var info: String = term[2 if _ru() else 3]
	var rows := [Leaf.row(glyph,"",info)]
	if run and key == "coins":
		rows.append(Leaf.row("satchel",("В кошеле · %d" if _ru() else "Purse · %d") % run.gold,("Лечение · %d   Оберег · %d" if _ru() else "Healing · %d   Charm · %d") % [run.heal_price(),run.charm_price()],Leaf.GREEN))
	elif run and key == "hp":
		rows[0] = Leaf.row("stat_hp","",("Сейчас %d из %d. При нуле вылазка закончится. Знахарка лечит до 12 здоровья." if _ru() else "Currently %d of %d. At zero the run ends. The healer restores up to 12 HP.") % [run.hp,run.max_hp])
	_leaf_modal({"title":term[0 if _ru() else 1],"subtitle":value,"art":[U.icon(glyph)],"rows":rows,"kicker":"Памятка" if _ru() else "Field guide"})
	_modal_return = back_to

## Health, money, trophies and the arsenal on a dark strip.
func _top_bar(v: Control) -> void:
	var pan := U.shade()
	var h := U.hbox(4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	pan.add_child(h)
	for it in [["hp", "%d/%d" % [run.hp, run.max_hp], Color("ffb29c")], ["coins", str(run.gold), U.GOLD],
			["loot", str(run.trophies.size()), U.BONE], ["deck", str(run.arsenal.size()), U.BONE], ["charm", str(run.charms.size()), Color("bde6c8")]]:
		var g := _counter(it[0],it[1],it[2],18,_resource_info.bind(it[0],it[1]))
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.custom_minimum_size.y = 44
		h.add_child(g)
	h.add_child(U.gear(_game_settings))
	v.add_child(pan)

## Wait for release so a drag through an icon still scrolls the page.
func _info_tap(item: Control, show_info: Callable) -> void:
	item.mouse_filter = Control.MOUSE_FILTER_PASS
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for child in item.find_children("*","Control",true,false):
		if child is Glossary.Glyph:
			continue
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var press := [Vector2.ZERO, false]
	item.gui_input.connect(func(e):
		if e is InputEventMouseMotion and press[0].distance_to(e.global_position) > 9:
			press[1] = false
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				press[0] = e.global_position
				press[1] = true
			elif press[1] and press[0].distance_to(e.global_position) < 9:
				press[1] = false
				show_info.call())

func _resource_info(key: String, value: String) -> void:
	var item: Array = TERMS[key]
	var glyph := "stat_"+key
	var rows := []
	var page := {"title":item[0 if _ru() else 1],"art":[U.icon(glyph)],"rows":rows,"kicker":"Снаряжение" if _ru() else "Equipment","subtitle":value}
	match key:
		"hp":
			page.merge({"hp":run.hp,"maximum":run.max_hp})
			page.kicker = T.nm(D.classes[run.cls])
			rows.append(Leaf.row("stat_hp","После боя" if _ru() else "After battle","После охоты вернётся часть здоровья. Если здоровье упадёт до нуля, вылазка закончится." if _ru() else "Recover some health after a hunt. At zero health the run ends."))
			var cure := ("Лечение · %d монет" if _ru() else "Healing · %d coins") % run.heal_price()
			var outcome := ("Здоровье  %d → %d" if _ru() else "Health  %d → %d") % [run.hp,mini(run.hp+12,run.max_hp)]
			if run.hp < run.max_hp:
				rows.append(Leaf.row("herbs",cure,outcome,Leaf.GREEN))
		"coins":
			page.kicker = "Кошель" if _ru() else "Purse"
			rows.append(Leaf.row("satchel","Заработок" if _ru() else "Income","Плата за охоту и проданные трофеи." if _ru() else "Payment for hunts and sold trophies."))
			rows.append(Leaf.row("herbs","В деревне" if _ru() else "In the village","Монеты принимают знахарка, лавочница, кабатчик и Скупщик." if _ru() else "Pay for healing, goods, rumours and the Buyer’s craft.",Leaf.GREEN))
		"loot":
			if run.trophies.is_empty():
				page.subtitle = "Сумка пуста" if _ru() else "Empty pouch"
				rows.append(Leaf.row("blow","На охоте" if _ru() else "During a hunt","Отсеките часть до гибели зверя, чтобы забрать трофей." if _ru() else "Sever a part before the beast dies to claim a trophy."))
				rows.append(Leaf.row("stat_coins",T.t("buyer"),"Продайте добычу или сделайте из неё карту." if _ru() else "Sell the trophy or turn it into a card.",Leaf.GREEN))
		"charm":
			if run.charms.is_empty():
				page.subtitle = "Пока нет оберегов" if _ru() else "No charms yet"
				rows.append(Leaf.row("brand_own","На всю вылазку" if _ru() else "For this run",item[2 if _ru() else 3]))
				rows.append(Leaf.row("stat_coins",T.t("shop"),("Цена оберега · %d" if _ru() else "Charm price · %d") % run.charm_price(),Leaf.GREEN))
	if not rows.is_empty():
		_leaf_modal(page)
		return
	var fill := func(col):
		var head := U.hbox(10)
		head.alignment = BoxContainer.ALIGNMENT_CENTER
		head.add_child(U.icon_rect(glyph,44))
		head.add_child(U.title(value,30,U.RUST))
		col.add_child(head)
		col.add_child(U.hand(item[2 if _ru() else 3],21,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		match key:
			"charm":
				for cid in run.charms:
					var charm := _charm_row(cid)
					col.add_child(charm)
					_info_tap(charm,func():
						var cd: Dictionary = D.charms[cid]
						var effect := Leaf.row("eye","Действует постоянно" if _ru() else "Passive effect",cd.get("desc_"+M.lang(),""))
						_leaf_modal({"title":T.nm(cd),"kicker":"Оберег" if _ru() else "Charm","art":[U.icon("stat_charm")],"rows":[effect]})
						_modal_return = _resource_info.bind(key,value))
			"loot":
				for t in run.trophies:
					var item_row := U.hbox(10)
					item_row.add_child(_part_pic(t.fam,t.pid,58))
					var lines := U.vbox(0)
					lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					item_row.add_child(lines)
					lines.add_child(U.ink(T.nm(D.part_def(t.fam,t.pid))+"  ›",21,U.RUST))
					lines.add_child(U.hand(T.nm(D.families[t.fam]),18,U.INK))
					col.add_child(item_row)
					_info_tap(item_row,func():
						_trophy_info(t.fam,t.pid,t.get("relic",""))
						_modal_return = _resource_info.bind(key,value))
			"deck":
				_arsenal_book(col,0)
	_modal(item[0 if _ru() else 1],fill)

func _arsenal_book(col: VBoxContainer, page: int) -> void:
	var groups := {}
	for id in run.arsenal:
		var mat: String = D.card(id).get("mat","")
		if not groups.has(mat):
			groups[mat] = {}
		groups[mat][id] = groups[mat].get(id,0)+1
	if groups.is_empty():
		return
	var keys := groups.keys()
	keys.sort()
	var mat: String = keys[page]
	var nav := U.hbox(6)
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	var browse := func(n: int):
		_modal(T.t("arsenal"),func(v): _arsenal_book(v,posmod(n,keys.size())))
	nav.add_child(U.button("←",browse.bind(page-1),18))
	var name := T.mat(mat).capitalize() if mat != "" else ("Приёмы" if _ru() else "Skills")
	var title_label := U.title("%s   %d/%d" % [name,page+1,keys.size()],19,U.RUST)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nav.add_child(title_label)
	nav.add_child(U.button("→",browse.bind(page+1),18))
	col.add_child(nav)
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	col.add_child(flow)
	for id in groups[mat]:
		var card := CardW.new().setup(id,105)
		card.draggable = false
		card.show_stack(groups[mat][id],false)
		var inspect := func(c):
			_read_card(c)
			_modal_return = browse.bind(page)
		card.picked.connect(inspect)
		card.inspected.connect(inspect)
		flow.add_child(card)

func _material_info(mat: String) -> void:
	var bonus := _weak_bonus()
	var strong := T.material_families(mat,"weak")
	var resist := T.material_families(mat,"foreign")
	var rows := []
	var blocked: bool = mat=="fire" and current==_pack and run and D.places[run.order.place].get("no_fire",0)
	var plus := ("Уязвимость · +%d к урону" if _ru() else "Weakness · +%d damage") % bonus
	rows.append(Leaf.row("blow",plus,strong,Leaf.GREEN))
	if not resist.is_empty():
		rows.append(Leaf.row("blood","Без урона · +1 к свирепости" if _ru() else "No damage · +1 ferocity",resist))
	if mat=="fire":
		rows.append(Leaf.row("fire",("Здесь огонь гаснет" if _ru() else "Fire dampened") if blocked else ("Место охоты" if _ru() else "Hunting ground"),"Вода лишает огонь бонуса за слабость." if _ru() else "Water cancels the fire weakness bonus."))
	var page := {"title":T.mat(mat).capitalize(),"kicker":"Материал" if _ru() else "Material","art":[U.icon(mat)],"rows":rows}
	if run and current==_pack:
		var n := run.bag.filter(func(id): return D.card(id).get("mat","")==mat).size()
		page.subtitle = ("В сумке · %d" if _ru() else "Packed · %d") % n
	_leaf_modal(page)

func _sale_warning() -> String:
	return ("Проданный трофей может вернуться на другом звере с вашим клеймом и +%d прочности. Верните его и получите %d монет." if _ru() else "Sold trophies can return on another beast with your brand and +%d HP. Reclaim one for %d silver.") % [R.BRAND_HP, R.RECLAIM]

func _relic_line(id: String) -> String:
	var d: Dictionary = D.charms[id]
	return T.nm(d) + " · " + d["desc_" + M.lang()]

func _trophy_info(fam: String, pid: String, relic := "") -> void:
	var rows := []
	var page := {"title":T.nm(D.part_def(fam,pid)),"kicker":"Трофей" if _ru() else "Trophy","art":Leaf.part_art(fam,pid),"subtitle":T.nm(D.families[fam]),"rows":rows}
	var item := {"fam":fam,"pid":pid}
	if relic != "":
		item.relic = relic
		rows.append(Leaf.row("brand_own","Редкий трофей" if _ru() else "Rare trophy",_relic_line(relic),Leaf.GREEN))
	if run and run.node()=="village":
		var price := run.trophy_price(item)
		rows.append(Leaf.row("silver",T.t("buyer"),("Продать за %d монет" if _ru() else "Sell for %d coins") % price))
		var raw := "tr_%s_%s" % [fam,pid]
		rows.append(Leaf.row("satchel",T.card_name(raw)+" · "+("бесплатно" if _ru() else "free"),T.card_text(raw),Leaf.GREEN))
		var made := run.workshop_card(fam,pid)
		if made != "":
			var title := T.card_name(made) if run.cls!="bind" else ("Шов" if _ru() else "Stitch")
			title += (" · %d монет" if _ru() else " · %d coins") % run.process_price()
			rows.append(Leaf.row("stat_deck",title,_workshop_text(made),Leaf.GREEN))
	else:
		rows.append(Leaf.row("satchel","Добыча" if _ru() else "Spoils",Coach.txt(D.tutorial.status.trophies)))
	if M.knows_part(fam,pid,"act"):
		var act := T.part_text(D.make_part(fam,pid))
		if not act.is_empty():
			rows.append(Leaf.row("blow","В бою" if _ru() else "In combat",act))
	_leaf_modal(page)

func _bestiary_part(fam: String,pid: String) -> void:
	var p := D.make_part(fam,pid)
	var known := M.knows_part(fam,pid,"act")
	var rows := []
	var text := T.part_text(p).replace("в след. ход","в следующий ход") if known else ("Действие ещё не изучено." if _ru() else "This action is still unknown.")
	if not text.is_empty():
		rows.append(Leaf.row("blow","В ход зверя" if _ru() else "Beast’s turn",text.left(1).to_upper()+text.substr(1)))
	var card := "tr_" + fam + "_" + pid
	rows.append(Leaf.row("satchel","Карта трофея" if _ru() else "Trophy card",T.card_text(card),Leaf.GREEN))
	if M.knows_weak(fam):
		rows.append(Leaf.row(p.weak,"Слабость" if _ru() else "Weakness",T.mat(p.weak).capitalize()+"  +%d" % B.WEAK,Leaf.GREEN))
	else:
		rows.append(Leaf.row("eye","Улики" if _ru() else "Clues",Coach.txt(D.tutorial.inspect.weak_unknown)))
	_leaf_modal({"title":T.nm(D.part_def(fam,pid)),"art":Leaf.part_art(fam,pid),"kicker":T.nm(D.families[fam]),"subtitle":("Базовая прочность · %d" if _ru() else "Base strength · %d") % p.max,"rows":rows,"footer":T.t("bestiary")})

## Each order shows the landscape where the hunt takes place.
func _order_bonuses(o: Dictionary) -> void:
	_modal("Награды за охоту" if _ru() else "Hunt rewards",func(col):
		if o.has("omen"):
			col.add_child(Panorama.new().setup(OMEN_ART[o.omen],114,T.omen_name(o.omen),"",Callable(),o.omen))
			var part: Dictionary = o.monster.parts[o.monster.parts.find_custom(func(p): return p.has("omen"))]
			_fact(col,"",D.part_name(part,M.lang()),"Отсеките до конца 3-го хода и победите." if _ru() else "Sever by the end of turn 3 and win.",U.RUST,Leaf.part_art(part.fam,part.id)[0])
			_fact(col,"stat_flame","Если опоздать" if _ru() else "If too late",T.omen_effect(o.omen),U.RUST)
			if o.has("gift"):
				col.add_child(_charm_row(o.gift))
			col.add_child(U.divider(155,false))
		else:
			col.add_child(Panorama.new().setup("sc_end_take",104))
		_fact(col,"stat_loot","Последний трофей" if _ru() else "Last trophy",T.haul_tip())
		_fact(col,"stat_coins",("Доплата · +%d" if _ru() else "Bonus · +%d") % R.FULL_PAY,"Победите со всеми трофеями." if _ru() else "Win with all trophies.")
		if o.has("prize"):
			col.add_child(U.title("Первый полный сбор за вылазку" if _ru() else "First full haul this run",18,U.RUST))
			col.add_child(_charm_row(o.prize))
		if o.has("relic"):
			col.add_child(U.divider(154,false))
			col.add_child(U.hand("Отнесите отмеченный трофей Скупщику, чтобы получить оберег." if _ru() else "Bring the marked trophy to the Buyer for a charm.",18,U.RUST))
			col.add_child(_charm_row(o.relic)))

func _order_kind(o: Dictionary) -> String:
	if o.has("mode"):
		return T.job_name(o.mode)
	if o.has("rival"):
		return "Легенда" if _ru() else "Legend"
	if o.has("omen"):
		return "Проклятие" if _ru() else "Curse"
	if o.has("relic"):
		return "Редкость" if _ru() else "Rare"
	var name_parts := T.nm(D.places[o.place]).split(" ")
	return name_parts[-1].capitalize()

const RISK_WORDS := [["Тихий заказ","A quiet job"],["Обычный заказ","An ordinary job"],["Опасный заказ","A dangerous job"]]
const RISK_TIPS := [["Меньше частей и плата скромнее.","Fewer parts, smaller pay."],["",""],["Лишняя часть: ещё один трофей и ещё один удар. Плата выше.","An extra part: one more trophy and one more blow. Better pay."]]

func _risk_word(r: int) -> String:
	return RISK_WORDS[clampi(r,0,2)][0 if _ru() else 1]

## One to three small blood marks: how dangerous a job is, readable at a glance on a tab.
func _risk_marks(r: int, color: Color) -> Control:
	var row := U.hbox(1)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.tooltip_text = _risk_word(r)
	for k in 3:
		var drop := U.icon_rect("blood",15)
		if color == U.BONE:
			drop.modulate = Color(1.8,2.4,2.3)
		if k > clampi(r,0,2):
			drop.modulate.a = 0.25
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(drop)
	return row

func _order_tabs(v: Control) -> void:
	_turn_page = func(step: int):
		_order_index = posmod(_order_index + step,run.orders.size())
		U.sfx("page")
		_board()
	# Four full price/risk groups exceed a phone row, even at minimum width.
	var tabs := GridContainer.new()
	tabs.columns = 2 if portrait and run.orders.size() >= 4 else run.orders.size()
	tabs.add_theme_constant_override("h_separation",5)
	tabs.add_theme_constant_override("v_separation",4)
	tabs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(tabs)
	for i in run.orders.size():
		var o: Dictionary = run.orders[i]
		var selected := i == _order_index
		var tab := U.shade()
		tab.add_theme_stylebox_override("panel", U.Binding.new("primary" if selected else "button","normal",Vector4(9,7,9,7)))
		tab.custom_minimum_size.x = minf(184,floorf((size.x-46)/tabs.columns))
		var labels := U.vbox(0)
		tab.add_child(labels)
		var kind := _order_kind(o)
		var same := run.orders.filter(func(other): return _order_kind(other)==kind)
		if same.size()>1 and same.filter(func(other): return int(other.get("risk",1))==int(o.get("risk",1))).size()>1:
			kind += " "+str(i+1)
		var title := U.title(kind,18,U.BONE)
		while title.get_minimum_size().x > tab.custom_minimum_size.x-18 and title.get_theme_font_size("font_size")>13:
			title.add_theme_font_size_override("font_size",title.get_theme_font_size("font_size")-1)
		labels.add_child(title)
		var money := U.hbox(4)
		money.alignment = BoxContainer.ALIGNMENT_CENTER
		money.add_child(U.icon_rect("stat_coins",23))
		money.add_child(U.title(str(int(o.pay)),19,U.GOLD))
		money.add_child(_risk_marks(int(o.get("risk",1)),U.BONE))
		labels.add_child(money)
		tabs.add_child(tab)
		tab.accessibility_name = kind+" · "+str(int(o.pay))+" · "+_risk_word(int(o.get("risk",1)))
		if not selected:
			_info_tap(tab,_turn_page.bind(i-_order_index))

func _board() -> void:
	U.music("village")
	var v := _column("res://art/bg/board.jpg", 0.4, 1100)
	var compact := size.y < 800
	if compact:
		v.get_parent().add_theme_constant_override("margin_top",6)
		v.get_parent().add_theme_constant_override("margin_bottom",6)
	v.add_theme_constant_override("separation",6 if compact else 11)
	_top_bar(v)
	var title := U.hbox(14)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(U.title(T.t("board"),24 if run.pact!="" else 30))
	if run.pact != "":
		title.add_child(U.link(T.pact_name(run.pact)+"  ›",_pact_details,17))
	v.add_child(title)
	var wide := not portrait and size.x>=780
	var choices := range(run.orders.size())
	if run.orders.size() > 1 and (compact or size.x < run.orders.size() * 360):
		_order_index = clampi(_order_index,0,run.orders.size()-1)
		_order_tabs(v)
		choices = [_order_index]
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation",16)
	v.add_child(flow)
	var split := choices.size()==1 and wide
	var nw := minf(size.x-32,850 if split else (402 if portrait else 336))
	for i in choices:
		var o: Dictionary = run.orders[i]
		var pan := U.note()
		pan.custom_minimum_size.x = nw
		var col := U.vbox(3 if compact else 9)
		var left := col
		if split:
			var page := U.hbox(28)
			pan.add_child(page)
			left = U.vbox(7)
			left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			page.add_child(left)
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			# the torn right edge of the sheet eats into the text: keep the column clear of it
			var clear := MarginContainer.new()
			clear.add_theme_constant_override("margin_right",34)
			clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			clear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			clear.add_child(col)
			page.add_child(clear)
		else:
			pan.add_child(col)
		var place: Dictionary = D.places[o.place]
		var vista := Control.new()
		vista.custom_minimum_size = Vector2(nw*0.41,202) if split else Vector2(nw-68,78 if compact else (165 if portrait else 115))
		vista.add_child(U.backdrop("res://art/bg/%s.jpg" % place.art,0.06))
		var caption := U.shade()
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE,Control.PRESET_MODE_MINSIZE)
		caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
		caption.add_child(U.title(T.nm(place),23))
		vista.add_child(caption)
		left.add_child(vista)
		var pay := U.hbox(6)
		pay.alignment = BoxContainer.ALIGNMENT_CENTER
		left.add_child(pay)
		var age_txt: String = {"young": ["Молодой зверь","Young beast"],"grown":["Матёрый зверь","Grown beast"],"old":["Старый зверь","Old beast"]}[o.age][0 if _ru() else 1]
		var age := U.title(age_txt,20,U.INK)
		age.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		age.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pay.add_child(age)
		pay.add_child(_counter("coins","+"+str(int(o.pay)),U.RUST,23))
		var risk := int(o.get("risk",1))
		var risk_row := U.hbox(6)
		risk_row.alignment = BoxContainer.ALIGNMENT_CENTER
		risk_row.add_child(_risk_marks(risk,U.INK))
		risk_row.add_child(U.title(_risk_word(risk),18,U.RED if risk==2 else U.INK))
		left.add_child(risk_row)
		var tip: String = RISK_TIPS[clampi(risk,0,2)][0 if _ru() else 1]
		# On the wide sheet the left column hugs the torn edge: the tip goes under the place rule instead.
		if tip != "" and not split:
			left.add_child(U.hand(tip,18,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		if o.has("rival"):
			var rival: Dictionary = D.rivals[o.rival]
			var notice := U.hbox(9)
			notice.add_child(Laurel.new().setup(U.tex(U.family_portrait(rival.fam)),78,true,Color(rival.tint)))
			var desc := U.vbox(1)
			desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			desc.add_child(U.title(T.nm(rival)+"  ›",20,U.RUST))
			desc.add_child(U.hand(T.L(rival["return"]),17,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
			notice.add_child(desc)
			col.add_child(notice)
			_info_tap(notice,_rival_info.bind(o.rival))
		elif o.has("mode"):
			var job := U.title(T.job_name(o.mode)+(" без поисков  ›" if _ru() else " · no search  ›"),20,U.RUST)
			col.add_child(job)
			_info_tap(job,_job_rules.bind(o.mode))
			var goal := T.job_tip(o.mode)
			if o.mode == "watch":
				goal = "Сберегите огонь 4 хода. Два хода с ранениями — полплаты." if _ru() else "Keep the flame for 4 turns. Two wounded turns cost half pay."
			col.add_child(U.hand(goal,18,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		elif D.clues.clues.has(o.free):
			var clue := T.nm(D.clues.clues[o.free])
			var quotation := U.hand(clue if clue.begins_with("«") or clue.begins_with("\"") else "«"+clue+"»",20,U.INK,HORIZONTAL_ALIGNMENT_CENTER)
			quotation.literal = true
			col.add_child(quotation)
		col.add_child(U.divider(160,false))
		col.add_child(U.label(place.get("rule_"+M.lang(),""),17,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		if tip != "" and split:
			col.add_child(U.hand(tip,18,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		var payout := ("Полный сбор  +%d монет  ›" if _ru() else "Full haul  +%d coins  ›") % R.FULL_PAY
		if o.has("omen"):
			payout = ("Проклятие · " if _ru() else "Curse · ")+T.omen_name(o.omen)+"  ›"
		elif o.has("relic"):
			payout = ("Редкий трофей · " if _ru() else "Rare trophy · ")+T.nm(D.relics[o.relic])+"  ›"
		elif o.has("prize"):
			payout = ("Полный сбор  +%d монет и оберег  ›" if _ru() else "Full haul  +%d coins and a charm  ›") % R.FULL_PAY
		var prize := U.label(payout,18,U.RUST if o.has("omen") else Color("153b36"),HORIZONTAL_ALIGNMENT_CENTER)
		prize.add_theme_font_override("font",U.font("title"))
		prize.custom_minimum_size.y = 44
		prize.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		col.add_child(prize)
		_info_tap(prize,_order_bonuses.bind(o))
		if o.monster.parts.any(func(p): return p.get("brand", "") == "own"):
			col.add_child(U.hand(("Ваше клеймо · вернуть за %d монет" if _ru() else "Your brand · reclaim for %d silver") % R.RECLAIM,18,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
		col.add_child(U.seal_button(T.t("take"), func():
			_order_index = 0
			_clue_index = 0
			_pack_zone = "bag"
			run.take_order(i)
			run.advance()
			_route(), 20))
		flow.add_child(pan)

func _clue_line(cid: String, place_id := "") -> String:
	var c: Dictionary = D.clues.clues.get(cid, {})
	if c.is_empty():
		return "—"
	var kind := T.t(c.kind)
	var s := ""
	if place_id != "":
		s = T.nm(D.clues.places[place_id]) + " (" + kind + "): "
	return s + T.nm(c)

## What a clue may mean, as far as the bestiary knows.
func _clue_meaning(cid: String) -> String:
	var c: Dictionary = D.clues.clues.get(cid, {})
	if c.is_empty() or not M.d.clues.has(cid) and int(M.d.runs) == 0 and run and run.hunts == 0:
		pass
	var out := []
	for pnt in c.get("points", []):
		if pnt.begins_with("fam:"):
			var fam: String = pnt.substr(4)
			var s := T.nm(D.families[fam])
			if M.knows_weak(fam):
				s += " (" + T.t("weak") + " " + T.mat(D.families[fam].weak) + ")"
			if s not in out:
				out.append(s)
		else:
			var fp: PackedStringArray = pnt.split(".")
			if not D.families.has(fp[0]):
				continue
			var s2 := T.nm(D.part_def(fp[0], fp[1]))
			if M.knows_part(fp[0], fp[1]) or int(M.d.runs) > 0:
				s2 += " · " + T.nm(D.families[fp[0]])
			if s2 not in out:
				out.append(s2)
	return (" или " if M.lang() == "ru" else " or ").join(out)

# ---------------------------------------------------------------- the map of the district

## Where each place of the trail is drawn on the district map, in fractions of the picture.
const MAP_AT := {"barn": Vector2(0.14, 0.47), "well": Vector2(0.57, 0.26), "graves": Vector2(0.81, 0.48), "mill": Vector2(0.75, 0.75),
	"bath": Vector2(0.17, 0.74), "witness": Vector2(0.23, 0.16), "edge": Vector2(0.79, 0.23), "church": Vector2(0.44, 0.50),
	"lodge": Vector2(0.54, 0.17), "windfall": Vector2(0.19, 0.32), "ravine": Vector2(0.82, 0.35), "charcoal": Vector2(0.46, 0.52),
	"chapel": Vector2(0.19, 0.66), "watermill": Vector2(0.78, 0.70), "brook": Vector2(0.48, 0.88),
	"house": Vector2(0.52, 0.15), "churchyard": Vector2(0.72, 0.35), "crypt": Vector2(0.87, 0.32), "stable": Vector2(0.19, 0.38),
	"orchard": Vector2(0.44, 0.51), "gazebo": Vector2(0.53, 0.67), "servants": Vector2(0.61, 0.86)}

## The district map the run is in (the prologue uses the marshes).
func _map_art() -> String:
	if run and D.story.has("regions"):
		return "res://art/bg/%s.jpg" % D.story.regions[run.region()].map
	return "res://art/bg/map.jpg"

## The district map with the trail's places pinned on it, and a sheet beside it (or under it) with what is known.
## places: place id -> visited. info(v) fills the sheet. go: the button that leaves, or null.
func _map_screen(places: Dictionary, pick: Callable, info: Callable, go: Control, with_bar := true, locked := false) -> void:
	_clear()
	U.ambience("wind")
	screen.add_child(U.backdrop(_scene_art("res://art/amber/table.png"), 0.55))
	var w := size.x
	var h := size.y
	var area: Rect2
	var side: Rect2
	var map := TextureRect.new()
	map.texture = U.tex(_map_art())
	map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var original := map.texture.get_size()
	if portrait:
		var mh := minf(h * (0.56 if with_bar else 0.58), w / original.aspect())
		if with_bar:
			mh = minf(mh,maxf(h * 0.46,h - 358))
		else:
			# Keep both guesses and the feedback visible above the fixed action.
			mh = minf(mh, maxf(h * 0.30, h - 402))
		area = Rect2(0, 0, w, mh)
		side = Rect2(0, mh - 10, w, h - mh + 10)
	else:
		var pw := clampf(w * 0.36, 338, 455)
		var mw := minf(w - pw, h * original.aspect())
		area = Rect2((w - pw - mw) * 0.5, 0, mw, h)
		side = Rect2(area.end.x, 0, pw, h)
	var sc := minf(area.size.x / original.x, area.size.y / original.y)
	var msz := original * sc
	var mpos := area.get_center() - msz * 0.5
	map.position = mpos
	map.size = msz
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(map)
	if with_bar and run:
		var path := PackedVector2Array()
		for clue in run.order.found:
			for location in run.order.trail:
				if location.visited and location.clue == clue and MAP_AT.has(location.place):
					path.append(MAP_AT[location.place] * msz)
					break
		map.draw.connect(func():
			for i in range(1,path.size()):
				map.draw_dashed_line(path[i-1],path[i],Color("271a14"),4,8)
				map.draw_dashed_line(path[i-1],path[i],Color("f6c373"),2,8))
	# Reserve the full touch area of each seal before placing any labels.
	var occupied: Array[Rect2] = []
	for pid in places:
		var point: Vector2 = mpos + MAP_AT.get(pid, Vector2(0.5, 0.5)) * msz
		occupied.append(Rect2(point - Vector2(22,22), Vector2(44,44)))
	# Without the top bar the gear sits in the corner of the map, and the labels keep clear of it.
	if portrait or not (with_bar and run):
		var gear := U.gear(_game_settings)
		gear.position = area.position + Vector2(6, 6)
		gear.size = Vector2(44, 44)
		var disc := StyleBoxFlat.new()
		disc.bg_color = Color("2a1515e6")
		disc.border_color = Color("cd965d")
		disc.set_border_width_all(1)
		disc.set_corner_radius_all(22)
		disc.set_content_margin_all(10)
		gear.flat = false
		for st in ["normal", "hover", "pressed"]:
			gear.add_theme_stylebox_override(st, disc)
		occupied.append(Rect2(gear.position, gear.size))
		screen.add_child(gear)
	for pid in places:
		var at: Vector2 = mpos + MAP_AT.get(pid, Vector2(0.5, 0.5)) * msz
		var visited: bool = places[pid]
		var seal := U.image("res://art/ui/seal.png", Vector2(26, 26))
		seal.position = at - Vector2(13, 13)
		seal.size = Vector2(26, 26)
		seal.modulate = Color(1.45,1.27,1.09) if not visited else Color(0.45, 0.42, 0.40)
		if not visited and not locked:
			seal.draw.connect(func():
				seal.draw_arc(Vector2(13,13),14,0,TAU,32,Color("f7c477"),1.4,true))
		screen.add_child(seal)
		var b := Button.new()
		b.text = T.nm(D.clues.places[pid])
		if with_bar and run and not visited and not locked and run.visited() > 0:
			b.icon = U.icon("stat_guard" if D.clues.places[pid].kind == "word" else "stat_power")
			b.add_theme_constant_override("icon_max_width", 18)
		b.add_theme_font_override("font", U.font("button"))
		b.add_theme_font_size_override("font_size", 17 if portrait else 19)
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb := U.tag_style(st == "hover")
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_color_override("font_color", U.BONE)
		b.add_theme_color_override("font_hover_color", Color(1, 0.85, 0.6))
		b.add_theme_color_override("font_disabled_color", Color("e1c49c"))
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.disabled = visited or locked
		if visited:
			b.modulate = Color(0.94, 0.91, 0.86)
		var visit := func():
			U.sfx("page", -4)
			pick.call(pid)
		b.pressed.connect(visit)
		# The animated wax seal is also a touch target.
		if not b.disabled:
			var pin := Button.new()
			pin.flat = true
			pin.focus_mode = Control.FOCUS_NONE
			pin.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			pin.position = at - Vector2(22, 22)
			pin.size = Vector2(44, 44)
			pin.pressed.connect(visit)
			screen.add_child(pin)
		screen.add_child(b)
		b.reset_size()
		var best := INF
		var preferred := -1 if at.x < area.get_center().x else 1
		# Above and below are useful for long names near the edges.
		for side_x in [preferred, -preferred, 0, -0.5, 0.5]:
			for dy in [0,-20,20,-44,44,-56,56,-68,68,-84,84]:
				var bp := at - b.size/2 + Vector2(side_x * (b.size.x/2 + 25), dy)
				bp = bp.clamp(area.position + Vector2(4,4),area.end - b.size - Vector2(4,14))
				var bounds := Rect2(bp,b.size).grow(2)
				var penalty := absf(dy) + (0 if side_x == preferred else 12)
				for other in occupied:
					penalty += other.intersection(bounds).get_area()
				if penalty < best:
					b.position = bp
					best = penalty
		occupied.append(b.get_rect().grow(2))
		if not visited and not locked:
			var tw := seal.create_tween().set_loops()
			tw.tween_property(seal, "scale", Vector2(1.18, 1.18), 0.9).set_trans(Tween.TRANS_SINE)
			tw.tween_property(seal, "scale", Vector2(1, 1), 0.9).set_trans(Tween.TRANS_SINE)
			seal.pivot_offset = Vector2(13, 13)
	_atmos(Vector2(0.1, 1.0), 0.7, 0.5)
	# the sheet with what is known
	var sc2 := Reader.new()
	sc2.position = side.position + Vector2(8, 8)
	sc2.size = side.size - Vector2(16, 16)
	screen.add_child(sc2)
	var v := U.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc2.scroll.add_child(v)
	if with_bar and run and not portrait:
		_top_bar(v)
	if not with_bar or not portrait:
		v.add_child(U.title(T.t("trail") if with_bar else ("1/7 · След" if _ru() else "1/7 · Tracks"), 32))
	var pan := U.sheet()
	var paper := U.sheet_style()
	paper.content_margin_left = 25
	paper.content_margin_right = 25
	paper.content_margin_top = 15
	paper.content_margin_bottom = 15
	pan.add_theme_stylebox_override("panel", paper)
	var col := U.vbox(4)
	pan.add_child(col)
	info.call(col)
	v.add_child(pan)
	if go:
		var height := maxf(54, go.get_combined_minimum_size().y)
		sc2.size.y -= height + 10
		go.position = Vector2(sc2.position.x, side.end.y - height - 8)
		go.size = Vector2(sc2.size.x, height)
		screen.add_child(go)

func _effect_icons(col: Control, fx: Dictionary, paper := false) -> void:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation",14)
	for k in ["gold","hp"] + TERM_ICONS.keys():
		var n := int(fx.get(k,0))
		if n != 0:
			var color := (U.RUST if paper else Color("ffaf96")) if n < 0 else (U.TEAL if paper else U.GOLD)
			row.add_child(_counter("coins" if k=="gold" else k,"%+d" % n,color,19))
	if row.get_child_count():
		col.add_child(row)
	else:
		row.free()

func _meet() -> void:
	var ev: Dictionary = D.encounters[run.order.encounter]
	var v := _column("res://art/amber/table.png" if portrait else _map_art(), 0.62, 680)
	v.add_theme_constant_override("separation",10)
	_top_bar(v)
	var site: String = {"bell":"chapel","twins":"sc_night","hound":"forest","thread":"sc_seam","ink":"sc_ledger","mirror":"pond"}[run.order.encounter]
	v.add_child(Panorama.new().setup(site,210 if size.y>800 else 125,T.nm(ev),"Встреча на следе" if _ru() else "On the trail"))
	_sheet_note(v,ev["story_"+M.lang()],22,true)
	v.add_child(U.hand("Боевые эффекты действуют до конца охоты" if _ru() else "Combat effects last for this hunt",18,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	var choose := func(i: int):
		if run.decide(i):
			_save_run()
			_trail()
	for i in ev.choices.size():
		var c: Dictionary = ev.choices[i]
		var btn := U.button(T.nm(c), choose.bind(i), 19)
		btn.disabled = not run.can_decide(i)
		_choice_row(v,btn,c)
	v.add_child(U.button("Пройти мимо" if _ru() else "Walk away", choose.bind(-1),18))

func _hunt_summary(col: VBoxContainer, paper: bool) -> void:
	var entries := []
	if run.order.has("rival"):
		var foe: Dictionary = D.rivals[run.order.rival]
		if paper:
			entries.append(["skull",T.nm(foe)+" · "+T.L(foe.trait)])
		else:
			col.add_child(U.link(T.nm(foe)+"  ›",_rival_info.bind(run.order.rival),19))
	if run.order.has("omen"):
		if paper:
			var marked: Dictionary = run.order.monster.parts[run.order.monster.parts.find_custom(func(p): return p.has("omen"))]
			col.add_child(U.divider(178,false))
			var warning := ("Проклятие · %s  ›" if _ru() else "Curse · %s  ›") % T.omen_name(run.order.omen)
			col.add_child(U.button(warning,func():
				_order_bonuses(run.order)
				_modal_return = _search_details,17,true))
			var goal := ("До конца 3-го хода отсеките часть «%s»." if _ru() else "Sever %s by the end of turn 3.") % D.part_name(marked,M.lang())
			col.add_child(U.hand(goal,18,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
			var effect := T.omen_effect(run.order.omen)
			col.add_child(U.hand(("Если опоздать, " if _ru() else "If too late, ")+effect.left(1).to_lower()+effect.substr(1),18,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
		else:
			var target: Dictionary = run.order.monster.parts[run.order.monster.parts.find_custom(func(p): return p.has("omen"))]
			var goal := ("До конца 3-го хода · %s  ›" if _ru() else "By turn 3 · %s  ›") % D.part_name(target,M.lang())
			var warning := U.link(goal,_order_bonuses.bind(run.order),18)
			warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(warning)
	_effect_icons(col,run.hunt_fx(),paper)
	for p in run.order.monster.parts:
		if p.has("mutation") and run.visited() > 0:
			entries.append(["eye","%s · %s. %s" % [D.part_name(p,M.lang()),T.mutation_name(p.mutation),T.mutation_tip(p.mutation)]])
		if p.has("relic"):
			entries.append(["trophy",("Редкий трофей · %s — %s" if _ru() else "Rare trophy · %s — %s") % [D.part_name(p,M.lang()),T.nm(D.relics[p.relic])]])
		if p.get("brand","") == "own":
			entries.append(["trophy",("Ваше клеймо · %s · +%d монет за возврат" if _ru() else "Your brand · %s · +%d silver to reclaim") % [D.part_name(p,M.lang()),R.RECLAIM]])
	if entries.is_empty():
		return
	if paper:
		col.add_child(U.divider(170,false))
	for item in entries:
		if paper:
			col.add_child(_ink_line(item[0],item[1],U.TEAL,16))
		else:
			col.add_child(U.hand(item[1],18,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))

func _search_status(col: VBoxContainer, visited: int, limit: int) -> void:
	var header := U.hbox(5)
	var phase: String = T.t("time")[run.time_of_day()]
	var time := U.title(phase.left(1).to_upper()+phase.substr(1),22,U.INK,HORIZONTAL_ALIGNMENT_LEFT)
	time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(time)
	header.add_child(U.title(("Осмотры  %d / %d" if _ru() else "Searches  %d / %d") % [visited,limit],18,U.INK_SOFT))
	col.add_child(header)
	var next := "Осмотры закончились. Пора собрать сумку." if _ru() else "Search complete. Pack your satchel."
	if visited < limit:
		match visited:
			0: next = "Выберите место. Первый осмотр безопасен." if _ru() else "Choose a place. The first search is safe."
			1: next = "Ещё осмотр — зверь ударит на 1 сильнее." if _ru() else "Search again for +1 to the beast’s blows."
			2: next = "Дальше у зверя +2 к ударам и +10% здоровья. Зато ночной след ведёт к самому зверю." if _ru() else "Next search gives the beast +2 damage and +10% HP, but a track found at night leads to the beast itself."
			_: next = "Ещё один безопасный осмотр." if _ru() else "One more safe search."
	col.add_child(U.label(next,17,U.RUST if visited in [1,2] else U.TEAL))

const SITE_ART := {
	"barn":"village","well":"sc_swamp","graves":"pogost","mill":"sc_lair_miller",
	"bath":"sc_swamp","witness":"sc_night","edge":"forest","church":"chapel",
	"lodge":"village_forest","windfall":"burelom","ravine":"ovrag","charcoal":"sc_chapter2",
	"chapel":"chapel","watermill":"pond","brook":"gat","house":"sc_chapter3",
	"churchyard":"pogost","stable":"village_manor","orchard":"forest","gazebo":"sc_chapter3",
	"servants":"hall","crypt":"chapel"
}

func _evidence(col: Control, cid: String, scene := "", place := "") -> void:
	var clue: Dictionary = D.clues.clues.get(cid,{})
	if clue.is_empty():
		return
	var word: bool = clue.kind=="word"
	var source := ("Показание" if _ru() else "Testimony") if word else ("След" if _ru() else "Track")
	var common := ""
	var families := []
	for point in clue.points:
		if point.begins_with("fam:"):
			break
		var part: PackedStringArray = point.split(".")
		if not M.knows_part(part[0],part[1]) and int(M.d.runs)==0:
			break
		var part_name := T.nm(D.part_def(part[0],part[1]))
		if not families.is_empty() and common!=part_name:
			break
		common = part_name
		families.append(part[0])
	var shared: bool = families.size()==2 and families.size()==clue.points.size()
	if scene!="":
		var lead := ("Зацепка · %s" if _ru() else "Lead · %s") % common if shared else place
		var tag := source+" · "+place if shared else source
		col.add_child(Panorama.new().setup("sc_testimony" if word else scene,119,lead,tag))
	else:
		col.add_child(U.title(source,18,U.RUST,HORIZONTAL_ALIGNMENT_LEFT))
	var statement := U.ink(T.nm(clue),22,U.INK)
	statement.literal = true
	col.add_child(statement)
	if word and scene=="":
		col.add_child(U.hand("Свидетель может лгать." if _ru() else "Witnesses may lie.",19,U.RUST))
	if clue.points.is_empty():
		return
	col.add_child(U.divider(154,false))
	if shared:
		var prompt := ("Кто мог оставить след?" if _ru() else "Possible suspects") if scene!="" else common
		col.add_child(U.title(prompt,22,U.RUST))
		var pair := U.hbox(10)
		col.add_child(pair)
		for family in families:
			var group := U.vbox(0)
			group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pair.add_child(group)
			var art := U.image(U.family_portrait(family),Vector2(94,103 if scene!="" else 68))
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			group.add_child(art)
			group.add_child(U.title(T.nm(D.families[family]),23,U.TEAL))
		return
	col.add_child(U.title("Возможные версии" if _ru() else "Possible leads",19,U.RUST))
	for point in clue.points:
		if point.begins_with("fam:"):
			var fam: String = point.substr(4)
			var hint := "Слабость неизвестна" if _ru() else "Weakness unknown"
			if M.knows_weak(fam):
				hint = ("Слабость · " if _ru() else "Weakness · ") + T.mat(D.families[fam].weak)
			_fact(col,"",T.nm(D.families[fam]),hint,U.TEAL,U.tex(U.family_portrait(fam)))
		else:
			var parts: PackedStringArray = point.split(".")
			var known := M.knows_part(parts[0],parts[1]) or int(M.d.runs)>0
			var hint := T.nm(D.families[parts[0]]) if known else ("Семейство неизвестно" if _ru() else "Family unknown")
			var part_name := T.nm(D.part_def(parts[0],parts[1]))
			_fact(col,"",hint if known else part_name,part_name if known else hint,U.TEAL,Leaf.part_art(parts[0],parts[1])[0])

func _trail_notes() -> void:
	var found: Array = run.order.found
	var cid: String = found[found.size()-1-_clue_index]
	var place := "Из заказа" if _ru() else "From the contract"
	var scene: String = D.places[run.order.place].art
	if _clue_index < found.size()-1:
		for location in run.order.trail:
			if location.visited and location.clue==cid and D.clues.places.has(location.place):
				place = T.nm(D.clues.places[location.place])
				scene = SITE_ART.get(location.place,scene)
				break
	_modal("Разбор улики" if _ru() else "Clue details",func(col):
		col.add_theme_constant_override("separation",9)
		_evidence(col,cid,scene,place)
		col.add_child(U.divider(170,false))
		var word: bool = D.clues.clues[cid].kind=="word"
		var more: bool = run.visited()<3+run.charm_fx("clue_extra")
		var next := "Сопоставьте эту улику с другими, прежде чем выбрать семейство." if _ru() else "Compare your clues before choosing a family."
		if more:
			next = "Осмотрите ещё одно место на карте." if _ru() else "Search another site on the map."
		if word:
			next = ("Свидетель может лгать. " if _ru() else "The witness may be lying. ")+next
		col.add_child(U.ink(next,19,U.RUST))
		col.add_child(U.button("Осмотры и бонусы  ›" if _ru() else "Searches and bonuses  ›",_search_details,18,true)))

func _search_details() -> void:
	_modal("Осмотры и бонусы" if _ru() else "Searches and bonuses",func(col):
		var visits := run.visited()
		var limit := 3+run.charm_fx("clue_extra")
		if visits<limit:
			var risk := "Зверь не станет сильнее." if _ru() else "The beast will not grow stronger."
			if visits==1:
				risk = "Ночью зверь бьёт на 1 сильнее." if _ru() else "At night the beast hits 1 harder."
			elif visits==2:
				risk = "Глухой ночью у зверя +2 к ударам и +10% здоровья." if _ru() else "Deep night gives +2 damage and +10% body HP."
			_fact(col,"stat_sight",("Следующий осмотр · %d из %d" if _ru() else "Next search · %d of %d") % [visits+1,limit],risk,U.RUST)
			col.add_child(U.hand("Со 2-го осмотра · бонус на первый ход" if _ru() else "From search 2 · first-turn bonus",18,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
			var bonuses := U.hbox(14)
			bonuses.alignment = BoxContainer.ALIGNMENT_CENTER
			for bonus in [["След" if _ru() else "Track","power_first",R.SEARCH_POWER],["Показание" if _ru() else "Testimony","guard_first",R.SEARCH_GUARD]]:
				var title := U.hand(bonus[0],17,U.INK,HORIZONTAL_ALIGNMENT_LEFT,false)
				title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				bonuses.add_child(title)
				bonuses.add_child(_counter(bonus[1],"+%d" % bonus[2],U.TEAL,17))
			col.add_child(bonuses)
		else:
			col.add_child(U.title("Все места осмотрены" if _ru() else "No searches left",19,U.RUST))
		if not run.hunt_fx().is_empty():
			col.add_child(U.title("Уже получено" if _ru() else "Active bonuses",19,U.TEAL))
		_hunt_summary(col,true))
	_modal_return = _trail_notes
	_modal_redraw = _search_details

func _trail_clue(col: VBoxContainer) -> void:
	var found: Array = run.order.found
	if found.is_empty():
		return
	_clue_index = clampi(_clue_index,0,found.size()-1)
	var cid: String = found[found.size()-1-_clue_index]
	col.add_child(U.divider(170,false))
	var header := U.hbox(7)
	var heading := "Улика из заказа" if _ru() else "Contract clue"
	if _clue_index < found.size() - 1:
		for location in run.order.trail:
			if location.visited and location.clue == cid and D.clues.places.has(location.place):
				heading = ("Улика · " if _ru() else "Clue · ") + T.nm(D.clues.places[location.place])
				break
	var title := U.title(heading,19,U.RUST,HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if found.size() > 1:
		header.add_child(_pager(_clue_index,found.size(),func(n):
			_clue_index = n
			_trail(),true))
	col.add_child(header)
	var statement := U.label(_clue_line(cid),22,U.INK)
	statement.literal = true
	col.add_child(statement)

func _prediction_button() -> Button:
	var guess: String = run.order.get("prediction","")
	var label := "Чей след?" if _ru() else "Whose tracks?"
	if guess != "":
		label = T.nm(D.families[guess]) + "  ›"
	return U.button(label,_predict,17,true)

func _family_button(fam: String, pick: Callable, selected := false) -> Button:
	var btn := U.button(T.nm(D.families[fam]),pick,17,true)
	btn.disabled = selected
	btn.icon = U.tex(U.family_portrait(fam))
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width",64)
	btn.add_theme_constant_override("h_separation",0)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	btn.custom_minimum_size = Vector2(0,104)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal","pressed","hover","disabled"]:
		btn.add_theme_stylebox_override(state,U.Binding.new("primary" if selected else "button",state,Vector4(6,7,6,9)))
	btn.add_theme_color_override("font_disabled_color",U.GOLD)
	btn.add_theme_color_override("icon_disabled_color",Color.WHITE)
	return btn

func _predict() -> void:
	_modal("Чей след?" if _ru() else "Whose tracks?",func(col):
		col.add_theme_constant_override("separation",6)
		col.add_child(U.hand("Угадайте семейство зверя. До боя можно передумать." if _ru() else "Guess the beast’s family. You can change your mind until combat.",19,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		_fact(col,"stat_power","Верно" if _ru() else "Correct","+1 сила и раскрытие тени в первый ход." if _ru() else "+1 power and one shadow revealed on turn one.")
		_fact(col,"stat_deck","Ошибка" if _ru() else "Wrong","−1 карта в первой руке." if _ru() else "Draw one fewer opening card.",U.RUST)
		var actions := U.hbox(5)
		col.add_child(actions)
		actions.add_child(U.button(("Сверить улики · %d" if _ru() else "Review clues · %d") % run.order.found.size(),func():
			_clue_book(run.order.found)
			_modal_return = _predict,16,true))
		var pick := func(fam: String):
			if run.predict(fam):
				_save_run()
				_dismiss_modal()
				current.call()
		var grid := GridContainer.new()
		var families := run.families_open()
		grid.columns = 2 if families.size()<=4 else (5 if size.x>=660 else 3)
		grid.add_theme_constant_override("h_separation",7)
		grid.add_theme_constant_override("v_separation",6)
		var selected: String = run.order.get("prediction","")
		for fam in families:
			var tile := _family_button(fam,pick.bind(fam),fam==selected)
			if grid.columns>2:
				tile.custom_minimum_size.y = 94 if size.y>800 else 82
				tile.add_theme_constant_override("icon_max_width",55 if size.y>800 else 43)
				tile.add_theme_font_size_override("font_size",16)
			grid.add_child(tile)
		col.add_child(grid)
		if selected!="":
			actions.add_child(U.button("Отозвать догадку" if _ru() else "Withdraw guess",pick.bind(""),16,true))
		col.add_child(U.hand("У зверя могут быть части других семейств." if _ru() else "The beast can have parts from other families.",17,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		_fact(col,"stat_coins",("Разоблачение · +%d" if _ru() else "Expose a lie · +%d") % R.EXPOSE_PAY,"Если свидетель солгал, угадайте семейство и победите." if _ru() else "If a witness lied, guess correctly and win."))

func _trail() -> void:
	U.music(REGION_MUSIC[run.region()])
	if run.order.has("mode"):
		_prepare_job()
		return
	if run.encounter_pending():
		_meet()
		return
	M.rule("trail", T.nm(D.places[run.order.place]))
	var tv: int = run.visited()
	var limit: int = 3 + run.charm_fx("clue_extra")
	var places := {}
	var index := {}
	for i in run.order.trail.size():
		var t: Dictionary = run.order.trail[i]
		if t.place != "":
			places[t.place] = t.visited
			index[t.place] = i
	var info := func(col: VBoxContainer):
		col.add_theme_constant_override("separation",7)
		_search_status(col,tv,limit)
		_trail_clue(col)
		if run.order.has("omen"):
			var warning := U.label(T.omen_name(run.order.omen)+(" · до конца 3-го хода  ›" if _ru() else " · by turn 3  ›"),17,U.RUST)
			col.add_child(warning)
			_info_tap(warning,_order_bonuses.bind(run.order))
		elif run.order.has("rival"):
			var nameplate := U.title(T.nm(D.rivals[run.order.rival])+"  ›",19,U.RUST)
			col.add_child(nameplate)
			_info_tap(nameplate,_rival_info.bind(run.order.rival))
		var actions := U.hbox(6)
		col.add_child(actions)
		actions.add_child(U.button("Разбор улики" if _ru() else "Clue details",_trail_notes,17,true))
		if tv > 0:
			actions.add_child(_prediction_button())
	_map_screen(places, func(pid):
		_clue_index = 0
		run.visit(index[pid])
		_save_run()
		_trail(), info, U.seal_button(T.t("to_pack"), func(): _show(_pack), 22), true, tv >= limit)

func _job_rules(mode: String) -> void:
	_leaf_modal({"title":T.job_name(mode),"art":[U.icon("stat_flame" if mode=="watch" else "stat_sight")],"rows":[Leaf.row("eye","",T.job_tip(mode))]})

func _prepare_job() -> void:
	var o := run.order
	var place: Dictionary = D.places[o.place]
	var v := _column("res://art/bg/%s.jpg" % place.art,0.64,610)
	v.add_theme_constant_override("separation",10)
	_top_bar(v)
	v.add_child(Panorama.new().setup(place.art,195 if size.y>800 else 119,T.nm(place),T.job_name(o.mode)))
	var paper := U.sheet()
	var col := U.vbox(7)
	v.add_child(paper)
	paper.add_child(col)
	if o.mode=="watch":
		_fact(col,"stat_flame","Сохраните огонь" if _ru() else "Protect the flame","Продержитесь 4 хода или убейте зверя. Удары растут на 2 за ход." if _ru() else "Survive 4 turns or kill the beast. Hits grow by 2 per turn.")
		_fact(col,"stat_hp","Полплаты" if _ru() else "Half pay","Огонь погаснет, если вы получите урон в двух ответах зверя." if _ru() else "Two damaging enemy turns extinguish the flame.",U.RUST)
	else:
		_fact(col,"stat_sight","Успейте за 4 хода" if _ru() else "Four turns",T.job_tip(o.mode))
	col.add_child(U.divider(148,false))
	col.add_child(U.hand(_clue_line(o.free),19,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(_counter("coins","+%d" % int(o.pay),U.TEAL))
	v.add_child(U.title("Первый ход" if _ru() else "Opening turn",22,U.GOLD))
	var pick := func(style: String):
		if run.prepare(style):
			_save_run()
			_show(_pack)
	for style in ["rush","scout"]:
		var title := ("Рывок" if _ru() else "Rush") if style=="rush" else ("Высмотреть зверя" if _ru() else "Scout")
		var fx := {"power_first":1,"draw_first":1} if style=="rush" else {"guard_first":8,"reveal_start":2}
		_choice_row(v,U.button(title,pick.bind(style),19,true),fx)

func _choice_row(v: Control, button: Button, fx: Dictionary) -> void:
	var row := U.hbox(8)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	for k in ["gold","hp"] + TERM_ICONS.keys():
		var n := int(fx.get(k,0))
		if n!=0:
			row.add_child(_counter("coins" if k=="gold" else k,"%+d" % n,Color("ffaf96") if n<0 else U.GOLD,17))
	v.add_child(row)

func _zone_head(icon: String, text: String) -> Control:
	var h := U.hbox(10)
	h.add_child(U.image("res://art/ui/%s.png" % icon if icon in ["satchel", "bag", "candle", "seal"] else "res://art/icons/%s.png" % icon, Vector2(44, 44)))
	var t := U.title(text, 26, U.BONE, HORIZONTAL_ALIGNMENT_LEFT)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	return h

func _weak_bonus() -> int:
	if not run:
		return B.WEAK
	var extra := int(run.hunt_fx().get("weak_plus",0)) if run.node() == "hunt" and run.order.has("trail") else 0
	return B.WEAK + run.charm_fx("weak_plus") + extra + (run.rank_level if run.lesson == "instinct" else 0)

func _read_card(card: CardW, belt := false) -> void:
	var back_to := _modal_redraw
	var page := Leaf.card_page(card,_weak_bonus(),{
		"belt":belt,
		"no_fire":D.places[run.order.place].get("no_fire",0) if run and current==_pack else 0,
		"poison_plus":run.charm_fx("poison_plus") if run else 0,
		"trap_plus":run.charm_fx("trap_plus") if run else 0})
	if run and not belt:
		page.kicker += ("   ·   В арсенале %d" if _ru() else "   ·   Owned %d") % run.arsenal.count(card.id)
	_leaf_modal(page)
	if current == _village:
		_modal_return = back_to

## Which card to put back for `id`: cards of the same kind first, each with what the swap would change.
## A tap opens the comparison; the swap happens only from there.
func _swap_card(id: String) -> void:
	_modal(("Заменить на «%s»" if _ru() else "Swap in %s") % T.card_name(id),func(col):
		col.add_child(U.hand("Под каждой картой — что изменится после замены. Нажмите, чтобы сравнить." if _ru() else "Below each card: what the swap would change. Tap to compare.",18,U.INK_SOFT,HORIZONTAL_ALIGNMENT_CENTER))
		var kind := _card_kind(id)
		for zone in ["bag","reserve"]:
			var pile: Array = run.bag if zone=="bag" else run.reserve
			col.add_child(U.title(T.t(zone),21,U.RUST))
			var cards := HFlowContainer.new()
			cards.alignment = FlowContainer.ALIGNMENT_CENTER
			cards.add_theme_constant_override("h_separation",8)
			col.add_child(cards)
			var seen := []
			for old in pile:
				if old == id or old in seen:
					continue
				seen.append(old)
			seen.sort_custom(func(a, b): return int(_card_kind(a) == kind) > int(_card_kind(b) == kind))
			for old in seen:
				var cell := U.vbox(2)
				cell.custom_minimum_size.x = 96
				var choice := CardW.new().setup(old,82)
				choice.draggable = false
				choice.picked.connect(func(_card): _compare_cards(id, old, zone))
				choice.inspected.connect(func(c):
					_read_card(c)
					_modal_return = _swap_card.bind(id))
				cell.add_child(choice)
				var delta := U.hand(_swap_delta(id, old), 15, U.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
				delta.custom_minimum_size.x = 96
				cell.add_child(delta)
				cards.add_child(cell))

## Packing kinds for the filter: traps, attacks, guards, and everything else.
func _card_kind(id: String) -> String:
	var d := D.card(id)
	if d.has("trap") or d.has("trap_all"):
		return "trap"
	if Effects.damage(d) > 0 or d.has("prayer"):
		return "attack"
	if d.has("block") or d.has("natisk_block"):
		return "guard"
	return "skill"

func _card_mat(id: String) -> String:
	var m := Effects.material_for(D.card(id), {})
	return m if m != "" else "none"

func _pack_filter_ok(id: String, clue_mats: Array) -> bool:
	if _pack_kind != "" and _card_kind(id) != _pack_kind:
		return false
	match _pack_mat:
		"":
			return true
		"clues":
			return _card_mat(id) in clue_mats
	return _card_mat(id) == _pack_mat

func _pack_filters_wanted(ids: Array) -> bool:
	var distinct := {}
	for id in ids:
		distinct[id] = true
	return distinct.size() >= 5 or _pack_kind != "" or _pack_mat != ""

## Filters above the cards: a wooden strip of kinds (one lit at a time) and a row of round material seals,
## led by «by the clues». Shown once a zone holds five kinds of cards, and always while a filter is on.
func _pack_filters(v: Control, ids: Array, clue_mats: Array, shown: int) -> void:
	if not _pack_filters_wanted(ids):
		return
	var kinds := []
	var mats := []
	for id in ids:
		if not _card_kind(id) in kinds:
			kinds.append(_card_kind(id))
		if not _card_mat(id) in mats:
			mats.append(_card_mat(id))
	var redraw := func():
		var scroll: ScrollContainer = screen.get_meta("pack_scroll")
		_pack(scroll.scroll_vertical)
	var bar := HFlowContainer.new()
	bar.alignment = FlowContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 6)
	v.add_child(bar)
	# kinds: one strip, segments share its wood
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", U.Binding.new("tag", "normal", Vector4(6, 4, 6, 4)))
	var segs := U.hbox(2)
	strip.add_child(segs)
	bar.add_child(strip)
	var names := {"": ["Все","All"], "attack":["Удары","Attacks"],"guard":["Защита","Guard"],"trap":["Капканы","Traps"],"skill":["Приёмы","Skills"]}
	for k in ["", "attack", "guard", "trap", "skill"]:
		if k != "" and not (k in kinds or k == _pack_kind):
			continue
		var on: bool = _pack_kind == k
		var seg := Button.new()
		seg.text = names[k][0 if _ru() else 1]
		seg.focus_mode = Control.FOCUS_NONE
		seg.custom_minimum_size = Vector2(0, 36)
		seg.add_theme_font_override("font", U.font("button"))
		seg.add_theme_font_size_override("font_size", 16)
		for state in ["normal", "hover", "pressed", "focus"]:
			seg.add_theme_stylebox_override(state, _chip_box(on, state == "hover", 9.0))
		seg.add_theme_color_override("font_color", U.BONE if on else U.DIM)
		seg.add_theme_color_override("font_hover_color", U.BONE)
		seg.add_theme_color_override("font_pressed_color", U.BONE)
		seg.pressed.connect(func():
			_pack_kind = "" if (_pack_kind == k or k == "") else k
			redraw.call())
		segs.add_child(seg)
	# materials: round seals, «by the clues» first
	var seals := U.hbox(4)
	seals.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(seals)
	var options := []
	if not clue_mats.is_empty():
		options.append("clues")
	for m in D.MATS:
		if m in mats or m == _pack_mat:
			options.append(m)
	for m in options:
		var on: bool = _pack_mat == m
		var seal := Button.new()
		seal.focus_mode = Control.FOCUS_NONE
		seal.tooltip_text = ("По уликам" if _ru() else "By the clues") if m == "clues" else T.mat(m).capitalize()
		if m == "clues":
			seal.text = "★ " + ("улики" if _ru() else "clues")
			seal.add_theme_font_override("font", U.font("button"))
			seal.add_theme_font_size_override("font_size", 15)
			seal.custom_minimum_size = Vector2(0, 38)
		else:
			seal.icon = U.icon(m)
			seal.expand_icon = true
			seal.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			seal.custom_minimum_size = Vector2(38, 38)
			seal.add_theme_constant_override("icon_max_width", 22)
		for state in ["normal", "hover", "pressed", "focus"]:
			seal.add_theme_stylebox_override(state, _chip_box(on, state == "hover", 20.0, true))
		seal.add_theme_color_override("font_color", U.GOLD if on else U.DIM)
		seal.add_theme_color_override("font_hover_color", U.BONE)
		seal.pressed.connect(func():
			_pack_mat = "" if _pack_mat == m else m
			redraw.call())
		seals.add_child(seal)

## A filter's face: lit is a rust lacquer with a gold rim, unlit a faint dark inlay; seals are round.
func _chip_box(on: bool, hover: bool, radius: float, ring := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(radius))
	box.content_margin_left = 11 if not ring else 8
	box.content_margin_right = box.content_margin_left
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	box.anti_aliasing = true
	if on:
		box.bg_color = Color(U.RED, 0.92)
		box.border_color = U.GOLD
		box.set_border_width_all(2)
	else:
		box.bg_color = Color(0.1, 0.06, 0.04, 0.55 if hover else 0.38)
		if ring:
			box.border_color = Color(U.GOLD, 0.45 if hover else 0.25)
			box.set_border_width_all(1)
	return box

## The hint line becomes the filter's count and a way out while a filter is on.
func _pack_filter_note(v: Control, shown: int, total: int) -> void:
	var note := ("Показано %d из %d  ·  ✕ сбросить фильтр" if _ru() else "Showing %d of %d  ·  ✕ clear filter") % [shown, total]
	var clear := U.link(note, func():
		_pack_kind = ""
		_pack_mat = ""
		var scroll: ScrollContainer = screen.get_meta("pack_scroll")
		_pack(scroll.scroll_vertical), 17)
	clear.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(clear)

## The numbers a swap can change, by name: what the card deals, guards, draws and costs.
func _card_stats(id: String) -> Dictionary:
	var d := D.card(id)
	var s := {}
	var hits := int(d.get("hits", 1))
	var dmg := Effects.damage(d) * hits
	if dmg > 0:
		s.dmg = dmg
	if d.has("trap"):
		s.trap = int(d.trap.get("dmg", 0))
	if d.has("trap_all"):
		s.trap = int(d.trap_all)
	if d.has("block"):
		s.block = int(d.block)
	if d.has("draw"):
		s.draw = int(d.draw)
	if d.has("poison"):
		s.poison = int(d.poison)
	if d.has("mark"):
		s.mark = int(d.mark)
	s.cost = int(d.get("cost", 0))
	return s

const STAT_NAMES := {"dmg":["Урон","Damage"],"trap":["Капкан","Trap"],"block":["Защита","Guard"],"draw":["Добор","Draw"],
	"poison":["Яд","Poison"],"mark":["Метка","Mark"],"cost":["Цена","Cost"]}

## A short line for the swap grid: what changes if `old` goes back and `id` comes in (the cost reads the other way).
func _swap_delta(id: String, old: String) -> String:
	var a := _card_stats(old)
	var b := _card_stats(id)
	var parts := PackedStringArray()
	for k in STAT_NAMES:
		var diff := int(b.get(k, 0)) - int(a.get(k, 0))
		if diff != 0:
			parts.append("%s %+d" % [STAT_NAMES[k][0 if _ru() else 1].to_lower(), diff])
	if _card_mat(id) != _card_mat(old) and _card_mat(id) != "none":
		parts.append(T.mat(_card_mat(id)))
	if parts.is_empty():
		return "≈"
	return ", ".join(parts.slice(0, 3))

## Side by side: the card going back and the card coming in, every number with its change, then the swap.
func _compare_cards(id: String, old: String, zone: String) -> void:
	var clue_mats := []
	for key in run.known_keys():
		var fam: String = key.trim_prefix("fam:").get_slice(".", 0)
		if D.families.has(fam) and D.families[fam].weak != "" and not D.families[fam].weak in clue_mats:
			clue_mats.append(D.families[fam].weak)
	_modal("Сравнение" if _ru() else "Compare", func(col):
		var pair := U.hbox(16)
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(pair)
		for side in [[old, "Убрать" if _ru() else "Out", U.RUST], [id, "Взять" if _ru() else "In", U.TEAL]]:
			var cell := U.vbox(3)
			cell.add_child(U.title(side[1], 19, side[2]))
			var card := CardW.new().setup(side[0], 118)
			card.draggable = false
			card.inspected.connect(func(c):
				_read_card(c)
				_modal_return = _compare_cards.bind(id, old, zone))
			cell.add_child(card)
			pair.add_child(cell)
		col.add_child(U.divider(160, false))
		var a := _card_stats(old)
		var b := _card_stats(id)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 18)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(grid)
		var rows := [["Тип" if _ru() else "Kind", _kind_name(old), _kind_name(id), ""],
			["Материал" if _ru() else "Material", _mat_name(old, clue_mats), _mat_name(id, clue_mats), ""]]
		for k in STAT_NAMES:
			if not (a.has(k) or b.has(k)):
				continue
			var diff := int(b.get(k, 0)) - int(a.get(k, 0))
			rows.append([STAT_NAMES[k][0 if _ru() else 1], str(a.get(k, "–")), str(b.get(k, "–")), "" if diff == 0 else "%+d" % diff, k == "cost"])
		for r in rows:
			grid.add_child(U.hand(r[0], 18, U.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, false))
			grid.add_child(U.hand(r[1], 18, U.INK, HORIZONTAL_ALIGNMENT_CENTER, false))
			grid.add_child(U.hand(r[2], 18, U.INK, HORIZONTAL_ALIGNMENT_CENTER, false))
			var better: bool = r[3].begins_with("+") != (r.size() > 4 and r[4])
			grid.add_child(U.hand(r[3], 18, U.TEAL if better else U.RUST, HORIZONTAL_ALIGNMENT_CENTER, false))
		for side in [[old, "Убрать" if _ru() else "Out"], [id, "Взять" if _ru() else "In"]]:
			var text := T.card_text(side[0])
			if text != "":
				col.add_child(U.hand(side[1] + " · " + text, 17, U.INK_SOFT))
		var buttons := U.hbox(10)
		buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(buttons)
		buttons.add_child(U.button("Назад" if _ru() else "Back", _swap_card.bind(id), 18))
		buttons.add_child(U.button("Заменить" if _ru() else "Swap", func():
			var pile: Array = run.bag if zone == "bag" else run.reserve
			if old in pile:
				pile[pile.find(old)] = id
			_pack_zone = zone
			_save_run()
			_pack(), 18, true)))

func _kind_name(id: String) -> String:
	var names := {"attack":["Удар","Attack"],"guard":["Защита","Guard"],"trap":["Капкан","Trap"],"skill":["Приём","Skill"]}
	return names[_card_kind(id)][0 if _ru() else 1]

func _mat_name(id: String, clue_mats: Array) -> String:
	var m := _card_mat(id)
	if m == "none":
		return "–"
	return T.mat(m) + (" ★" if m in clue_mats else "")

func _clue_book(clues: Array) -> void:
	_modal("Улики" if _ru() else "Clues",func(col):
		col.add_child(Panorama.new().setup("sc_ignat_notes",86))
		for i in clues.size():
			if i>0:
				col.add_child(U.divider(238,false))
			_evidence(col,clues[i]))

## Packing: what the clues say on a nailed note; then the satchel, the reserve on the belt, and the arsenal.
## Tapping a card moves it along: arsenal → satchel → reserve → arsenal.
func _chain_guide() -> void:
	_modal("Сочетания карт" if _ru() else "Card combos",func(col):
		col.add_child(Panorama.new().setup("sc_ignat_notes",90,"Каждый приём раз за бой" if _ru() else "Once per fight"))
		# In a run: only the combos its charms grant. Read from the rules (no combo charm): all three, as reference.
		var owned: Array = run.combos() if run else []
		if owned.is_empty():
			owned = ["storm","reap","rally"]
		var all_items := {"storm":["stat_power",T.L(["Гроза","Storm"]),T.storm_tip()],"reap":["stat_loot",T.L(["Жатва","Reaping"]),T.reap_tip()],"rally":["stat_hp",T.rule_name("rally"),T.rule_text("rally")]}
		for key in owned:
			var item: Array = all_items[key]
			col.add_child(U.divider(160,false))
			var split: int = item[2].rfind(". ")
			_fact(col,item[0],item[1],item[2].left(split+1) if split>=0 else item[2],U.RUST)
			if split>=0:
				col.add_child(U.hand(item[2].substr(split+2),18,U.TEAL)))

## The one decision of a simple packing: which material to lean on. The rest of the satchel follows from it.
## Clue-backed materials carry a gold note; the choice is still the hunter's, right or wrong.
func _focus_choice(v: VBoxContainer, materials: Array) -> void:
	v.add_child(U.divider(180))
	v.add_child(U.title("На что сделать упор?" if _ru() else "What will you rely on?",25,U.GOLD))
	v.add_child(U.hand("Выберите материал. Сумка соберётся вокруг него." if _ru() else "Pick a material. The satchel is packed around it.",18,U.BONE,HORIZONTAL_ALIGNMENT_CENTER))
	var options := []
	for id in run.arsenal:
		var card := D.card(id)
		var mat: String = card.get("mat","")
		if card.has("dmg") and mat != "" and not options.any(func(o): return o[0] == mat):
			options.append([mat,id])
	# Weigh each material by how many found signs point to a family that fears it: the strongest is the lead, the rest only maybe.
	var weight := {}
	for key in run.known_keys():
		var fam: String = key.trim_prefix("fam:").get_slice(".", 0)
		if D.families.has(fam) and D.families[fam].weak != "":
			weight[D.families[fam].weak] = int(weight.get(D.families[fam].weak,0)) + 1
	var top := 0
	for m in weight:
		top = maxi(top,int(weight[m]))
	options.sort_custom(func(a,b): return int(weight.get(a[0],0)) > int(weight.get(b[0],0)))
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation",12)
	v.add_child(row)
	var cw := 112 if portrait else 120
	for o in options:
		var mat: String = o[0]
		var cell := U.vbox(2)
		var card := CardW.new().setup(o[1],cw)
		card.draggable = false
		card.inspected.connect(_read_card)
		card.picked.connect(func(_c): _pick_focus(mat))
		cell.add_child(card)
		var lead: bool = mat in materials and int(weight.get(mat,0)) == top
		var words: String = (("по уликам" if _ru() else "clues say") if lead else ("возможно" if _ru() else "maybe")) if mat in materials else T.mat(mat)
		var tag := U.hand(words,16,U.GOLD if lead else (U.BONE if mat in materials else U.DIM),HORIZONTAL_ALIGNMENT_CENTER)
		cell.add_child(tag)
		row.add_child(cell)
	v.add_child(U.link("Довериться уликам  ›" if _ru() else "Trust the clues  ›",func():
		run.order.focus = "clues"
		_autopack()
		_save_run()
		_pack(),17))

func _pick_focus(mat: String) -> void:
	U.sfx("card")
	run.order.focus = mat
	var pk := Bot.pack(run.arsenal,{"body":{"weak":mat,"foreign":""},"parts":[{"weak":mat},{"weak":mat}]})
	run.bag = pk.bag
	run.reserve = pk.reserve
	_save_run()
	_pack()

func _starter_pack(v: VBoxContainer, materials: Array) -> void:
	if run.order.get("focus","clues") != "clues":
		materials = [run.order.focus]
	v.add_child(U.divider(180))
	v.add_child(U.title("Сумка готова · 12 карт" if _ru() else "Satchel ready · 12 cards",25,U.GOLD))
	# Show a few useful cards without implying that they are the opening draw.
	var picks := []
	for key in ["match","guard","other"]:
		for id in run.bag:
			var card := D.card(id)
			if id in picks or (key == "match" and card.get("mat","") not in materials) or (key == "guard" and not card.has("block")):
				continue
			picks.append(id)
			break
	var row := U.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in picks:
		var card := CardW.new().setup(id,105 if size.y >= 750 else 86)
		card.draggable = false
		card.inspected.connect(_read_card)
		card.picked.connect(_read_card)
		row.add_child(card)
	v.add_child(row)
	var focus: String = run.order.get("focus","clues")
	var note := ("Сумка собрана по уликам." if _ru() else "Packed from your clues.") if focus == "clues" else (("Упор на %s." if _ru() else "Leaning on %s.") % T.mat(focus))
	v.add_child(U.hand(note+(" Нажмите на образец, чтобы узнать его действие." if _ru() else " Tap a sample to see what it does."),19,U.BONE,HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(U.link("Выбрать другой упор  ›" if _ru() else "Choose another focus  ›",func():
		run.order.erase("focus")
		_pack(),17))
	v.add_child(U.seal_button(T.t("to_fight"),_fight,22))
	v.add_child(U.button("Изменить состав" if _ru() else "Edit satchel",func():
		run.order.manual_pack = true
		_pack(),18))
	if run and not run.combos().is_empty():
		v.add_child(U.link("Сочетания карт  ›" if _ru() else "Card combos  ›",_chain_guide,17))

func _pack(scroll_y := 0, expanded := false) -> void:
	U.music(REGION_MUSIC[run.region()])
	var simple: bool = run.first_run and M.d.explain and not run.order.get("manual_pack",false) and not run.order.has("boss")
	if simple and int(run.order.get("packed",-1)) != run.visited():
		_autopack()
		var focus: String = run.order.get("focus","clues")
		if focus != "clues":
			var pk := Bot.pack(run.arsenal,{"body":{"weak":focus,"foreign":""},"parts":[{"weak":focus},{"weak":focus}]})
			run.bag = pk.bag
			run.reserve = pk.reserve
		run.order.packed = run.visited()
		_save_run()
	if run.bag.is_empty() or run.bag.any(func(id): return not id in run.arsenal):
		_autopack()
	var v := _column("res://art/amber/table.png", 0.56, 990)
	v.add_theme_constant_override("separation", 4)
	v.get_parent().add_theme_constant_override("margin_bottom",8)
	v.get_parent().add_theme_constant_override("margin_top",8)
	M.rule("pack", T.t("bag"))
	# what is known about the beast
	var place: Dictionary = D.places[run.order.place]
	var when: String = T.nm(D.bosses[run.boss]) if run.order.has("boss") else T.t("time")[run.time_of_day()]
	var heading := U.hbox(5)
	var header := U.shade()
	header.add_theme_stylebox_override("panel",U.Binding.new("tag","normal",Vector4(12,5,12,5)))
	header.add_child(heading)
	v.add_child(header)
	var location := U.vbox(0)
	location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(location)
	var site := U.title(T.nm(place),20,U.BONE,HORIZONTAL_ALIGNMENT_LEFT)
	site.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	location.add_child(site)
	if run.order.has("mode"):
		var mode: String = run.order.mode
		var rules := U.link(T.job_name(mode)+(" · 4 хода  ›" if _ru() else " · 4 turns  ›"),_job_rules.bind(mode),17)
		rules.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rules.custom_minimum_size.y = 32
		location.add_child(rules)
	else:
		location.add_child(U.hand(when.capitalize(),17,U.GOLD))
	var rule_row := U.hbox(4)
	var place_rule := U.hand(place.get("rule_" + M.lang(), ""), 18, U.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	place_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule_row.add_child(place_rule)
	# A full touch target that does not make the line taller: the bag must fit without scrolling.
	var corner := Control.new()
	corner.custom_minimum_size.x = 44
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gear := U.gear(_game_settings)
	corner.add_child(gear)
	gear.set_anchors_preset(Control.PRESET_CENTER)
	gear.offset_left = -22
	gear.offset_top = -22
	gear.offset_right = 22
	gear.offset_bottom = 22
	rule_row.add_child(corner)
	v.add_child(rule_row)
	_hunt_summary(v,false)
	if run.order.has("boss"):
		var rule_text: String = D.bosses[run.boss].get("rule_" + M.lang(),"")
		var summary := rule_text.get_slice(".",0)
		if run.boss == "miller":
			summary = "Разбейте жернов, чтобы замедлить воду" if _ru() else "Break the millstone to slow the flood"
			if run.first_run:
				v.add_child(U.hand("Игнат отметил соль и жернов. Ракушки прикрывают жернов." if _ru() else "Ignat marked salt and the millstone. The shell crust shields the stone.",18,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
		var rule_btn := U.link(summary.left(43)+"  ›",func():
			_leaf_modal({"title":when,"kicker":T.nm(place),"art":[U.tex(U.family_portrait(D.bosses[run.boss].body))],"rows":[Leaf.row("eye","Повадки" if _ru() else "Habits",rule_text)]}),16)
		v.add_child(rule_btn)
	var clues: Array = []
	for c in run.order.found + run.rumors:
		if c != "" and not c in clues:
			clues.append(c)
	if clues.is_empty():
		v.add_child(U.hand(T.t("no_clue"), 18, U.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	if not clues.is_empty():
		var clue_link := U.link(("Улики · %d  ›" if _ru() else "Clues · %d  ›") % clues.size(),_clue_book.bind(clues),18)
		clue_link.custom_minimum_size = Vector2(102,40)
		clue_link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		heading.add_child(clue_link)
	if run.visited() > 0:
		var guess := _prediction_button()
		guess.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		guess.add_theme_font_size_override("font_size",16)
		guess.custom_minimum_size.x = 135
		heading.add_child(guess)
	# sort the arsenal into the three places
	var counts := {}
	for id in run.bag:
		counts[id] = counts.get(id, 0) + 1
	var rcounts := {}
	for id in run.reserve:
		rcounts[id] = rcounts.get(id, 0) + 1
	var used := {}
	var zones := {"bag": [], "reserve": [], "arsenal": []}
	for id in run.arsenal:
		used[id] = used.get(id, 0) + 1
		var where := "arsenal"
		if used[id] <= counts.get(id, 0):
			where = "bag"
		elif used[id] <= counts.get(id, 0) + rcounts.get(id, 0):
			where = "reserve"
		zones[where].append(id)
	var materials := []
	for key in run.known_keys():
		var fam: String = key.trim_prefix("fam:").get_slice(".", 0)
		if D.families.has(fam):
			var mat: String = D.families[fam].weak
			if not mat.is_empty() and not mat in materials:
				materials.append(mat)
	if not materials.is_empty():
		var advice := U.hbox(6)
		advice.alignment = BoxContainer.ALIGNMENT_CENTER
		var matches := run.bag.filter(func(id): return D.card(id).get("mat","") in materials).size()
		var match_count := ("По уликам · %d/%d" if _ru() else "Matches · %d/%d") % [matches,run.bag.size()]
		advice.add_child(U.row_label(match_count, 17, U.BONE))
		for mat in materials:
			var material := U.hbox(3)
			material.custom_minimum_size = Vector2(40,40)
			material.alignment = BoxContainer.ALIGNMENT_CENTER
			material.add_child(U.icon_rect(mat,26))
			if materials.size() <= (2 if portrait else 4):
				var name := U.row_label(T.mat(mat),17,U.GOLD)
				name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				material.add_child(name)
			advice.add_child(material)
			_info_tap(material,_material_info.bind(mat))
		v.add_child(advice)
	var book := U.link(("Бестиарий · слабости  ›" if _ru() else "Bestiary · weaknesses  ›"),_pack_bestiary,18,true)
	book.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(book)
	if simple and run.bag.size() == R.BAG:
		if not run.order.has("focus"):
			_focus_choice(v,materials)
		else:
			_starter_pack(v,materials)
		return
	var tabs := U.hbox(3)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	var keys := ["bag", "reserve", "arsenal"]
	var switch_zone := func(key: String):
		_pack_zone = key
		_pack()
	_turn_page = func(step: int): switch_zone.call(keys[posmod(keys.find(_pack_zone) + step, keys.size())])
	for key in keys:
		var count := str(zones[key].size())
		if key != "arsenal":
			count += "/12" if key == "bag" else "/2"
		var tab := U.button("%s %s" % [T.t(key), count], switch_zone.bind(key), 16, true)
		tab.custom_minimum_size.y = 44
		if key == _pack_zone:
			tab.add_theme_color_override("font_color", U.GOLD)
			tab.add_theme_stylebox_override("normal",U.Binding.new("primary","normal",Vector4(14,6,14,6)))
		tabs.add_child(tab)
	v.add_child(tabs)
	var dest := "arsenal" if _pack_zone == "reserve" or (_pack_zone == "bag" and run.reserve.size() >= R.RESERVE) else "reserve"
	var full := false
	if _pack_zone == "arsenal":
		dest = "bag" if run.bag.size() < R.BAG else "reserve"
		full = run.bag.size() >= R.BAG and run.reserve.size() >= R.RESERVE
	var hint := ("Нажмите → %s   ·   Удержите для справки" if _ru() else "Tap → %s   ·   Hold to read") % T.t(dest)
	if full:
		hint = "Нажмите для замены · Удержите для справки" if _ru() else "Tap to swap · Hold to read"
	if _pack_zone == "reserve":
		hint = "На случай плохой руки  ·  Нажать → арсенал" if _ru() else "For a bad draw  ·  Tap → arsenal"
		if place.get("no_reserve",0):
			hint = "На гати запас недоступен  ·  Нажать → арсенал" if _ru() else "No reserve here  ·  Tap → arsenal"
	if zones[_pack_zone].is_empty():
		hint = "Здесь пока нет карт." if _ru() else "No cards here yet."
	var shown: Array = zones[_pack_zone].filter(func(id): return _pack_filter_ok(id, materials))
	# A filter on takes the hint's line for its count; on a short screen the filters take it anyway.
	if _pack_kind != "" or _pack_mat != "":
		_pack_filter_note(v, shown.size(), zones[_pack_zone].size())
	elif not (_pack_filters_wanted(zones[_pack_zone]) and size.y < 760):
		v.add_child(U.hand(hint, 18, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_pack_filters(v, zones[_pack_zone], materials, shown.size())
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	var stacks := {}
	for id in shown:
		stacks[id] = stacks.get(id, 0) + 1
	var cols := (3 if stacks.size() <= 6 and size.y > 770 else 4) if portrait else 6
	if not portrait and stacks.size() <= 10 and size.x >= 970:
		cols = maxi(cols,stacks.size())
	var rows := maxi(1, ceili(float(stacks.size()) / cols))
	var cw := minf(119, floorf((minf(size.x, 990) - 72) / cols))
	var available := size.y - (418 if run.order.has("boss") else 363)
	cw = minf(cw, maxf(78, floorf(available / minf(3, rows) / 1.4)))
	for id in stacks:
		var c = CardW.new().setup(id, cw)
		c.show_stack(stacks[id], D.card(id).get("mat", "") in materials)
		c.draggable = false
		c.inspected.connect(_read_card)
		if full:
			c.picked.connect(func(_c): _swap_card(id))
		else:
			c.picked.connect(func(_c): _cycle(id, _pack_zone))
		flow.add_child(c)
	v.add_child(flow)
	var links := U.hbox(6)
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	if run and not run.combos().is_empty():
		links.add_child(U.link("Сочетания карт  ›" if _ru() else "Card combos  ›",_chain_guide,17))
	if run.pact != "":
		links.add_child(U.link(T.pact_name(run.pact)+"  ›",_pact_details,17))
	v.add_child(links)
	# fixed at the bottom: pack by the clues, and the seal that sends you into the fight
	var bar := U.hbox(6)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	var scroll := v.get_parent().get_parent() as ScrollContainer
	scroll.get_parent().offset_bottom = -80
	screen.set_meta("pack_scroll", scroll)
	if expanded and not clues.is_empty():
		_clue_book.call_deferred(clues)
	if scroll_y > 0:
		_restore_pack_scroll.call_deferred(scroll,scroll_y)
	var footer := U.shade()
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -80
	screen.add_child(footer)
	footer.add_child(bar)
	if _pack_zone != "bag":
		var satchel := U.button(T.t("bag"),switch_zone.bind("bag"),16)
		satchel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_child(satchel)
	var auto := U.button("Собрать по уликам" if _ru() else "Pack by clues", func():
		_pack_zone = "bag"
		_autopack()
		_pack(), 17)
	auto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(auto)
	var go := U.seal_button(T.t("to_fight"),_fight,19,portrait)
	if not portrait:
		go.custom_minimum_size.x = 220
		auto.custom_minimum_size.x = 220
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go.disabled = run.bag.size() != R.BAG
	if go.disabled:
		go.text = ("Сумка %d/%d" if _ru() else "Bag %d/%d") % [run.bag.size(), R.BAG]
		go.add_theme_font_size_override("font_size",16)
	bar.add_child(go)

## The bestiary while packing: your guess first, then the families the clues point to, then the rest of the district;
## below them the parts already seen on this beast. Each shows what it fears and what it shrugs off.
## A weakness shows once the bestiary holds it or a found clue points there.
func _pack_bestiary() -> void:
	var keys := run.known_keys()
	var pointed := func(fam: String) -> bool:
		return keys.has("fam:" + fam) or keys.keys().any(func(k): return k.begins_with(fam + "."))
	var revealed := func(fam: String) -> bool:
		return M.knows_weak(fam) or pointed.call(fam)
	var packed := func(mat: String) -> int:
		return run.bag.filter(func(id): return D.card(id).get("mat","") == mat).size()
	var width := minf(size.x - 20, 640) - 68
	# Material chips wrap onto new lines on a narrow phone instead of widening the sheet.
	var material_line := func(fam: String, size_px: int) -> Control:
		var f: Dictionary = D.families[fam]
		var line := HFlowContainer.new()
		line.add_theme_constant_override("h_separation",12)
		line.add_theme_constant_override("v_separation",0)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not revealed.call(fam):
			line.add_child(U.hand(("Слабость неизвестна" if _ru() else "Weakness unknown"),size_px,U.INK_SOFT,HORIZONTAL_ALIGNMENT_LEFT,false))
			return line
		var weak := U.hbox(3)
		weak.add_child(U.icon_rect(f.weak,26))
		weak.add_child(U.hand("%s +%d · %s %d" % [T.mat(f.weak).capitalize(),_weak_bonus(),"в сумке" if _ru() else "packed",packed.call(f.weak)],size_px,U.TEAL,HORIZONTAL_ALIGNMENT_LEFT,false))
		_info_tap(weak,func():
			_material_info(f.weak)
			_modal_return = _pack_bestiary)
		line.add_child(weak)
		if f.get("foreign","") != "":
			var bad := U.hbox(3)
			bad.add_child(U.icon_rect(f.foreign,22))
			var harmless = U.hand(("%s – без урона" if _ru() else "%s – no damage") % T.mat(f.foreign).capitalize(),size_px,U.RUST,HORIZONTAL_ALIGNMENT_LEFT,false)
			harmless.literal = true
			bad.add_child(harmless)
			_info_tap(bad,func():
				_material_info(f.foreign)
				_modal_return = _pack_bestiary)
			line.add_child(bad)
		return line
	var entry_text := func(entry: HBoxContainer, picture: Control) -> VBoxContainer:
		picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		entry.add_child(picture)
		var text := U.vbox(2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.custom_minimum_size.x = width - picture.custom_minimum_size.x - 12
		entry.add_child(text)
		return text
	var heading := func(col: Control, words: String) -> void:
		var h := U.title(words,20,U.RUST,HORIZONTAL_ALIGNMENT_LEFT)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(h)
	_modal("Бестиарий" if _ru() else "Bestiary",func(col):
		var intro := U.hand("Слабость даёт +%d к урону. Чужой материал не ранит и злит зверя." % _weak_bonus() if _ru() else "A weakness adds %d damage. A foreign material does no harm and enrages the beast." % _weak_bonus(),17,U.INK,HORIZONTAL_ALIGNMENT_CENTER)
		intro.custom_minimum_size.x = width
		col.add_child(intro)
		var m := run.battle_monster()
		var seen: Array = m.parts.filter(func(p): return not p.get("silhouette",false))
		if run.order.has("boss"):
			var body: String = D.bosses[run.boss].body
			var text: VBoxContainer = entry_text.call(U.hbox(10),_book_picture(body,true,Vector2(60,60)))
			var entry := text.get_parent()
			text.add_child(U.title(T.nm(D.bosses[run.boss]),19,U.INK,HORIZONTAL_ALIGNMENT_LEFT))
			text.add_child(material_line.call(body,17))
			col.add_child(entry)
		else:
			# Your guess first, then what the clues point to, then the rest of the district.
			var guess: String = run.order.get("prediction","")
			var families: Array = run.families_open().duplicate()
			var rank := func(fam: String) -> int:
				return 0 if fam == guess else (1 if pointed.call(fam) else (2 if M.d.bestiary.has(fam) else 3))
			families.sort_custom(func(a,b): return rank.call(a) < rank.call(b))
			var group := -1
			for fam in families:
				var r: int = mini(rank.call(fam),2)
				if r != group:
					group = r
					if col.get_child_count() > 2:
						col.add_child(U.divider(160,false))
					heading.call(col,[("Ваша догадка" if _ru() else "Your guess"),("По уликам" if _ru() else "The clues point here"),("Остальные в округе" if _ru() else "Others in the district")][r])
				var known: bool = M.d.bestiary.has(fam)
				var text: VBoxContainer = entry_text.call(U.hbox(10),_book_picture(fam,known,Vector2(60,60)))
				var name := U.title(T.nm(D.families[fam]),19,U.INK,HORIZONTAL_ALIGNMENT_LEFT)
				name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				text.add_child(name)
				text.add_child(material_line.call(fam,17))
				if known and M.d.bestiary[fam].get("habit",false):
					text.add_child(U.hand(D.families[fam].get("habit_" + M.lang(),""),16,U.INK_SOFT))
				col.add_child(text.get_parent())
			col.add_child(U.divider(160,false))
		# What is already seen of this beast: the tracked parts.
		heading.call(col,"Замечено на звере" if _ru() else "Seen on the beast")
		for p in seen:
			var text: VBoxContainer = entry_text.call(U.hbox(10),_part_pic(p.fam,p.id,52))
			var family := T.nm(D.families[p.fam]) if M.d.bestiary.has(p.fam) or pointed.call(p.fam) else "?"
			var name := U.title("%s · %s" % [D.part_name(p,M.lang()),family],18,U.INK,HORIZONTAL_ALIGNMENT_LEFT)
			name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.add_child(name)
			text.add_child(material_line.call(p.fam,17))
			col.add_child(text.get_parent())
		var hidden: int = m.parts.size() - seen.size()
		if hidden > 0:
			var note := ("Скрытых частей: %d." if _ru() else "Hidden parts: %d.") % hidden
			if not run.order.has("boss"):
				note += " Улики могут их раскрыть." if _ru() else " Clues can reveal them."
			col.add_child(U.hand(note,17,U.INK_SOFT,HORIZONTAL_ALIGNMENT_LEFT))
		elif seen.is_empty():
			col.add_child(U.hand("Пока ничего." if _ru() else "Nothing yet.",17,U.INK_SOFT,HORIZONTAL_ALIGNMENT_LEFT)))

func _restore_pack_scroll(scroll: ScrollContainer, y: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = y

func _cycle(id: String, where: String) -> void:
	match where:
		"arsenal":
			if run.bag.size() < R.BAG:
				run.bag.append(id)
			elif run.reserve.size() < R.RESERVE:
				run.reserve.append(id)
		"bag":
			run.bag.erase(id)
			if run.reserve.size() < R.RESERVE:
				run.reserve.append(id)
		"reserve":
			run.reserve.erase(id)
	var scroll: ScrollContainer = screen.get_meta("pack_scroll")
	_pack(scroll.scroll_vertical)

## Packs by what the found clues say (not by the truth): the weaknesses of every family and part they point to.
func _autopack() -> void:
	var pk := Bot.pack_by_clues(run)
	run.bag = pk.bag
	run.reserve = pk.reserve

# ---------------------------------------------------------------- the fight

func _fight() -> void:
	var b := B.new()
	_last_turn = ""
	_last_entries.clear()
	b.setup(run.battle_cfg())
	_battle_screen(b, {"place": run.order.place, "prediction": run.order.get("prediction",""), "prize":run.order.get("prize","")}, func(res):
		if res == "lose":
			var turn: int = bview._pages.size()-1
			if turn > 0 and bview._pages[turn].is_empty():
				turn -= 1
			_last_turn = bview._pages[turn]
			_last_entries = bview._entries.duplicate(true)
		run.finish_fight(b)
		_save_run()
		if res == "lose":
			_run_end()
		elif run.order.has("boss"):
			_run_end()
		else:
			_reward(run.order.reward))

func _battle_screen(b, o: Dictionary, done: Callable) -> void:
	current = func(): pass
	_clear()
	battle = b
	bview = BV.new()
	screen.add_child(bview)
	bview.setup(b, o)
	bview.finished.connect(done)
	bview.settings_asked.connect(_game_settings)

# ---------------------------------------------------------------- after the hunt

func _reward(reward: Dictionary) -> void:
	U.ambience("wind")
	U.music(REGION_MUSIC[run.region()])
	var choices := run.reward_choices()
	var notes: Array = D.story.notes
	var margin_note := ""
	if reward.has("note"):
		margin_note = T.L(notes[int(reward.note)])
	elif reward.result == "win" and M.d.notes.size() < notes.size() and run.hunts >= M.d.notes.size():
		var ni: int = M.d.notes.size()
		M.d.notes.append(ni)
		reward.note = ni
		margin_note = T.L(notes[ni])
		_save_run()
	U.sfx("coin", -4)
	var after := func():
		var crossed := run.detour
		run.advance()
		_save_run()
		var sheets := []
		if reward.alien and not M.d.seen.has("brand_alien"):
			M.d.seen.brand_alien = true
			sheets.append(D.story.brand_alien)
		if run.node() == "village":
			var nights: Array = D.story.night
			sheets.append(nights[(run.hunts + int(M.d.runs)) % nights.size()])
		if crossed:
			sheets.append(D.story.regions[run.region()].arrive)
		if sheets.is_empty():
			_route()
		else:
			story(sheets, _route)
	var draw := func(self_ref):
		current = func(): self_ref.call(self_ref)
		# Keep the reward choices and skip action together on short, wide displays.
		var spread := not portrait and size.x >= 970 and not reward.has("choice")
		var v := _column("res://art/amber/table.png", 0.48, 1050 if spread else 900)
		v.get_parent().add_theme_constant_override("margin_top", int(clampf((size.y - 730) * 0.22,18,70)))
		v.add_theme_constant_override("separation", 9)
		var options := v
		if spread:
			var panels := U.hbox(30)
			panels.custom_minimum_size.y = size.y - 64
			v.add_child(panels)
			v = U.vbox(9)
			options = U.vbox(12)
			for panel in [v, options]:
				panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				panels.add_child(panel)
		var receipt := U.hbox(16)
		receipt.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(receipt)
		var foe: Dictionary = D.rivals.get(run.order.get("rival",""),D.families[run.order.fam])
		receipt.add_child(Laurel.new().setup(U.tex(U.family_portrait(run.order.fam)),120 if size.y>800 else 92,reward.result=="win",Color(foe.get("tint","ffffff"))))
		var pay := U.vbox(0)
		pay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		receipt.add_child(pay)
		pay.add_child(U.title(T.t("reward"), 29))
		pay.add_child(U.hand(T.nm(foe),19,U.BONE,HORIZONTAL_ALIGNMENT_CENTER,false))
		var total := int(run.order.pay) if reward.result == "win" else int(run.order.pay) / 2
		total += int(reward.get("bonus",0)) + int(reward.get("exposed",0)) + int(run.order.get("reclaimed",0)) + run.charm_fx("gold_fight")
		pay.add_child(_counter("coins","+%d" % total,U.GOLD,27))
		v.add_child(U.divider(275))
		if run.order.has("rival") and reward.result == "win":
			var rival: Dictionary = D.rivals[run.order.rival]
			_sheet_note(v,T.L(rival.good if run.tale.help else rival.bad),20)
		if run.order.get("mode","") == "watch" and reward.result == "fled":
			v.add_child(U.hand("Огонь погас. Получена половина платы." if _ru() else "The flame went out. You earned half pay.",19,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
		if reward.has("gift"):
			_reward_charm(v,reward.gift,"Проклятие снято" if _ru() else "Curse broken")
		elif reward.has("broken") and not reward.broken:
			v.add_child(U.hand("Проклятую часть не удалось забрать вовремя." if _ru() else "The cursed part was not taken in time.",18,U.DIM,HORIZONTAL_ALIGNMENT_CENTER))
		if reward.has("lie"):
			var verdict := ("Свидетель солгал. " if _ru() else "The witness lied. ") + T.nm(D.clues.clues[reward.lie])
			if reward.has("exposed"):
				verdict += ("\nВы разгадали обман · +%d монет" if _ru() else "\nYou saw through the lie · +%d silver") % int(reward.exposed)
			v.add_child(U.hand(verdict,18,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
		if reward.has("prize"):
			_reward_charm(v,reward.prize,("Полный сбор +%d" if _ru() else "Full haul +%d") % int(reward.bonus))
		elif reward.has("bonus"):
			v.add_child(U.hand(("Все трофеи · +%d монет" if _ru() else "Full haul · +%d silver") % int(reward.bonus),19,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
		if run.order.get("reclaimed",0) > 0:
			v.add_child(U.hand(("Клеймо снято · ещё %d монет" if _ru() else "Brand removed · %d extra silver") % run.order.reclaimed,20,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
		for p in reward.loot:
			if p.has("relic"):
				var msg := "Редкий трофей! У Скупщика его можно превратить в оберег на эту вылазку." if _ru() else "Rare trophy! The Buyer can turn it into a charm for this run."
				v.add_child(U.hand(msg + "\n" + _relic_line(p.relic),19,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
		if not reward.loot.is_empty() and not reward.has("choice"):
			var tf := U.hbox(6)
			tf.alignment = BoxContainer.ALIGNMENT_CENTER
			for t in reward.loot:
				var tb := U.vbox(2)
				tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var pic := _part_pic(t.fam, t.pid, mini(66, int((size.x - 55) / reward.loot.size())))
				pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				tb.add_child(pic)
				tb.add_child(U.hand(T.nm(D.part_def(t.fam,t.pid)),17,U.BONE,HORIZONTAL_ALIGNMENT_CENTER))
				tf.add_child(tb)
				_info_tap(tb,_trophy_info.bind(t.fam,t.pid,t.get("relic","")))
				tb.modulate.a = 0.55
				tb.create_tween().tween_property(tb,"modulate:a",1.0,0.17).set_delay(0.04 * tf.get_child_count())
			v.add_child(tf)
		if not reward.has("choice"):
			options.add_child(U.title(T.t("pick_card"), 24))
			var row := HFlowContainer.new()
			row.alignment = FlowContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("h_separation", 16)
			for id in choices:
				var c = CardW.new().setup(id, minf(145, floorf((size.x - 134) / 6) if spread else floorf((size.x - 78) / 3)))
				c.draggable = false
				c.inspected.connect(_read_card)
				c.picked.connect(func(_c):
					if reward.has("choice"):
						return
					reward.choice = id
					run.arsenal.append(id)
					_save_run()
					self_ref.call(self_ref))
				var option := U.vbox(5)
				option.add_child(c)
				c.reveal(0.06*row.get_child_count())
				var copies: int = run.arsenal.count(id)
				option.add_child(U.hand(("Есть · %d" if _ru() else "Owned · %d") % copies,17,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER,false))
				row.add_child(option)
			options.add_child(row)
			options.add_child(U.button("Пропустить карту" if _ru() else "Skip card", func():
				reward.choice = ""
				_save_run()
				self_ref.call(self_ref), 18))
		else:
			var taken: String = ("В арсенале · " if _ru() else "Added · ")+T.card_name(reward.choice) if reward.choice != "" else ("Карта пропущена" if _ru() else "Card skipped")
			v.add_child(U.title(taken,21,U.GOLD))
			if reward.choice != "":
				var card = CardW.new().setup(reward.choice,126)
				card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				card.draggable = false
				card.picked.connect(_read_card)
				card.inspected.connect(_read_card)
				v.add_child(card)
				card.reveal(0)
			if not margin_note.is_empty():
				var np := U.note()
				np.add_child(U.hand(("На полях бестиария" if _ru() else "Bestiary note") + "\n«" + margin_note + "»", 20, U.INK, HORIZONTAL_ALIGNMENT_CENTER))
				v.add_child(np)
			v.add_child(U.seal_button(T.t("next"), after, 22))
	draw.call(draw)

func _reward_charm(v: Control, id: String, reason: String) -> void:
	var item: Dictionary = D.charms[id]
	var row := U.hbox(7)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size.y = 44
	row.add_child(U.icon_rect("stat_charm",30))
	var label := U.hand(reason+" · "+T.nm(item)+"  ›",20,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	label.custom_minimum_size.x = minf(330,size.x-96)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	v.add_child(row)
	_info_tap(row,func():
		_leaf_modal({"title":T.nm(item),"kicker":"Новый оберег" if _ru() else "New charm","art":[U.icon("stat_charm")],
			"rows":[Leaf.row("stat_charm","До конца вылазки" if _ru() else "For this run",item.get("desc_"+M.lang(),""))]}))

# ---------------------------------------------------------------- the village



## Two columns side by side on a wide screen, one under the other on a tall one.
func _cols(v: Control) -> Array:
	if portrait:
		return [v, v]
	var h := U.hbox(18)
	var a := U.vbox(14)
	var b := U.vbox(14)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(b)
	v.add_child(h)
	return [a, b]

func _rival_info(id: String) -> void:
	var foe: Dictionary = D.rivals[id]
	var rows := [Leaf.row("blow","Повадка" if _ru() else "Trait",T.L(foe.trait))]
	if run.tale.get("help",false):
		rows.append(Leaf.row("stat_guard","За вашу помощь" if _ru() else "For your help",("+%d защиты в первый ход" if _ru() else "+%d guard on turn one") % R.TALE_GUARD,Leaf.GREEN))
	_leaf_modal({"title":T.nm(foe),"kicker":"Из деревни" if _ru() else "From the village","art":[U.tex(U.family_portrait(foe.fam))],"rows":rows})

func _tale() -> void:
	U.music("village")
	var foe: Dictionary = D.rivals[run.village_tale()]
	var v := _column("res://art/bg/"+foe.scene+".jpg",0.42,590)
	_top_bar(v)
	v.add_child(Panorama.new().setup(foe.scene,206 if size.y>800 else 120,"До рассвета" if _ru() else "Before dawn",T.t("village")))
	_sheet_note(v,T.L(foe.intro),22)
	var choose := func(help: bool):
		if run.answer_tale(help):
			U.sfx("breath" if help else "coin")
			_route()
	_choice_row(v,U.button(T.L(foe.help),choose.bind(true),20),{"guard_first":R.TALE_GUARD})
	v.add_child(U.hand("Защита в первый ход против этого зверя в Чёрном лесу." if _ru() else "Opening guard if you face this beast in the Black Forest.",18,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	_choice_row(v,U.button(T.L(foe.sell),choose.bind(false),20),{"gold":R.TALE_PAY})

func _village() -> void:
	if _open != "buyer":
		U.music("village")
	M.rule("village", T.t("village"))
	_clear()
	U.ambience("wind")
	var district := run.region()
	var art := {"forest":"village-art","swamp":"marsh-town","manor":"manor-town"} if portrait else {"forest":"forest-wide","swamp":"marsh-wide","manor":"manor-wide"}
	# Each town is painted in its own palette at the target aspect ratio.
	screen.add_child(U.backdrop("res://art/amber/%s.png" % art[district]))
	U.wash(screen, PackedColorArray([Color("241015ed"),Color("241015ac"),Color("24101500"),Color("24101500"),Color("1b0e0df2")]),PackedFloat32Array([0,0.11,0.24,0.71,1]))
	var open_in := func(key: String, title: String, fill: Callable):
		return func():
			_open = key
			_buyer_index = 0
			_buyer_mode = ""
			_shop_page = 0
			_shop_charms = false
			_modal(title, fill)
	# Positions correspond to the inn, stalls and villagers in each painting.
	var points := [Vector2(0.79,0.77),Vector2(0.21,0.77),Vector2(0.80,0.33),Vector2(0.20,0.30)]
	if not portrait:
		points = [Vector2(0.82,0.75),Vector2(0.16,0.76),Vector2(0.73,0.33),Vector2(0.24,0.31)]
		if district == "swamp":
			points[1] = Vector2(0.18,0.57)
	elif district == "swamp":
		points[0] = Vector2(0.79,0.67)
		points[1] = Vector2(0.20,0.64)
		points[2] = Vector2(0.80,0.43)
		points[3] = Vector2(0.20,0.35)
	elif district == "manor":
		points[1] = Vector2(0.20,0.60)
		points[0] = Vector2(0.79,0.71)
	else:
		points[2] = Vector2(0.80,0.43)
		points[3] = Vector2(0.20,0.35)
	_village_spot(points[0],"buyer","Торг" if _ru() else "Trade",open_in.call("buyer",T.t("buyer"),_v_buyer))
	_village_spot(points[1],"healer","Лечиться" if _ru() else "Heal",open_in.call("healer",T.t("healer"),_v_healer))
	_village_spot(points[2],"shop","Купить" if _ru() else "Buy",open_in.call("shop",T.t("shop"),_v_shop))
	_village_spot(points[3],"tavern","Слухи" if _ru() else "Rumours",open_in.call("tavern",T.t("tavern"),_v_tavern))
	var leave := U.seal_button(T.t("leave"), func():
		_open = ""
		run.advance()
		_route(), 23)
	screen.add_child(leave)
	leave.size = Vector2(minf(size.x*0.66,306),56)
	leave.position = Vector2((size.x-leave.size.x)/2,size.y-72)
	_scene_bar()
	var head := U.title(T.t("village"), 36)
	if _ru():
		head.add_theme_font_override("font",U.font("cover"))
	head.position = Vector2(0, 60)
	head.size = Vector2(size.x, 44)
	screen.add_child(head)
	if not run.trophies.is_empty():
		# The haul in the satchel, on its own dark plaque so it reads over the painting, with the way to the Buyer.
		var plaque := U.shade()
		var tokens := U.hbox(6)
		tokens.alignment = BoxContainer.ALIGNMENT_CENTER
		plaque.add_child(tokens)
		var caption := U.row_label("Трофеи" if _ru() else "Trophies",17,U.BONE)
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tokens.add_child(caption)
		var shown := 4 if portrait else 5
		for t in run.trophies.slice(0,shown):
			var pic := _part_pic(t.fam,t.pid,38)
			tokens.add_child(pic)
			_info_tap(pic,_trophy_info.bind(t.fam,t.pid,t.get("relic","")))
		if run.trophies.size() > shown:
			tokens.add_child(U.row_label("+%d" % (run.trophies.size()-shown),17,U.BONE))
		tokens.add_child(U.link(("Скупщику  ›" if _ru() else "To the Buyer  ›"),open_in.call("buyer",T.t("buyer"),_v_buyer),17))
		screen.add_child(plaque)
		plaque.reset_size()
		plaque.position = Vector2((size.x-plaque.size.x)/2,size.y-75-plaque.size.y)
	match _open:
		"buyer": _modal(T.t("buyer"), _v_buyer)
		"healer": _modal(T.t("healer"), _v_healer)
		"shop": _modal(T.t("shop"), _v_shop)
		"tavern": _modal(T.t("tavern"), _v_tavern)

## The four paintings share one texture. Atlas regions avoid duplicating the source.
func _villager(col: VBoxContainer, index: int, words: String, large := false) -> void:
	var portrait_tex := AtlasTexture.new()
	portrait_tex.atlas = U.tex("res://art/ui/villagers.png")
	var tile := portrait_tex.atlas.get_size() / 2
	portrait_tex.region = Rect2(tile * Vector2(index % 2, index / 2) + Vector2(3,3),tile-Vector2(6,6))
	portrait_tex.filter_clip = true
	var picture := TextureRect.new()
	picture.texture = portrait_tex
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var wide := large and portrait and size.y > 770
	picture.custom_minimum_size = Vector2(0,192) if wide else Vector2(128,96)
	var layout: BoxContainer = U.vbox(7) if wide else U.hbox(12)
	layout.add_child(picture)
	var line := U.hand(words,21 if large else 19,U.INK,HORIZONTAL_ALIGNMENT_CENTER if wide else HORIZONTAL_ALIGNMENT_LEFT)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layout.add_child(line)
	col.add_child(layout)

## Keep the price outside the purchase button. Inspecting it never spends silver.
func _priced(button: Button, change: int, paper := true) -> HBoxContainer:
	var row := U.hbox(7)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	row.add_child(_counter("coins","%+d" % change,U.RUST if paper else U.GOLD,19))
	return row

func _workshop_text(id: String) -> String:
	var effect := T.card_text(id)
	if run.cls=="execut":
		effect += " Можно снова вытянуть в бою." if _ru() else " Can be drawn again this fight."
	elif run.cls=="bind":
		effect += " На поясе, без затрат силы." if _ru() else " On your belt, costs no power."
		var loss := run.stitch_hp_cost()
		if loss>0:
			effect += (" −%d макс. здоровья." if _ru() else " −%d max HP.") % loss
	return effect

func _buyer_card(id: String, width: float, belt: bool) -> CardW:
	var card := CardW.new()
	card.setup(id,width,0 if belt else -1,"",{"belt":belt})
	card.draggable = false
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.picked.connect(_read_card.bind(belt))
	card.inspected.connect(_read_card.bind(belt))
	return card

func _buyer_offer(col: VBoxContainer, id: String, action: Button, paid: bool) -> void:
	var row := U.hbox(12)
	col.add_child(row)
	var width := clampf((size.y-448)/3.0,86,124)
	row.add_child(_buyer_card(id,width,paid and run.cls=="bind"))
	var details := U.vbox(3)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(details)
	var title := U.ink(T.card_name(id),18,U.RUST if paid else U.TEAL)
	title.add_theme_constant_override("line_spacing",-3)
	details.add_child(title)
	var effect := U.hand(_workshop_text(id) if paid else T.card_text(id),17,U.INK)
	effect.literal = true
	effect.add_theme_constant_override("line_spacing",-3)
	details.add_child(effect)
	action.custom_minimum_size.y = 44
	if paid:
		action.disabled = run.gold < run.process_price()
		details.add_child(_priced(action,-run.process_price()))
		if action.disabled:
			_shortfall(details,run.process_price())
	else:
		details.add_child(action)

func _buyer_result(col: VBoxContainer, id: String, belt: bool) -> void:
	col.add_child(_buyer_card(id,clampf((size.y-507)/1.4,132,188),belt))
	col.add_child(U.ink(T.card_name(id),22,U.TEAL,HORIZONTAL_ALIGNMENT_CENTER))
	var effect := U.hand(T.card_text(id),18,U.INK,HORIZONTAL_ALIGNMENT_CENTER)
	effect.literal = true
	col.add_child(effect)
	var hint := "На сборах положите карту в сумку." if _ru() else "Pack this card in your satchel before the hunt."
	if belt:
		hint = "Шов можно использовать с пояса без затрат силы." if _ru() else "Use the stitch from your belt for no power."
	var note := U.hand(hint,18,U.RUST,HORIZONTAL_ALIGNMENT_CENTER)
	note.literal = true
	col.add_child(note)
	if not run.trophies.is_empty():
		col.add_child(U.seal_button("К остальным трофеям" if _ru() else "Other trophies",func():
			_open = "buyer"
			_modal(T.t("buyer"),_v_buyer),18))

func _v_buyer(col: VBoxContainer) -> void:
	U.music("buyer")
	col.add_theme_constant_override("separation",4 if _buyer_mode=="cards" else 7)
	var wanted := run.buyer_wants().split(".")
	var part_name := T.nm(D.part_def(wanted[0],wanted[1]))
	var family := T.nm(D.families[wanted[0]])
	var demand := ("Дороже куплю · " if _ru() else "I pay extra for · ")+part_name+" ("+family+")"
	if run.trophies.is_empty():
		_villager(col,2,T.L(D.story.buyer.none),true)
		col.add_child(U.ink(demand,19,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
		return
	var ru := _ru()
	var count := run.trophies.size()
	_buyer_index = clampi(_buyer_index,0,count-1)
	var i := _buyer_index
	var t: Dictionary = run.trophies[i]
	var name := T.nm(D.part_def(t.fam,t.pid))
	var owner := T.nm(D.families[t.fam])
	var comparing := _buyer_mode in ["cards","make"]
	if size.y >= 840 and not comparing:
		var hello: Array = D.story.buyer.hello
		var line := T.L(hello[(run.step + int(M.d.sold_total)) % hello.size()])
		if int(M.d.sold_total)>=4:
			line = T.L(D.story.buyer.much)
		_villager(col,2,line)
	if not comparing:
		col.add_child(U.ink(demand,18,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
		col.add_child(U.divider(156,false))
	var strip := U.hbox(5)
	var choose := func(delta: int):
		_buyer_index = posmod(i+delta,count)
		if _buyer_mode != "cards":
			_buyer_mode = ""
		_modal(T.t("buyer"),_v_buyer)
	if count>1:
		strip.add_child(U.button("←",choose.bind(-1),18))
	var tag := U.hbox(7)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.alignment = BoxContainer.ALIGNMENT_CENTER
	tag.add_child(_part_pic(t.fam,t.pid,55))
	var lines := U.vbox(0)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_child(U.ink(name,21,U.INK))
	lines.add_child(U.hand(owner+"  ·  %d/%d" % [i+1,count],18,U.TEAL))
	tag.add_child(lines)
	if t.get("brand","")!="":
		tag.add_child(U.icon_rect("brand_"+t.brand,22))
	strip.add_child(tag)
	if count>1:
		strip.add_child(U.button("→",choose.bind(1),18))
	col.add_child(strip)
	_info_tap(tag,func():
		_trophy_info(t.fam,t.pid,t.get("relic",""))
		_modal_return = _modal.bind(T.t("buyer"),_v_buyer))
	var raw := "tr_%s_%s" % [t.fam,t.pid]
	var crafted := run.workshop_card(t.fam,t.pid)
	var modes := {}
	if t.has("relic") and not t.relic in run.charms:
		modes["relic"] = "Оберег" if ru else "Charm"
	modes["sell"] = "Продажа" if ru else "Sale"
	modes["cards"] = "Сделать карту" if ru else "Make a card"
	if run.cls=="bind" and crafted!="":
		modes["make"] = "Шов" if ru else "Stitch"
	if portrait and modes.size()==3:
		modes["cards"] = "Карта" if ru else "Card"
	if not modes.has(_buyer_mode):
		_buyer_mode = modes.keys()[0]
	var tabs := GridContainer.new()
	tabs.columns = 2 if portrait and modes.size() == 4 else modes.size()
	tabs.add_theme_constant_override("h_separation",5)
	for key in modes:
		var selected: bool = key==_buyer_mode
		var tab := U.button(modes[key],func():
			_buyer_mode = key
			_modal(T.t("buyer"),_v_buyer),17,true,true)
		for state in ["normal","hover","pressed"]:
			tab.add_theme_stylebox_override(state,U.Binding.new("primary" if selected else "button",state,Vector4(4,5,4,5)))
		tab.custom_minimum_size = Vector2(0,46)
		tabs.add_child(tab)
	col.add_child(tabs)
	var mode := _buyer_mode
	var confirm := func(choice: String):
		var received := ""
		match choice:
			"sell":
				run.sell(i)
				U.sfx("coin")
			"relic":
				if not run.bind_relic(i):
					return
			"make":
				received = run.process(i)
				if received=="":
					return
			"raw":
				received = run.take_raw(i)
		_buyer_mode = ""
		_save_run()
		if received != "":
			_open = ""
		_village()
		if received != "":
			var belt := choice=="make" and run.cls=="bind"
			var title := "Добавлено в арсенал" if ru else "Card added to arsenal"
			if belt:
				title = "Шов на поясе" if ru else "Stitch added to belt"
			_modal(title,_buyer_result.bind(received,belt))
	match mode:
		"sell":
			_fact(col,"brand_own","Ваше клеймо" if ru else "Your brand",_sale_warning(),U.RUST)
			col.add_child(_priced(U.seal_button(T.t("sell"),confirm.bind(mode),19,true),run.trophy_price(t)))
		"relic":
			var charm: Dictionary = D.charms[t.relic]
			_fact(col,"stat_charm",T.nm(charm),charm.get("desc_"+M.lang(),""))
			col.add_child(U.seal_button("Сделать оберег бесплатно" if ru else "Make a free charm",confirm.bind(mode),18,true))
		"make","cards":
			if mode=="cards":
				var hint := "Трофей станет картой в арсенале." if ru else "Trade this trophy for a card in your arsenal."
				if crafted!="" and run.cls!="bind":
					hint = "Один трофей — одна карта в арсенал." if ru else "Trade this trophy for one card in your arsenal."
				var note := U.hand(hint,18,U.TEAL,HORIZONTAL_ALIGNMENT_CENTER)
				note.literal = true
				col.add_child(note)
				var take := U.button("Взять бесплатно" if ru else "Take for free",confirm.bind("raw"),17,true)
				_buyer_offer(col,raw,take,false)
				if crafted=="" or run.cls=="bind":
					return
				col.add_child(U.divider(156,false))
			var verb := T.t("forge") if run.cls=="execut" else (("Пришить" if ru else "Sew on") if run.cls=="bind" else T.t("brew"))
			_buyer_offer(col,crafted,U.seal_button(verb,confirm.bind("make"),18,true),true)

func _v_healer(col: VBoxContainer) -> void:
	_villager(col,0,T.L(D.story.folk.znakharka),true)
	col.add_child(_counter("hp","%d  →  %d / %d" % [run.hp,mini(run.max_hp,run.hp+12),run.max_hp],U.RUST,26))
	var hb := U.seal_button("Лечиться" if _ru() else "Heal", func():
		run.heal()
		_save_run()
		_village(), 20)
	hb.disabled = run.gold < run.heal_price() or run.hp >= run.max_hp
	col.add_child(_priced(hb,-run.heal_price()))
	if run.hp >= run.max_hp:
		col.add_child(U.hand("Вы уже полностью здоровы." if _ru() else "You are already at full health.",19,U.TEAL,HORIZONTAL_ALIGNMENT_CENTER))
	elif hb.disabled:
		_shortfall(col,run.heal_price())

func _shortfall(col: Control, price: int) -> void:
	col.add_child(U.hand(("Не хватает %d монет" if _ru() else "Short by %d coins") % (price-run.gold),19,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))

func _v_shop(col: VBoxContainer) -> void:
	var stock_key := "stock_%d" % run.step
	if not run.order.has(stock_key):
		run.order[stock_key] = run.shop_stock()
	var ck := "charm_%d" % run.step
	if not run.order.has(ck):
		run.order[ck] = run.random_charm(false)
	var cid: String = run.order[ck]
	var available: bool = cid != "" and not cid in run.charms
	var stock: Array = run.order[stock_key].filter(func(it): return not it.sold)
	var charms := available and (_shop_charms or stock.is_empty())
	var page_size := 2 if portrait else 4
	var pages := maxi(1,ceili(float(stock.size())/page_size))
	_shop_page = mini(_shop_page,pages-1)
	var browse := func(want_charm: bool, page: int):
		_shop_page = posmod(page,pages)
		_shop_charms = want_charm
		_modal(T.t("shop"),_v_shop)
	if available and not stock.is_empty():
		var tabs := U.hbox(8)
		for tab in [false,true]:
			var label := ("Оберег" if _ru() else "Charm") if tab else ("Карты" if _ru() else "Cards")
			var btn := U.button(label,browse.bind(tab,_shop_page),18,true)
			if tab == charms:
				btn.add_theme_stylebox_override("normal",U.Binding.new("primary","normal",Vector4(14,6,14,6)))
			tabs.add_child(btn)
		col.add_child(tabs)
	if charms:
		_villager(col,3,"«Убереги себя в пути»." if _ru() else "“Keep yourself safe out there.”", true)
		_show_charm(col,cid)
		return
	if size.y >= 670:
		_villager(col,3,"«Приглядись. Карту можно взять в руки»." if _ru() else "“Tap a card for a closer look.”")
	var srow := HFlowContainer.new()
	srow.alignment = FlowContainer.ALIGNMENT_CENTER
	srow.add_theme_constant_override("h_separation", 10)
	srow.add_theme_constant_override("v_separation", 10)
	var any := false
	for k in range(_shop_page*page_size,mini(stock.size(),(_shop_page+1)*page_size)):
		var it: Dictionary = stock[k]
		if it.sold:
			continue
		any = true
		var box := U.vbox(4)
		var card_width := clampf((size.y-540) / 1.4,88,135) if portrait else 115.0
		var c = CardW.new().setup(it.id, card_width)
		c.draggable = false
		c.inspected.connect(_read_card)
		c.picked.connect(_read_card)
		box.add_child(c)
		box.add_child(_counter("coins",str(int(it.price)),U.RUST,18))
		var bb := U.button("Купить" if _ru() else "Buy", func():
			if run.gold >= int(it.price):
				run.gold -= int(it.price)
				run.arsenal.append(it.id)
				it.sold = true
				_save_run()
				_village(), 18)
		bb.custom_minimum_size.y = 42
		bb.disabled = run.gold < int(it.price)
		box.add_child(bb)
		srow.add_child(box)
	if not any:
		col.add_child(U.hand("Полки пусты." if _ru() else "The shelves are bare.", 22, U.INK_SOFT))
	col.add_child(srow)
	if pages > 1:
		var nav := U.hbox(10)
		nav.alignment = BoxContainer.ALIGNMENT_CENTER
		nav.add_child(U.button("←",browse.bind(false,_shop_page-1),18))
		var n := U.title("%d / %d" % [_shop_page+1,pages],19,U.RUST)
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nav.add_child(n)
		nav.add_child(U.button("→",browse.bind(false,_shop_page+1),18))
		col.add_child(nav)

func _show_charm(col: VBoxContainer,cid: String) -> void:
	if cid != "" and not cid in run.charms:
		col.add_child(_charm_row(cid))
		var cb := U.seal_button("Купить оберег" if _ru() else "Buy the charm", func():
			if run.gold >= run.charm_price():
				run.gold -= run.charm_price()
				run.gain_charm(cid)
				U.sfx("coin")
				_save_run()
				_village(), 18)
		cb.disabled = run.gold < run.charm_price()
		col.add_child(_priced(cb,-run.charm_price()))
		if cb.disabled:
			_shortfall(col,run.charm_price())

## A charm: its name in the title hand and what it does.
func _charm_row(cid: String) -> Control:
	var cd: Dictionary = D.charms[cid]
	var row := U.hbox(8)
	row.add_child(U.icon_rect("stat_charm", 30))
	var cv := U.vbox(0)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(U.title(T.nm(cd), 21, U.INK, HORIZONTAL_ALIGNMENT_LEFT))
	cv.add_child(U.hand(cd.get("desc_" + M.lang(), ""), 18, U.INK_SOFT))
	row.add_child(cv)
	return row

func _v_tavern(col: VBoxContainer) -> void:
	_villager(col,1,T.L(D.story.folk.kabak),run.rumors.is_empty())
	col.add_child(U.hand(("Слухи о звере · " if _ru() else "Rumours about · ") + T.nm(D.bosses[run.boss]),20,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
	for cid in run.rumors:
		col.add_child(_ink_line("feather",T.nm(D.clues.clues[cid]),U.INK,19))
	var rb := U.seal_button(T.t("rumor"), func():
		run.buy_rumor()
		_save_run()
		_village(), 19)
	rb.disabled = run.gold < 10 or run.available_rumors().is_empty()
	col.add_child(_priced(rb,-10))
	if run.available_rumors().is_empty():
		col.add_child(U.hand("Новых слухов пока нет." if _ru() else "There are no new rumours.",19,U.TEAL,HORIZONTAL_ALIGNMENT_CENTER))
	elif rb.disabled:
		_shortfall(col,10)
	if int(M.d.sold_total) > 0:
		col.add_child(U.hand(T.L(D.story.folk.buyer_eyes), 19, U.INK_SOFT))

## The painted part itself, as it lies on the table.
func _part_pic(fam: String, pid: String, sz := 64) -> TextureRect:
	var key := fam + "_" + pid
	var path := "res://art/parts/%s.png" % key
	if not ResourceLoader.exists(path):
		path = "res://art/parts/%s_l.png" % key
	return U.image(path, Vector2(sz, sz))

# ---------------------------------------------------------------- end of the run

func _run_end() -> void:
	U.ambience("wind")
	U.music("ending")
	var won := run.result == "won"
	M.d.runs = int(M.d.runs) + 1
	if won:
		M.d.wins = int(M.d.wins) + 1
	else:
		M.d.deaths = int(M.d.deaths) + 1
		M.d.dead_class = run.cls
	M.d.run = {}
	M.save()
	var sheets := []
	if not won:
		sheets.append(D.story.death)
	if won and M.chapter() >= 4 and M.d.get("endings", []).is_empty() and not run.daily:
		story(D.story.chapters["4"], _ending)
		return
	var after := func():
		var v := _column("res://art/bg/"+("prikaz" if won else "sc_death")+".jpg", 0.56, 620, Vector2(0.3, 0.75))
		v.add_theme_constant_override("separation",10)
		_h1(v, T.t("run_won") if won else T.t("run_lost"))
		var art := "res://art/hunters/%s.png" % run.cls
		if won and not run.boss.is_empty():
			art = U.family_portrait(D.bosses[run.boss].body)
		v.add_child(Laurel.new().setup(U.tex(art),clampf(size.y*0.23,128,226),won))
		if won and not run.boss.is_empty():
			v.add_child(U.title(T.nm(D.bosses[run.boss]),27,U.GOLD))
		var pool: Array = D.story.dyak.win if won else D.story.dyak.lose
		var fights := 0
		var tro := 0
		for l in run.log:
			fights += 1
			tro += int(l[2])
		var honours := U.hbox(14)
		honours.alignment = BoxContainer.ALIGNMENT_CENTER
		honours.add_child(U.icon_rect("seal" if won else "blow",46))
		var tally := U.title(("Охот %d" if _ru() else "Hunts %d") % fights,22,U.GOLD)
		tally.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		honours.add_child(tally)
		honours.add_child(_counter("loot",str(tro),U.GOLD,22))
		v.add_child(honours)
		var words := T.L(pool[int(M.d.runs) % pool.size()])
		if won:
			words = words.replace("{boss}",T.nm(D.bosses[run.boss]) if D.bosses.has(run.boss) else T.t("run_won"))
		_sheet_note(v,words,22)
		if run.ink_earned > 0:
			v.add_child(U.button(("Тетрадь Игната · Чернила +%d" if _ru() else "Ignat’s notebook · +%d ink") % run.ink_earned,_notebook,19))
		if not won and _last_turn != "":
			v.add_child(U.button("Журнал · последний ход" if _ru() else "Log · final turn",_final_log,19))
		if not won and not run.daily:
			v.add_child(U.button("Снова в путь" if _ru() else "Hunt again",func():
				_years = run.ascension
				_start_run(run.cls),20))
		v.add_child(U.seal_button(T.t("to_hub"), hub, 22))
	if sheets.is_empty():
		_show(after)
	else:
		story(sheets, func(): _show(after))

# ---------------------------------------------------------------- the bestiary and the rules

## The bestiary: a page for each family with its body drawn in the margin and the hunter's notes in ink.
func _final_log() -> void:
	_modal("Последний ход" if _ru() else "Last turn",func(col):
		var note := U.rich(_last_turn,19,U.INK)
		note.meta_underlined = false
		note.meta_clicked.connect(func(index):
			if str(index).begins_with("term_"):
				show_term(str(index).trim_prefix("term_"),Rect2(get_local_mouse_position(),Vector2.ZERO))
				return
			var item: Dictionary = _last_entries[int(index)]
			_leaf_modal({"title":item.title,"kicker":"Последний ход" if _ru() else "Final turn","art":[U.icon(item.icon)],"rows":[Leaf.row("eye","",item.detail)]})
			_modal_return = _final_log)
		col.add_child(note))

func _book_families() -> Array:
	return D.families.keys().filter(func(f): return not D.families[f].get("boss", false))

func _book_picture(fam: String, known: bool, extent: Vector2) -> TextureRect:
	var art := U.image(U.family_portrait(fam),extent)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if not known:
		var charcoal := ShaderMaterial.new()
		charcoal.shader = preload("res://game/charcoal.gdshader")
		art.material = charcoal
	return art

func _family_gallery() -> void:
	var v := _column("res://art/bg/book.jpg",0.45,1040)
	var top := U.hbox(12)
	v.add_child(top)
	top.add_child(U.button(T.t("back"),_show.bind(_bestiary),17))
	var heading := U.title("Семейства" if _ru() else "Families",28,U.BONE)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	var families := _book_families()
	var grid := GridContainer.new()
	grid.columns = 4 if portrait else 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var width := (minf(size.x - 28,1040) - 6*(grid.columns-1)) / grid.columns - 6
	var height := roundf(width + 4)
	for i in families.size():
		var id: String = families[i]
		var known: bool = M.d.bestiary.has(id)
		var tile := PanelContainer.new()
		var ink := StyleBoxFlat.new()
		ink.bg_color = Color("201b17ca") if known else Color("9683625c")
		ink.set_corner_radius_all(3)
		ink.set_border_width_all(1)
		ink.border_color = U.GOLD if i == _family_index else Color("96795575")
		ink.content_margin_top = 4
		ink.content_margin_bottom = 3
		tile.add_theme_stylebox_override("panel",ink)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(tile)
		var cell := U.vbox(1)
		tile.add_child(cell)
		var art := _book_picture(id,known,Vector2(0,height))
		cell.add_child(art)
		var caption := T.nm(D.families[id]) if known else "· %02d ·" % (i+1)
		var fs := 15 if portrait else 17
		while fs > 11 and U.font("title").get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > width:
			fs -= 1
		var name := U.title(caption,fs,U.GOLD if known else U.BONE)
		name.clip_text = true
		cell.add_child(name)
		var count: int = M.d.bestiary.get(id,{}).get("parts",{}).size()
		cell.add_child(U.label("%d / %d" % [count,D.families[id].parts.size()],13,U.DIM,HORIZONTAL_ALIGNMENT_CENTER,false))
		_info_tap(tile,func():
			_family_index = i
			_show(_bestiary))

func _enlarge_family(fam: String) -> void:
	_enlarge_portrait(T.nm(D.families[fam]), U.family_portrait(fam))

func _enlarge_portrait(label: String, path: String) -> void:
	_open_overlay(Color("100d0af5"))
	_modal_redraw = _enlarge_portrait.bind(label,path)
	var stack := U.vbox(14)
	_modal_root.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,20)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caption := U.title(label,30,U.GOLD)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(caption)
	var pic := Laurel.great_beast(path)
	if not pic:
		pic = U.image(path,Vector2.ZERO)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(pic)
	var close := U.button("Закрыть" if _ru() else "Close",_dismiss_modal,18)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(close)

func _bestiary() -> void:
	var v := _column("res://art/bg/book.jpg", 0.48, 1000)
	v.add_theme_constant_override("separation",8)
	var heading := U.hbox(10)
	heading.add_child(U.button(T.t("back"), hub, 17))
	var name := U.title(T.t("bestiary"), 30, U.BONE, HORIZONTAL_ALIGNMENT_LEFT)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(name)
	v.add_child(heading)
	var families := _book_families()
	var nfam := families.size()
	var seen := families.filter(func(f): return M.d.bestiary.has(f)).size()
	var progress := ("%d / %d" if portrait else ("Изучено семейств: %d из %d" if _ru() else "Families known: %d of %d")) % [seen,nfam]
	var count := U.title(progress,18,U.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(count)
	var strip := U.shade()
	strip.add_theme_stylebox_override("panel",U.Binding.new("tag","normal",Vector4(13,7,13,12)))
	v.add_child(strip)
	var nav := U.vbox(0) if portrait else U.hbox(12)
	strip.add_child(nav)
	var links := U.hbox(8)
	links.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_child(links)
	links.add_child(U.link("Все семейства  ›" if _ru() else "All families  ›",_show.bind(_family_gallery),19))
	if not M.d.notes.is_empty():
		families.append("notes")
		links.add_child(U.link(("Пометки · %d  ›" if _ru() else "Notes · %d  ›") % M.d.notes.size(),func():
			_family_index = families.size() - 1
			_bestiary(),19))
	_family_index = mini(_family_index, families.size() - 1)
	nav.add_child(_pager(_family_index, families.size(), func(n):
		_family_index = n
		_bestiary()))
	for fam in [families[_family_index]]:
		if fam == "notes":
			break
		var f: Dictionary = D.families[fam]
		var pan := U.sheet()
		var page := U.vbox(7)
		pan.add_child(page)
		var row := U.vbox(6) if portrait else U.hbox(16)
		page.add_child(row)
		var known: bool = M.d.bestiary.has(fam)
		var pic := _book_picture(fam,known,Vector2(0,size.x-78) if portrait else Vector2(235,235))
		row.add_child(pic)
		var col := U.vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(col)
		var align := HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(U.title(T.nm(f) if known else "? ? ?", 28, U.INK, align))
		if not known:
			col.add_child(U.hand("Контур углём. Встретьте зверя, чтобы узнать его повадки." if _ru() else "A charcoal outline. Encounter this beast to learn its habits.", 21, U.INK_SOFT, align))
			v.add_child(pan)
			continue
		_info_tap(pic,_enlarge_family.bind(fam))
		var wk := U.hbox(6)
		if portrait:
			wk.alignment = BoxContainer.ALIGNMENT_CENTER
		if M.knows_weak(fam):
			wk.add_child(U.icon_rect(f.weak, 30))
		wk.add_child(U.hand("%s: %s" % [T.t("weak").capitalize(), T.mat(f.weak) if M.knows_weak(fam) else "?"], 23, U.RUST, HORIZONTAL_ALIGNMENT_LEFT, false))
		col.add_child(wk)
		if M.knows_weak(fam):
			_info_tap(wk,_material_info.bind(f.weak))
		col.add_child(U.hand(f.get("habit_" + M.lang(), ""), 20, U.INK, align))
		page.add_child(U.divider(220, false))
		var parts := U.vbox(4)
		var clues := U.vbox(6)
		var seen_parts := 0
		for pid in f.parts:
			if not M.knows_part(fam, pid):
				continue
			seen_parts += 1
			var entry := U.hbox(10)
			entry.add_child(_part_pic(fam, pid, 34))
			var known_act := M.knows_part(fam, pid, "act")
			var effect := T.part_text(D.make_part(fam,pid)) if known_act else ("действие неизвестно" if _ru() else "action unknown")
			var detail := U.hand(T.nm(f.parts[pid]) + "  ·  " + effect, 19, U.INK)
			detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			entry.add_child(detail)
			parts.add_child(entry)
			_info_tap(entry,_bestiary_part.bind(fam,pid))
		if seen_parts == 0:
			parts.add_child(U.hand("Пока нет записей о частях." if _ru() else "No parts recorded yet.", 19, U.INK_SOFT))
		for cid in D.clues.clues:
			if not M.d.clues.has(cid):
				continue
			var pts: Array = D.clues.clues[cid].points
			if pts.any(func(x): return x == "fam:" + fam or x.begins_with(fam + ".")):
				var entry := U.vbox(3)
				entry.add_child(U.hand(T.nm(D.clues.clues[cid]),19,U.INK))
				entry.add_child(U.hand(_clue_meaning(cid)+"  ›",18,U.TEAL))
				entry.add_child(U.divider(125,false))
				clues.add_child(entry)
				_info_tap(entry,_clue_book.bind([cid]))
		var tabs := U.hbox(8)
		var counter := ("Части" if _ru() else "Parts") + " %d/%d" % [seen_parts, f.parts.size()]
		var part_tab := U.button(counter, func():
			parts.show()
			clues.hide(), 17, true)
		var clue_tab := U.button(("Улики" if _ru() else "Clues") + " · %d" % clues.get_child_count(), func():
			parts.hide()
			clues.show(), 17, true)
		tabs.add_child(part_tab)
		tabs.add_child(clue_tab)
		clue_tab.disabled = clues.get_child_count() == 0
		var mark_active := func():
			for tab in [part_tab,clue_tab]:
				var selected: bool = (tab == part_tab) == parts.visible
				for state in ["normal","hover","pressed"]:
					tab.add_theme_stylebox_override(state,U.Binding.new("primary" if selected else "button",state,Vector4(14,6,14,6)))
		parts.visibility_changed.connect(mark_active)
		mark_active.call()
		clues.hide()
		page.add_child(tabs)
		page.add_child(parts)
		page.add_child(clues)
		v.add_child(pan)
	if families[_family_index] == "notes":
		var np := U.note()
		var nv := U.vbox(6)
		np.add_child(nv)
		nv.add_child(Panorama.new().setup("sc_ignat_notes",138,"Пометки на полях" if _ru() else "Notes in the margins"))
		for ni in M.d.notes:
			nv.add_child(U.title(("Лист %02d" if _ru() else "Page %02d") % (int(ni)+1),17,U.RUST,HORIZONTAL_ALIGNMENT_LEFT))
			nv.add_child(U.hand("«" + T.L(D.story.notes[int(ni)]) + "»", 21, U.INK))
			nv.add_child(U.divider(157,false))
		v.add_child(np)


func _pager(index: int, total: int, change: Callable, compact := false) -> HBoxContainer:
	var bar := U.hbox(10)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	var turn := func(direction: int):
		U.sfx("page")
		change.call(posmod(index + direction, total))
	_turn_page = turn
	var previous := U.button("←", turn.bind(-1), 23)
	previous.accessibility_name = "Назад" if _ru() else "Previous"
	bar.add_child(previous)
	var number := U.hand("%d / %d" % [index + 1, total], 19 if compact else 23, U.INK if compact else U.GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
	number.custom_minimum_size.x = 42 if compact else 78
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(number)
	var following := U.button("→", turn.bind(1), 23)
	following.accessibility_name = "Вперёд" if _ru() else "Next"
	bar.add_child(following)
	if compact:
		bar.add_theme_constant_override("separation", 3)
	for child in bar.get_children():
		if child is Button:
			child.custom_minimum_size = Vector2(52,44) if compact else Vector2(78,52)
	return bar

func _rules() -> void:
	_clear()
	var ids := Fieldbook.BASIC.duplicate()
	for id in M.d.rules:
		if T.RULES.has(id) and not ids.has(id):
			ids.append(id)
	_rule_index = clampi(_rule_index, 0, ids.size() - 1)
	var id: String = ids[_rule_index]
	screen.add_child(U.backdrop(_scene_art("res://art/amber/table.png"), 0.32))
	var head := U.hbox(6)
	head.position = Vector2(10, 8)
	head.size = Vector2(size.x - 20, 54)
	screen.add_child(head)
	head.add_child(U.button(T.t("back"), _back, 18))
	var title_label := U.title(T.t("rules"), 26)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	head.add_child(U.button(("К примеру" if _ru() else "Example") if _rule_menu else ("Оглавление" if _ru() else "Contents"), func():
		_rule_menu = not _rule_menu
		_rule_group = _rule_index / 6
		_rules(), 17))
	var nav: Control
	if _rule_menu:
		var list := U.vbox(5)
		var book := PanelContainer.new()
		book.add_theme_stylebox_override("panel", U.Binding.new("book","normal",Vector4(86,40,56,45)))
		book.custom_minimum_size = Vector2(minf(530, size.x), minf(size.y - 150, 560))
		screen.add_child(book)
		list.alignment = BoxContainer.ALIGNMENT_CENTER
		book.add_child(list)
		list.add_child(U.title("Оглавление" if _ru() else "Contents", 26, U.RUST))
		list.add_child(U.divider(180, false))
		var groups := ceili(ids.size() / 6.0)
		_rule_group = clampi(_rule_group, 0, groups - 1)
		for index in range(_rule_group * 6, mini(ids.size(), _rule_group * 6 + 6)):
			var key: String = ids[index]
			var row := U.hbox(6)
			var folio := U.row_label("◆" if _read_rules.has(key) else "%02d" % (index + 1), 18, U.RUST)
			folio.custom_minimum_size.x = 34
			folio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(folio)
			var link := U.button(T.rule_name(key), func():
				_from_contents = true
				_rule_index = index
				_rule_menu = false
				_rules(), 20, true)
			link.alignment = HORIZONTAL_ALIGNMENT_LEFT
			link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			for mode in ["normal","hover","pressed"]:
				link.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
			link.add_theme_constant_override("outline_size", 0)
			link.add_theme_color_override("font_color", U.INK)
			link.add_theme_color_override("font_hover_color", U.RUST)
			link.add_theme_color_override("font_pressed_color", U.RUST)
			row.add_child(link)
			list.add_child(row)
			row.draw.connect(func():
				row.draw_dashed_line(Vector2(0,row.size.y), row.size, Color("63331c66"), 1, 3))
		book.reset_size()
		book.position = (size - book.size) / 2
		nav = _pager(_rule_group, groups, func(n):
			_rule_group = n
			_rules())
		nav.visible = groups > 1
	else:
		var page := Fieldbook.new()
		screen.add_child(page)
		page.position = Vector2(0, 68)
		page.size = size - Vector2(0, 141)
		page.advance.connect(func():
			_read_rules[id] = true
			_rule_index = posmod(_rule_index+1,ids.size())
			_rules())
		page.setup(id, page.size)
		page.pivot_offset = Vector2(0,page.size.y/2)
		page.scale.x = 0.84
		page.modulate.a = 0.5
		var flip := page.create_tween().set_parallel(true)
		flip.tween_property(page, "scale:x", 1.0, 0.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		flip.tween_property(page, "modulate:a", 1.0, 0.16)
		nav = _pager(_rule_index, ids.size(), func(n):
			_rule_index = n
			_rules())
	screen.add_child(nav)
	nav.position = Vector2(0, size.y - 63)
	nav.size = Vector2(size.x, 55)

# ---------------------------------------------------------------- the road between districts

const PACT_ART := {"ember":"sc_night","mirror":"hall","bone":"sc_buyer"}

func _pact_terms(col: Control, id: String) -> void:
	var effects := {
		"ember":["stat_power","+1 сила каждый ход","+1 power each turn","stat_deck","−1 карта каждый ход","−1 card each turn"],
		"mirror":["stat_guard","До 8 защиты переходит в следующий ход","Carry up to 8 guard to the next turn","stat_power","−1 сила в первый ход","−1 power on the first turn"],
		"bone":["stat_loot","+5 урона картами по частям","+5 card damage to parts","stat_hp","−3 урона картами по телу","−3 card damage to the body"]
	}
	var terms: Array = effects[id]
	_fact(col,terms[0],"Выгода" if _ru() else "Benefit",terms[1 if _ru() else 2])
	_fact(col,terms[3],"Цена" if _ru() else "Cost",terms[4 if _ru() else 5],U.RUST)
	if id=="bone":
		col.add_child(U.hand("Ловушки действуют как обычно." if _ru() else "Traps are unchanged.",17,U.INK_SOFT))

func _pact_details() -> void:
	_modal(T.pact_name(run.pact),func(col):
		col.add_child(Panorama.new().setup(PACT_ART[run.pact],124,"До конца вылазки" if _ru() else "For this run"))
		_pact_terms(col,run.pact))

func _guest() -> void:
	U.music("village")
	var id := run.guest_offer()
	var scene: String = PACT_ART[id]
	var v := _column("res://art/bg/"+scene+".jpg",0.35,620)
	v.add_theme_constant_override("separation",10)
	_top_bar(v)
	v.add_child(Panorama.new().setup(scene,176 if size.y>800 else 110,T.pact_name(id),"До конца вылазки" if _ru() else "For this run"))
	var paper := U.sheet()
	var col := U.vbox(11)
	paper.add_child(col)
	v.add_child(paper)
	col.add_child(U.hand(T.L(T.PACT_TEXT[id][1]),22,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(U.divider(165,false))
	_pact_terms(col,id)
	var answer := func(accept: bool):
		if run.answer_guest(accept):
			U.sfx("cursed" if accept else "page")
			_route()
	v.add_child(U.seal_button("Заключить сделку" if _ru() else "Make a pact",answer.bind(true),21))
	v.add_child(U.button("Уйти без сделки" if _ru() else "Walk away",answer.bind(false),19))

const OMEN_ART := {"knell":"pogost","frost":"burelom","hunger":"sc_wolf"}

func _curse_details(id: String) -> void:
	_modal(T.omen_name(id),func(col):
		col.add_child(Panorama.new().setup(OMEN_ART[id],122,"","",Callable(),id))
		col.add_child(U.hand(T.L(T.OMEN_TEXT[id][1]),20,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		_fact(col,"stat_flame",("В конце %d-го хода" if _ru() else "End of turn %d") % B.DEADLINE,T.omen_effect(id),U.RUST)
		_fact(col,"stat_charm","Редкий оберег" if _ru() else "Rare charm","Отсеките проклятую часть до срабатывания проклятия и победите." if _ru() else "Sever the marked part before the curse strikes and win."))

func _fork() -> void:
	U.music(REGION_MUSIC[run.region()])
	var wide := size.x>=940
	var tight := size.y<810 and not wide
	var v := _column("res://art/bg/sc_road.jpg",0.48,1180 if wide else 580)
	# All three routes already have their own vivid illustrations.
	# Give the route costs and consequences a quiet reading surface.
	U.wash(screen.get_child(0),PackedColorArray([Color("21100d70"),Color("21100da8")]),PackedFloat32Array([0,1]))
	v.add_theme_constant_override("separation",7 if tight else 12)
	v.get_parent().add_theme_constant_override("margin_top",9)
	v.get_parent().add_theme_constant_override("margin_bottom",12)
	_top_bar(v)
	var destination := T.nm(D.story.regions[R.REGIONS[run.district()+1]])
	v.add_child(U.title("Развилка" if _ru() else "Crossroads",30))
	var route := U.hand(T.nm(D.story.regions[run.region()])+"   →   "+destination,18,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(route)
	var id := run.road_omen()
	var choose := func(path: String):
		if not run.travel(path):
			return
		_clue_index = 0
		_order_index = 0
		_save_run()
		if path == "ferry":
			_arrive(_route)
		else:
			if path == "detour":
				U.sfx("breath")
			_route()
	var lanes := BoxContainer.new()
	lanes.vertical = not wide
	lanes.add_theme_constant_override("separation",8 if tight else 15)
	v.add_child(lanes)
	var height := clampf((size.y-436)/3,94,196) if not wide else 222.0
	for path in ["road","ferry","detour"]:
		var panel := U.vbox(3)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lanes.add_child(panel)
		var art := Panorama.new()
		var caption := ""
		match path:
			"road":
				art.setup("sc_chapter2",height,"По большой дороге" if _ru() else "Take the high road","Встреча в пути" if _ru() else "Roadside encounter",choose.bind(path),"road",Vector2(0.5,0.56))
				caption = "Все заказы следующей волости" if _ru() else "Keep every job in the next district"
			"ferry":
				art.setup("pond",height,"Переправа" if _ru() else "Ferry","Короткий путь" if _ru() else "Shortcut",choose.bind(path),"ferry",Vector2(0.5,0.64))
				art.action.disabled = run.gold < run.ferry_price()
				if art.action.disabled:
					art.get_child(0).modulate = Color(0.64,0.64,0.64)
					art.action.add_theme_color_override("font_disabled_color",U.DIM)
				caption = "Пропустите первый заказ и его плату" if _ru() else "Skip the first job and its pay"
			"detour":
				art.setup(OMEN_ART[id],height,"На проклятую тропу" if _ru() else "Take the cursed trail","Ещё одна охота" if _ru() else "Extra hunt",choose.bind(path),id)
				caption = ("Отсеките отмеченную часть до конца %d-го хода и победите" if _ru() else "Sever the marked part by turn %d and win") % B.DEADLINE
		panel.add_child(art)
		var foot := U.hbox(7)
		panel.add_child(foot)
		var detail := U.hand(caption,18 if tight else 19,U.BONE)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if path=="detour":
			var risk := U.link(T.omen_name(id)+"  ›",_curse_details.bind(id),18)
			risk.custom_minimum_size.y = 40
			risk.alignment = HORIZONTAL_ALIGNMENT_LEFT
			foot.add_child(risk)
			var reward := U.hbox(5)
			reward.add_child(U.icon_rect("stat_charm",23))
			var rare := U.title("Редкий оберег" if _ru() else "Rare charm",17,U.GOLD)
			rare.literal = true
			reward.add_child(rare)
			reward.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			foot.add_child(reward)
			panel.add_child(detail)
		else:
			if path=="road":
				foot.custom_minimum_size.y = 34
			foot.add_child(detail)
			if path=="ferry":
				foot.add_child(_counter("coins","−%d" % run.ferry_price(),U.GOLD if not art.action.disabled else Color("ffa18d"),20))
				if art.action.disabled:
					panel.add_child(U.hand(("Не хватает %d монет" if _ru() else "Short by %d silver") % (run.ferry_price()-run.gold),17,Color("ffb29c")))

## Scene, Russian caption and English caption. Never show the outcome before a choice.
const ROAD_SCENES := {
	"cart":["sc_road_event","Опрокинутая телега","Overturned cart"],
	"pilgrim":["sc_road","Богомолка","The pilgrim"],
	"ferry":["pond","Паромщик","The ferryman"],
	"well_voice":["village","Голос из колодца","Voice in the well"],
	"fisherman":["sc_swamp","Улов рыбака","The catch"],
	"reeds":["gat","В камышах","Among the reeds"],
	"leech_woman":["sc_swamp","Старуха с пиявками","The leech keeper"],
	"drowned_bell":["pond","Утонувший колокол","Sunken bell"],
	"charcoal":["village_forest","Углежоги","Charcoal burners"],
	"hunter_grave":["pogost","Могила охотника","Hunter’s grave"],
	"woodcutter":["burelom","Дровосек","The woodsman"],
	"antlers":["forest","На поляне","The clearing"],
	"forest_child":["forest","Дитя в лесу","Child in the woods"],
	"bee_tree":["forest","Дикое дупло","Wild honey"],
	"hermit":["village_forest","Отшельник","The hermit"],
	"toll_bridge":["gat","У моста","Bridge toll"],
	"manor_ball":["hall","Ночной бал","Midnight ball"],
	"crypt_door":["chapel","Дверь склепа","The crypt"],
	"governess":["sc_chapter3","Гувернантка","The governess"],
	"estate_sale":["hall","Торги","Estate sale"],
	"gravedigger":["pogost","Могильщик","The gravedigger"],
	"portrait_sale":["sc_buyer","Старьёвщик","The peddler"],
	"blind_priest":["pogost","Слепой священник","The blind priest"],
	"buyer_road":["sc_buyer","Скупщик","The Buyer"],
	"rain":["sc_road","Ливень","Downpour"],
	"smith":["village","Кузнец","The smith"],
	"dead_horse":["sc_road_event","Без лошади","Stranded"],
	"gamblers":["sc_night","Игра в кости","A game of dice"],
	"wounded_hunter":["sc_draft","Раненый охотник","Wounded hunter"],
	"night_market":["village_manor","Ночная ярмарка","Night market"],
	"shrine":["pogost","У креста","Roadside shrine"],
	"cripple":["village","Милостыня","A little alms"],
	"old_bestiary":["sc_ignat_notes","Забытый бестиарий","Forgotten bestiary"],
	"soldiers":["sc_chapter2","Облава","The manhunt"],
	"mill_bread":["sc_lair_miller","У мельницы","At the mill"],
	"fog":["sc_uezd","В тумане","In the fog"],
	"ignat_cache":["sc_ignat_notes","Тайник Игната","Ignat’s cache"],
	"bonfire":["village_forest","Костёр ряженых","Masquerade"],
	"teacher":["sc_workshop","Старый охотник","The old hunter"],
	"seam_dream":["sc_seam","Сон о шве","A dream of stitches"]
}
const ROAD_ICONS := {"gold":"stat_coins","hp":"stat_hp","max_hp":"stat_hp","heal":"stat_hp","card":"stat_deck","remove":"stat_deck","charm":"stat_charm","trophy":"stat_loot","note":"stat_ink","learn":"stat_sight","rumor":"stat_sight","curse":"blood"}

func _road_page(outcome: bool) -> VBoxContainer:
	U.music(REGION_MUSIC[run.region()])
	var scene: Array = ROAD_SCENES.get(run.event,["sc_road","Дорога","The Road"])
	var v := _column("res://art/bg/"+scene[0]+".jpg",0.67,630)
	v.add_theme_constant_override("separation",10)
	_top_bar(v)
	var kicker := ("Итог встречи" if _ru() else "Outcome") if outcome else ("В дороге" if _ru() else "On the road")
	var theme_id := "ferry" if run.event=="ferry" else ""
	# the scene is the event: let it breathe, and keep tutorial notes off it
	var pano: Control = Panorama.new().setup(scene[0],clampf(size.y*0.33,150,330),scene[1 if _ru() else 2],kicker,Callable(),theme_id)
	pano.add_to_group("coach_avoid")
	v.add_child(pano)
	return v

func _road() -> void:
	_tips.call_deferred("road")
	var ev: Dictionary = D.events[run.event]
	var v := _road_page(false)
	_sheet_note(v,T.nm(ev),22)
	for i in ev.choices.size():
		var c: Dictionary = ev.choices[i]
		var b := U.button(T.nm(c), func():
			var note_count: int = M.d.notes.size()
			var lines: Array = run.choose(i)
			if M.d.notes.size() > note_count:
				lines.append(D.story.notes[int(M.d.notes[-1])])
			U.sfx("page")
			_save_run()
			_road_result(lines), 20)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for effect in c.fx:
			if ROAD_ICONS.has(effect):
				b.icon = U.icon(ROAD_ICONS[effect])
				b.add_theme_constant_override("icon_max_width",27)
				break
		b.disabled = not run.can_choose(i)
		v.add_child(b)

func _road_result(lines: Array) -> void:
	_show(func():
		var v := _road_page(true)
		var pan := U.sheet()
		var col := U.vbox(8)
		pan.add_child(col)
		v.add_child(pan)
		if run.road_outcome.has("choice"):
			var choice: Dictionary = D.events[run.event].choices[int(run.road_outcome.choice)]
			col.add_child(U.hand(T.nm(choice),21,U.RUST,HORIZONTAL_ALIGNMENT_CENTER))
			col.add_child(U.divider(155,false))
		var failed: bool = run.road_outcome.get("failed",false)
		var glyph := "stat_sight"
		for effect in run.road_outcome.get("effects",[]):
			if ROAD_ICONS.has(effect):
				glyph = ROAD_ICONS[effect]
				break
		if lines.is_empty():
			col.add_child(U.hand("Дорога идёт дальше." if _ru() else "The road goes on.",21,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		for i in lines.size():
			var message := T.L(lines[i])
			if i==int(failed):
				_fact(col,glyph,message,"",U.RUST if failed or message.begins_with("-") else U.TEAL)
			else:
				col.add_child(U.hand(message,20,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(U.seal_button(T.t("next"), _road_done, 22)))

func _road_done() -> void:
	run.advance()
	_save_run()
	if run.node() == "board":
		_arrive(_route)
	else:
		_route()

# ---------------------------------------------------------------- the ending

func _ending() -> void:
	U.music("ending")
	_show(func():
		var v := _column("res://art/bg/sc_draft.jpg", 0.35, 640, Vector2(0.2, 0.8))
		v.add_theme_constant_override("separation",9)
		v.add_child(U.title("Последняя часть" if _ru() else "The last part",30))
		v.add_child(U.hand(T.L(D.story.ending_q),21,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
		var opts: Dictionary = D.story.ending_opts
		for k in ["give", "burn", "take", "none"]:
			if k == "give" and run.trophies.is_empty():
				continue
			if k == "none" and (run.sold_run > 0 or int(M.d.get("sold_total", 0)) > 0):
				continue
			var decision := Panorama.new().setup("sc_end_"+k,clampf((size.y-190)/4,90,178),T.L(opts[k]),"",func():
				_modal(T.L(opts[k]),func(col):
					var image := U.image("res://art/bg/sc_end_%s.jpg" % k,Vector2(0,185))
					image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
					col.add_child(image)
					col.add_child(U.hand("Это решение завершит историю." if _ru() else "This choice will end the story.",20,U.INK,HORIZONTAL_ALIGNMENT_CENTER))
					col.add_child(U.seal_button("Подтвердить" if _ru() else "Confirm",_end_with.bind(k),20))))
			v.add_child(decision))

func _end_with(k: String) -> void:
	U.music("ending")
	var en: Array = M.d.get("endings", [])
	if not k in en:
		en.append(k)
	M.d.endings = en
	M.save()
	story(D.story.endings[k] + [D.story.workshop], func(): _show(_wall))

# ---------------------------------------------------------------- the trophy wall / the workshop

func _wall() -> void:
	var ws: bool = not M.d.get("endings", []).is_empty()
	var v := _column("res://art/bg/%s.jpg" % ("sc_end_take" if ws else "board"), 0.36, 920)
	_h1(v, ("Мастерская" if ws else "Стена трофеев") if _ru() else ("The Workshop" if ws else "Trophy Wall"))
	var beaten: Array = M.d.get("beaten", [])
	v.add_child(U.title(("Великие звери · %d из %d" if _ru() else "Great beasts · %d of %d") % [beaten.size(), D.bosses.size()], 22, U.GOLD))
	var gallery := HFlowContainer.new()
	gallery.alignment = FlowContainer.ALIGNMENT_CENTER
	gallery.add_theme_constant_override("h_separation",12)
	v.add_child(gallery)
	for b in beaten:
		var boss: Dictionary = D.bosses[b]
		var path := U.family_portrait(boss.body)
		var frame := U.vbox(5)
		frame.add_child(Laurel.new().setup(U.tex(path),120))
		frame.add_child(U.hand(T.nm(boss),20,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
		gallery.add_child(frame)
		_info_tap(frame,_enlarge_portrait.bind(T.nm(boss),path))
	if not beaten.is_empty():
		v.add_child(U.divider(248))
	if ws:
		var en := []
		for e in M.d.endings:
			en.append(T.L(D.story.ending_opts[e]))
		v.add_child(U.hand(("Концовки: %s" if _ru() else "Endings: %s") % ", ".join(en), 19, U.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 14)
	v.add_child(flow)
	var wall: Array = M.d.get("wall", [])
	for i in range(wall.size() - 1, -1, -1):
		var t: Array = wall[i]
		if not D.families.has(t[0]) or not D.families[t[0]].parts.has(t[1]):
			continue
		var box := U.vbox(2)
		var hook := U.image("res://art/ui/hook.png", Vector2(26, 26))
		box.add_child(hook)
		var pic := _part_pic(t[0], t[1], 108 if portrait else 132)
		pic.rotation_degrees = [-4.0, 3.0, -2.0, 5.0][i % 4]
		box.add_child(pic)
		var nm := T.nm(D.families[t[0]].parts[t[1]])
		if str(t[2]) != "":
			nm += " · " + T.nm(D.bosses[t[2]])
		var plaque := U.shade()
		var l := U.hand(nm, 17, U.GOLD if i == wall.size()-1 else U.BONE, HORIZONTAL_ALIGNMENT_CENTER)
		l.custom_minimum_size.x = 124
		plaque.add_child(l)
		box.add_child(plaque)
		flow.add_child(box)
		_info_tap(box,_trophy_info.bind(t[0],t[1]))
	if not wall.is_empty():
		for j in maxi(0, (2 if portrait else 4) - flow.get_child_count()):
			var empty := U.image("res://art/ui/hook.png",Vector2(144,44))
			empty.modulate.a = 0.55
			flow.add_child(empty)
	if wall.is_empty():
		if beaten.is_empty():
			v.add_child(Laurel.new().setup(U.icon("stat_loot"),164))
		v.add_child(U.hand("Здесь появятся трофеи, которые вы сохраните до конца вылазки." if _ru() else "Trophies kept until the end of a run will hang here.", 22, U.BONE, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(U.button(T.t("back"), hub, 20))
