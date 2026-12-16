extends "res://tests/paths.gd"
## With --fixed-fps 60 --write-movie build/amber/deal.avi this also records the sequence.
func verify() -> void:
	await settle()
	M.load_meta()
	M.d.explain = false
	M.d.prologue = true
	M.d.runs = 4
	M.d.lang = "ru"
	var m := {"body":D.make_body("leshy","old"),"parts":[]}
	for id in ["horns","nest","bark","roots"]:
		m.parts.append(D.make_part("leshy",id))
	var deck := ["sol","uklon","fakel","metka","krug","fonar","bolt","udar","sol","uklon","udar","sol"]
	var b := B.new()
	b.setup({"cls":"trap","monster":m,"bag":deck,"draw":deck.slice(0,10),"reserve":["udar","bolt"],"hp":26,"max_hp":33,"seed":3,"place":"forest"})
	main._battle_screen(b,{"place":"forest"},func(_result):pass)
	var view = main.bview
	view.coach.stop()
	var hand: Control = view.hand_box
	check(hand.get_child_count()==5 and hand.get_child(0).has_node("CardBack"),"opening deal")
	await create_timer(0.85).timeout
	check_hand(view)
	view._on_pick(hand.get_child(2))
	await create_timer(0.66).timeout
	var hp: int = b.parts[0].hp
	view.mv.target_chosen.emit(0)
	check(b.parts[0].hp < hp and b.played==1,"one hit")
	check(view._flight.get_child_count()>0,"played card in flight")
	await create_timer(0.79).timeout
	check_hand(view)
	view._on_pick(hand.get_child(1))
	check(b.h.block>0,"guard played")
	await create_timer(0.75).timeout
	view._use_reserve()
	check(hand.get_child_count()==5 and hand.get_child(4).has_node("CardBack"),"two reserve cards")
	await create_timer(0.76).timeout
	check_hand(view)
	view._end_turn()
	check(b.turn==2 and view._flight.get_child_count()>=5,"sweep")
	await create_timer(1.25).timeout
	check_hand(view)
	var drawn: int = b.hand.size()
	view._on_pick(hand.get_child(0))
	check(b.hand.size()==drawn and hand.get_child(drawn-1).has_node("CardBack"),"lantern draw")
	await create_timer(0.75).timeout
	check_hand(view)
	# Exercise interruptions and identical cards without a waiting period.
	view._end_turn()
	view._use_reserve()
	view._layout()
	await create_timer(0.45).timeout
	check_hand(view)
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.25).timeout
	print("Card motion ", "FAILED" if failed else "OK")
	quit(1 if failed else 0)

func check_hand(view) -> void:
	check(view.hand_box.get_child_count()==view.b.hand.size(),"hand count")
	for card in view.hand_box.get_children():
		check(is_same(card.model,view.b.hand[card.index]),"card identity")
		check(not card.has_node("CardBack") and is_equal_approx(card.scale.x,1.0) and card.modulate.a==1,"settled card")
	check(view._flight.get_child_count()==0,"no lingering effects")

