extends SceneTree
## Run headless for the whole catalogue. TROPHY_GUIDE_SHOTS adds screenshots in a window.
const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const B = preload("res://game/battle.gd")
const T = preload("res://game/texts.gd")
const U = preload("res://game/ui.gd")
const Card = preload("res://game/card.gd")
const Leaf = preload("res://game/inspection.gd")
var main
var failed := false

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE","1")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	verify.call_deferred()

func catalogue() -> void:
	var leaf := Leaf.new()
	root.add_child(leaf)
	for lang in ["ru","en"]:
		M.d.lang = lang
		var longest := 0.0
		for id in D.cards:
			var card := Card.new().setup(id,80.0)
			var page := Leaf.card_page(card,B.WEAK)
			check(not page.rows.is_empty() and T.card_text(id)!="", "no effects " + id)
			for r in page.rows:
				check(U.icon(r.icon) != null and not r.label.is_empty(), "missing text or icon " + id)
			if id == "yad":
				check(page.rows.any(func(r): return "4 → 3 → 2 → 1" in r.body and "10" in r.body),"poison sequence")
				var plus := Leaf.card_page(card,B.WEAK,{"poison_plus":1,"coat":"iron"})
				check(plus.rows.any(func(r): return "5 → 4" in r.body and "15" in r.body),"poison bonus")
				check(plus.rows.back().icon=="iron","active coating")
				var boosted := Card.new().setup(id,80.0,-1,"",{"poison_plus":1,"coat":"iron"})
				check(boosted.get_children().any(func(node): return node is Label and node.text in ["5","Яд 5","Poison 5"]),"boosted poison on face")
				check(boosted.get_children().any(func(node): return node.get_meta("inline_term","")=="poison"),"poison icon on face")
				root.add_child(boosted)
				var poison_label := "Яд 5" if lang=="ru" else "Poison 5"
				check(boosted.get_children().any(func(node): return node is Label and node.text==poison_label),"poison value visible after layout")
				check(boosted.find_children("*","TextureRect",true,false).filter(func(node): return node.get_meta("inline_term","")=="poison").size()==1,"only one poison icon")
				check(boosted.get_children().any(func(node): return node is Label and node.text in ["Железо","Iron"]),"active coating on face")
				boosted.free()
			if id == "tr_dead_gut":
				check(not page.rows.any(func(r): return r.icon=="@vial"),"inactive area poison")
			if id=="silok":
				check(page.rows.back().icon=="iron","trap material")
				check(card._big(D.card(id),{"trap_plus":2})[0]=="5","trap bonus on face")
			if id=="br_swarm_sting":
				check(page.rows.back().icon==D.families.swarm.weak,"brew material")
			if id=="tr_drowned_tail":
				check(T.Effects.damage(D.card(id))==11,"tail damage")
			if D.card(id).has("dmg") and D.card(id).get("target","") in ["any","part","body"]:
				page.rows[0].body = "Урон по цели «Щупальца» сейчас — 12.\n" + page.rows[0].body
			leaf.data = page
			for view in [Vector2(430,740), Vector2(1280,680)]:
				leaf.fit(view)
				longest = maxf(longest,leaf.size.y)
				check(leaf.size.y<=view.y-24,"overflows %s %s %s %s" % [lang,id,view,leaf.size])
			card.free()
		print(lang, " inspected ",D.cards.size()," cards, tallest leaf ",longest)
	leaf.free()
	M.d.lang = "ru"

func shot(label: String) -> void:
	if not OS.has_environment("TROPHY_GUIDE_SHOTS"):
		return
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	var dir := "res://build/card-guide/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	root.get_texture().get_image().save_png(dir + str(root.size.x) + "-" + label + ".png")

func verify() -> void:
	await process_frame
	M.d.explain = false
	if not OS.has_environment("TROPHY_GUIDE_SHOTS"):
		catalogue()
	M.d.lang = "ru"
	var ids := ["yad","silok","stoyka","molitva","bomba","metka","zaplata","kol","dogovor","br_swarm_sting","tr_mora_knot","porcha"]
	var column = main._column("res://art/bg/desk.png",0.4,920)
	column.add_child(U.heading("Карты охотника",32))
	var grid := GridContainer.new()
	grid.columns = 3 if main.portrait else 6
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	column.add_child(grid)
	for id in ids:
		var card := Card.new().setup(id,117 if main.portrait else 138)
		grid.add_child(card)
	await shot("cards")
	for id in ["kol","silok","br_swarm_sting","molitva","porcha","tr_mora_knot"]:
		main._read_card(grid.get_child(ids.find(id)))
		await shot(id)
		main._dismiss_modal()
	var b := B.new()
	var monster := {"body":D.make_body("drowned","grown"),"parts":[D.make_part("drowned","arms"),D.make_part("drowned","lungs")]}
	b.setup({"cls":"alch","monster":monster,"bag":ids.slice(0,5),"reserve":["sol"],"place":"pond","seed":6})
	main._battle_screen(b,{"place":"pond"},func(_r): pass)
	for i in 6:
		await process_frame
	var pile = main.bview.hand_box.get_children()
	for vial in main.bview.belt_box.get_children():
		check(not vial.get_global_rect().intersects(main.bview.end_btn.get_global_rect()),"vial behind end turn")
		check(not vial.get_global_rect().intersects(main.bview.reserve_btn.get_global_rect()),"vial behind reserve")
	var poison = pile.filter(func(card): return card.id=="yad")[0]
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		poison._gui_input(click)
		if down:
			await create_timer(0.55).timeout
	check(main.bview.coach.busy() and main.bview.coach._leaf.data.title=="Яд","hold to inspect")
	check("Урон по цели" in main.bview.coach._leaf.data.rows[0].body,"live forecast alongside base damage")
	check(b.played==0 and b.hand.size()==5,"hold does not play")
	await shot("poison")
	main.bview.handle_back()
	await shot("hand")
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
