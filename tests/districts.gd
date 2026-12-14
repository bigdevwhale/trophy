extends SceneTree
## Family data, all ten local habits, order distribution, compendium and combat rendering.
const D = preload("res://game/data.gd")
const R = preload("res://game/run.gd")
const B = preload("res://game/battle.gd")
const M = preload("res://game/meta.gd")
const T = preload("res://game/texts.gd")
const Bot = preload("res://game/bot.gd")
var main
var failed := false

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE","1")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	verify.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func settle(label := "") -> void:
	for i in 8:
		await process_frame
	if not label.is_empty() and OS.has_environment("TROPHY_DISTRICT_SHOTS"):
		await RenderingServer.frame_post_draw
		var path := "res://build/districts/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
		root.get_texture().get_image().save_png(path + str(root.size.x) + "-" + label + ".png")

func check_orders(families: Array) -> void:
	var offered := {}
	M.d.runs = 4
	M.d.wins = 1
	for sd in 24:
		var r := R.new()
		r.start("execut",sd*61+3)
		for step in [0,2,6,8,12,14,16]:
			r.step = step
			r.make_orders()
			var board := {}
			for o in r.orders:
				check(not board.has(o.fam),"duplicate order " + o.fam)
				check(o.fam in R.REGION_FAMS[r.region()],"wrong region")
				check(o.free != "" and o.trail.all(func(t): return t.clue != ""),"missing clue")
				board[o.fam] = true
				offered[o.fam] = true
			r.hunts += 1
	check(offered.size() == families.size(),"reachable families " + str(offered.keys()))
	for fam in families:
		M.know_habit(fam)
	M.d.bestiary.erase("vodyanoy")
	for sd in 10:
		var r := R.new()
		r.start("execut",sd*331)
		check(r.orders.any(func(o): return o.fam == "vodyanoy"),"undiscovered family skipped")

func test_beast(fam: String):
	var m := {"body":D.make_body(fam,"grown"),"parts":[]}
	for id in D.families[fam].parts:
		m.parts.append(D.make_part(fam,id))
	var b := B.new()
	var pk := Bot.pack(D.classes.execut.arsenal,m)
	b.setup({"cls":"execut","monster":m,"bag":pk.bag,"reserve":pk.reserve,"hp":34,"place":"forest","seed":6})
	return b

func check_habits() -> void:
	var b = test_beast("rusalka")
	b.mturn = 2
	b._district_habit()
	check(b.h.draw_minus == 1,"siren song")
	b = test_beast("vodyanoy")
	b.mturn = 2
	b._district_habit()
	check(b.body.armor == 5,"tide")
	b = test_beast("bolotnik")
	b.body.hp -= 10
	b.h.power = 0
	b._district_habit()
	check(b.body.hp == b.body.max-10,"bog counterplay")
	b.h.power = 1
	b._district_habit()
	check(b.body.hp == b.body.max-6,"bog")
	b = test_beast("kikimora")
	b.played = 3
	check(b.ferocity()==1,"spindle")
	b = test_beast("shishiga")
	var predicted: int = b.intent_damage()
	b._act(0)
	check(predicted == 7 and b.h.hp == 34-predicted,"pounce forecast")
	b = test_beast("moroznik")
	b.h.block = 1
	b._blow_hunter(1,{},true)
	check(b.h.tax == 0,"frost blocked")
	b._blow_hunter(1,{},true)
	check(b.h.tax == 1,"frost")
	b = test_beast("bannik")
	b.mturn = 3
	b._district_habit()
	check(b.h.half_block == 1,"steam")
	b = test_beast("poludnitsa")
	b.turn = 3
	check(b.ferocity() == 3 and b.clone().ferocity() == 3,"noon")
	b = test_beast("mora")
	b.mturn = 2
	b.hit_part = true
	b._district_habit()
	check(b.h.lull == 0,"nightmare counterplay")
	b.hit_part = false
	b._district_habit()
	check(b.h.lull == 1,"nightmare")
	b = test_beast("domovoy")
	b.parts[1].hp -= 5
	b._cut(0)
	check(b.parts[1].hp == b.parts[1].max-2,"hearth")

func tap(item: Control) -> void:
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		item.gui_input.emit(click)

func verify() -> void:
	await settle()
	M.d.explain = false
	var families: Array = main._book_families()
	check(families.size() == 20 and D.bosses.size() == 8,"expected 20 families and 8 bosses")
	check_orders(families)
	check_habits()
	var points := {}
	for cid in D.clues.clues:
		M.d.clues[cid] = true
		for point in D.clues.clues[cid].points:
			points[point] = true
	for fam in families:
		M.know_weak(fam)
		var f: Dictionary = D.families[fam]
		check(f.parts.size()==6 and points.has("fam:"+fam),"family clues " + fam)
		check(D.rig.bodies.has(fam) and ResourceLoader.exists("res://art/bodies/"+fam+".png"),"missing body " + fam)
		check(ResourceLoader.exists("res://art/bestiary/"+fam+".png"),"missing portrait " + fam)
		for pid in f.parts:
			var id: String = fam+"_"+pid
			M.know_part(fam,pid,"act")
			check(points.has(fam+"."+pid),"missing part clue " + id)
			check(D.rig.parts.has(id),"missing rig " + id)
			var suffixes := ["_l","_r"] if D.rig.parts[id].get("pair",false) else [""]
			for suffix in suffixes:
				check(ResourceLoader.exists("res://art/parts/"+id+suffix+".png"),"missing art " + id)
			for prefix in ["tr_","br_","fg_"]:
				check(D.cards.has(prefix+id) and T.card_text(prefix+id)!="","missing trophy " + id)
		if f.get("district",false):
			var b = test_beast(fam)
			main._battle_screen(b,{"place":"forest"},func(_r): pass)
			await settle(fam)
			check(main.bview.mv._sprites.size() == 6,"sprite count " + fam)
			if fam == "bannik":
				main.bview._inspect_target(-1)
				await settle("inspect")
	main._family_index = families.find("poludnitsa")
	main._show(main._bestiary)
	await settle("book")
	var portraits = main.screen.find_children("*","TextureRect",true,false).filter(func(pic):
		return pic.texture and pic.texture.resource_path == "res://art/bestiary/poludnitsa.png")
	check(portraits.size() == 1,"family illustration")
	if portraits.size() == 1:
		tap(portraits[0])
		await settle("portrait")
		check(main._modal_root != null,"open family illustration")
		main._dismiss_modal()
	main._bestiary_part("bannik","whisk")
	await settle("part")
	main._show(main._family_gallery)
	await settle("gallery")
	var grid = main.screen.find_children("*","GridContainer",true,false)[0]
	check(grid.get_child_count() == 20,"gallery")
	check(grid.size.x <= main.size.x,"gallery width")
	tap(grid.get_child(12))
	await settle()
	check(main.current == main._bestiary and main._family_index == 12,"open family from contents")
	main._enlarge_family("witch")
	await settle("witch")
	main._dismiss_modal()
	M.d.bestiary.clear()
	main._show(main._family_gallery)
	await settle("unknown")
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.3).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
