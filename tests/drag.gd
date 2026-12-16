extends "res://tests/paths.gd"
## Deliver a drag via the viewport, including the hand rebuild when targeting starts.
func mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = 1 if down else 0
	root.push_input(e,true)

func drag(from: Vector2, to: Vector2) -> void:
	mouse(from,true)
	var before := from
	for step in range(1,9):
		var e := InputEventMouseMotion.new()
		e.position = from.lerp(to,step/8.0)
		e.relative = e.position-before
		before = e.position
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e,true)
		await process_frame
	mouse(to,false)

func verify() -> void:
	await settle()
	M.load_meta()
	M.d.explain = false
	M.d.prologue = true
	M.d.runs = 4
	var b := setup_fight(26)
	main._battle_screen(b,{"place":"pond"},func(_result):pass)
	var view = main.bview
	view.coach.stop()
	await create_timer(0.73).timeout
	var hp: int = b.parts[0].hp
	await drag(view.hand_box.get_child(1).get_global_rect().get_center(),view.mv._plaques[0].get_global_rect().get_center())
	check(b.played==1 and b.parts[0].hp<hp,"drag to target plays once")
	await create_timer(0.70).timeout
	check(view._flight.get_child_count()==0,"no drag remnants")
	for player in root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await create_timer(0.2).timeout
	print("Drag ", "FAILED" if failed else "OK")
	quit(1 if failed else 0)

