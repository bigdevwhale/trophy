extends "res://tests/wilds.gd"
## Rendered copy and real GUI touches, including inside interactive controls.
const U = preload("res://game/ui.gd")
const G = preload("res://game/glossary.gd")
var actions := 0

func tap(at: Vector2, touch := false) -> void:
	for down in [true,false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.position = at
			finger.pressed = down
			root.push_input(finger,true)
		else:
			var event := InputEventMouseButton.new()
			event.position = at
			event.global_position = at
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.button_mask = 1 if down else 0
			root.push_input(event,true)

func icon(node: Node,key: String) -> Control:
	for n in node.find_children("*","TextureRect",true,false):
		if n.get_meta("inline_term","")==key and n.is_visible_in_tree():
			return n
	return null

func definition(node: Node,key: String,touch := false) -> void:
	var g := icon(node,key)
	check(g!=null,"missing "+key)
	if not g:
		return
	var parent := g.get_parent()
	while parent and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent:
		parent.ensure_control_visible(g)
		await settle()
	tap(g.get_global_rect().get_center(),touch)
	await settle("term-"+key)
	check(is_instance_valid(main._term_tip) and main._term_tip.get_meta("definition")==key,"tap "+key)
	if is_instance_valid(main._term_tip):
		var paper: Control = main._term_tip.get_child(0)
		check(main.get_global_rect().encloses(paper.get_global_rect()),"tip bounds")
		check(icon(paper,key)==null,"no recursion")
		tap(Vector2(4,4))
		await settle()
		check(not is_instance_valid(main._term_tip),"dismiss explanation")

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.explain = false
	M.d.lang = "ru"
	M.d.runs = 4
	for key in G.INFO:
		check(ResourceLoader.exists(G.path(key)),key)
		for i in [0,1]:
			check(G.matches(G.INFO[key][i]).size()==1,"term "+G.INFO[key][i])
	check(G.matches("Монетами · Защитой · здоровья · урона · броню · 2 карты").size()==6,"declensions")
	check(G.matches("Карта местности. На карте. Серебро против ведьм. Оберег у порога. Сила удара.").is_empty(),"literal phrases")
	main._tut.full = true
	main._buyer_scene(["drowned","arms"],func(): actions+=1,func(): actions+=1)
	await settle("term-buyer")
	for btn in main.screen.find_children("*","Button",true,false):
		if btn.is_visible_in_tree():
			check(main.get_global_rect().encloses(btn.get_global_rect()),"buyer button "+btn.text)
	M.d.prologue = true
	var r := R.new()
	r.start("execut",6)
	r.take_order(0)
	r.advance()
	r.order.found = ["im_tongue"]
	r.order.omen = "frost"
	r.order.monster.parts[0] = D.make_part("witch","leg",{"omen":"frost"})
	main.run = r
	main._show(main._trail)
	main._trail_notes()
	await settle("term-evidence")
	press("Осмотры и бонусы  ›")
	await settle("term-search")
	await definition(main._modal_root,"power",true)
	check(r.visited()==0 and is_instance_valid(main._modal_root),"same clue")
	main._dismiss_modal()
	await settle()
	check(is_instance_valid(main._modal_root),"back to evidence")
	main._dismiss_modal()
	main._modal("Лавка",func(col):
		col.add_child(U.button("Купить оберег за 10 монет",func(): actions+=1,19,true)))
	await settle()
	var b: Button = main._modal_root.find_children("*","Button",true,false).filter(func(n): return n.text.begins_with("Купить"))[0]
	await definition(b,"coins")
	check(actions==0,"icon never buys")
	tap(b.global_position+Vector2(22,25))
	check(actions==1,"action still works")
	main._dismiss_modal()
	main._term_info("hp","12","stat_hp")
	await settle("term-leaf")
	await definition(main._modal_root,"hp")
	check(is_instance_valid(main._modal_root),"same leaf")
	main._dismiss_modal()
	main._chain_guide()
	await settle("term-guide")
	await definition(main._modal_root,"damage")
	main._dismiss_modal()
	main._battle_screen(fight(),{"place":"pond"},func(_result):pass)
	var view = main.bview
	view.coach.stop()
	view._sync()
	await settle("term-battle")
	await definition(view,"guard",true)
	view._jline("Потеряно 3 здоровья. Осталось 2 защиты.",U.BONE,"eye")
	view._show_log()
	await settle("term-log")
	var log_text: RichTextLabel = view._log_over.find_children("*","RichTextLabel",true,false)[0]
	log_text.text = "[url=0][color=#823421]"+G.rich("Здоровье 3",21)+"[/color][/url]"
	await settle()
	tap(log_text.global_position+Vector2(10,12))
	await settle()
	check(is_instance_valid(main._term_tip) and main._term_tip.get_meta("definition")=="hp","journal icon inside a linked entry")
	main._hide_term()
	main._show(main._rules)
	await settle("term-rule")
	M.d.lang = "en"
	main._chain_guide()
	await settle("term-en")
	await definition(main._modal_root,"damage")
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
