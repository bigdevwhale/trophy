extends SceneTree
## Walks the vertical slice by itself and saves screenshots into build/screens/<orientation>/.
##   TROPHY_NOSAVE=1 godot --path . --resolution 1280x720 -s tests/screens.gd
##   TROPHY_SHOTS=portrait TROPHY_NOSAVE=1 godot --path . --resolution 540x1170 -s tests/screens.gd
## The fights are played by the cautious bot; the point is to see every screen, not to win.

const D = preload("res://game/data.gd")
const R = preload("res://game/run.gd")
const T = preload("res://game/texts.gd")
const M = preload("res://game/meta.gd")
const Bot = preload("res://game/bot.gd")

var main
var n := 0
var dir := ""

func _initialize() -> void:
	var tall := OS.get_environment("TROPHY_SHOTS") == "portrait"
	dir = "res://build/screens/%s/" % ("portrait" if tall else "landscape")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(ProjectSettings.globalize_path(dir)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir) + f)
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	go.call_deferred()

func frames(k := 3) -> void:
	for i in k:
		await process_frame

func shot(name: String) -> void:
	await frames(5)
	await RenderingServer.frame_post_draw
	n += 1
	root.get_texture().get_image().save_png(dir + "%02d-%s.png" % [n, name])
	print("shot ", name)
	audit(name)

## Text that is cut short or lies off the screen is reported as "CLIP <shot>: <text>".
## Labels in a scroll box, under a dimming coach sheet or hidden behind a panel are not checked.
func audit(name: String) -> void:
	var view := Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size))
	for l in labels(root, []):
		var t: String = l.get_parsed_text() if l is RichTextLabel else l.text
		t = t.strip_edges()
		if t == "" or _in_scroll(l):
			continue
		var r: Rect2 = l.get_global_rect()
		var why := ""
		if r.size.x > 4 and not view.grow(2).encloses(r):
			why = "off screen"
		elif l is Label:
			var lines: int = l.get_line_count()
			if l.max_lines_visible > 0 and lines > l.max_lines_visible:
				why = "%d lines of %d" % [lines, l.max_lines_visible]
			elif l.autowrap_mode == TextServer.AUTOWRAP_OFF and (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
				var f: Font = l.get_theme_font("font")
				var fs: int = l.get_theme_font_size("font_size")
				if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x + 2:
					why = "too wide"
		if why != "":
			print("CLIP %s: %s (%s)" % [name, t.substr(0, 50).replace("\n", " "), why])

func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

func labels(node: Node, out: Array) -> Array:
	for c in node.get_children():
		if (c is Label or c is RichTextLabel) and c.is_visible_in_tree():
			out.append(c)
		labels(c, out)
	return out

func buttons(node: Node, out: Array) -> Array:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree():
			out.append(c)
		buttons(c, out)
	return out

func press(fragment: String) -> bool:
	for b in buttons(root, []):
		if fragment in b.text.replace("\n", " ") and not b.disabled:
			b.pressed.emit()
			await frames(3)
			return true
	return false

func next_sheets(k: int) -> void:
	for i in k:
		if not await press("Дальше"):
			return

func bot_fight(shots := true) -> void:
	var bv = main.bview
	var b = bv.b
	if shots:
		await shot("fight-start")
	# one hand by hand: select the first playable card and a target through the view
	var played := false
	for i in b.hand.size():
		for t in b.targets_for(b.hand[i]):
			if t >= 0 and b.can_play(i, t):
				while bv.coach.busy():
					bv.coach.next()
				bv._on_pick(bv.hand_box.get_child(i))
				assert(bv._sel == i)
				if shots:
					await shot("fight-card-selected")
				bv._on_target(t)
				played = true
				break
		if played:
			break
	if shots:
		await shot("fight-after-hit")
	var guard := 0
	while b.result == "" and guard < 40:
		guard += 1
		Bot.play_turn(b, "cautious")
		bv._drain_events()
		bv._sync()
		if guard == 2 and shots:
			await shot("fight-turn3")
	bv._check_end()
	await frames(10)
	if shots:
		await shot("fight-end")
	await press("К Скупщику" if bv.opts.get("tutorial",false) else "Дальше")
	await frames(3)

func check_pack_bounds() -> void:
	var view: Rect2 = main.get_global_rect()
	for node in main.screen.find_children("*", "Control", true, false):
		if node is Label or node is Button or node.get_script() == preload("res://game/card.gd"):
			if node.is_visible_in_tree() and not view.grow(2).encloses(node.get_global_rect()):
				push_error("CLIP prologue pack: " + str(node.get_path()))

func go() -> void:
	M.d.lang = "ru"
	await frames(5)
	await shot("title")
	# the prologue
	main.prologue()
	await shot("prologue-road")
	await next_sheets(1)
	await shot("prologue-driver")
	await next_sheets(1)
	await shot("prologue-trail")
	await press("Колодец")
	await shot("prologue-clue")
	await press("Утопленники")
	await press("Собирать")
	await shot("prologue-pack")
	check_pack_bounds()
	# The general audit skips scrollers. Check the actual card bounds here.
	var salt = null
	for node in main.screen.find_children("*", "Control", true, false):
		if node.get_script() == preload("res://game/card.gd") and node.id == "sol":
			salt = node
	assert(salt != null)
	salt.picked.emit(salt)
	await shot("prologue-packed")
	check_pack_bounds()
	await press("В бой")
	await bot_fight()
	await shot("prologue-buyer-sheet")
	await next_sheets(1)
	await shot("prologue-buyer")
	await press("Продать")
	await next_sheets(2)
	await press("В приказную избу")
	await shot("hub")
	main._show(main._classes)
	await shot("classes")
	main._start_run("execut")
	await shot("arrive")
	await next_sheets(1)
	await shot("board")
	await press("Взять")
	await shot("trail")
	for i in 2:
		for t in main.run.order.trail.size():
			if not main.run.order.trail[t].visited and main.run.order.trail[t].place != "":
				main.run.visit(t)
				break
	main._trail()
	await shot("trail-visited")
	main._show(main._pack)
	await shot("pack")
	# filters over the arsenal, then the swap grid and the side-by-side comparison
	main.run.order.manual_pack = true
	main._pack_zone = "arsenal"
	main._pack()
	await shot("pack-arsenal")
	main._pack_kind = "attack"
	main._pack()
	await shot("pack-filter")
	main._pack_kind = ""
	var incoming: String = main.run.arsenal.filter(func(id): return not id in main.run.bag)[0] if main.run.arsenal.any(func(id): return not id in main.run.bag) else main.run.arsenal[0]
	main._swap_card(incoming)
	await shot("pack-swap")
	main._compare_cards(incoming, main.run.bag[0], "bag")
	await shot("pack-compare")
	main._close_modal()
	main._pack_zone = "bag"
	main.run.order.erase("manual_pack")
	main._fight()
	await bot_fight()
	await shot("reward")
	# the village
	main.run.step = 4
	main.run.trophies.append({"fam": "wolf", "pid": "jaw", "brand": "alien"})
	main.run.gold = 80
	main._route()
	await shot("village")
	main._open = "buyer"
	main._village()
	await shot("village-buyer")
	main._open = "shop"
	main._village()
	await shot("village-shop")
	main._open = ""
	# a monster with a foreign part and silhouettes, in the black forest
	main.run.step = 6
	main.run.hunts = 2
	main.run.make_orders()
	main.run.take_order(0)
	main.run.order.place = "forest"
	main._show(main._pack)
	await shot("pack-no-clues")
	main._fight()
	await bot_fight(false)
	await shot("reward-2")
	# the great beast
	main.run.step = 8
	main.run.rumors = ["mi_stone", "dr_arms"]
	main._route()
	await shot("lair")
	await next_sheets(1)
	await shot("pack-boss")
	main._fight()
	await shot("boss-start")
	var b = main.bview.b
	for k in 3:
		if b.result == "":
			Bot.play_turn(b, "cautious")
	main.bview._drain_events()
	main.bview._sync()
	await shot("boss-water")
	main._show(main._bestiary)
	await shot("bestiary")
	main._show(main._rules)
	await shot("rules")
	main.story([D.story.death], func(): pass)
	await shot("death")
	await full_game()
	print("done")
	quit()

## The full game: later runs with every district, the road, other beasts, the wall and the ending.
func full_game() -> void:
	M.d.runs = 4
	M.d.wins = 2
	M.d.beaten = ["miller", "vozhak", "matka"]
	M.d.years = 3
	M.d.wall = [["drowned", "arms", "miller"], ["wolf", "jaw", ""], ["leshy", "horns", "vozhak"], ["upyr", "wings", ""], ["imp", "seal", ""]]
	M.d.chapter_seen = 3
	main._show(main._classes)
	await shot("classes-full")
	main.run = R.new()
	main.run.start("inq", 4242, 1)
	main.run.charms = ["rowan", "salt_pouch", "ignat_flask"]
	main.run.step = 5
	main.run.event = "hunter_grave"
	main._route()
	await shot("road")
	await press(T.nm(D.events.hunter_grave.choices[1]))
	await shot("road-result")
	main.run.step = 6
	main.run.hunts = 2
	main.run.make_orders()
	main._route()
	await shot("board-forest")
	main.run.take_order(0)
	main.run.order.place = "burelom"
	main.run.advance()
	main._route()
	await shot("trail-forest")
	main._show(main._pack)
	await shot("pack-forest")
	main._fight()
	await bot_fight(false)
	await shot("fight-forest-end")
	main.run.step = 10
	main._route()
	await shot("village-forest")
	main.run.step = 12
	main.run.hunts = 4
	main.run.make_orders()
	main.run.take_order(1)
	main.run.order.place = "hall"
	main.run.step = 13
	main._route()
	await shot("trail-manor")
	main._show(main._pack)
	main._fight()
	await shot("fight-manor")
	main.run.step = 18
	main._route()
	await shot("village-manor")
	main.run.boss = "barynya"
	main.run.step = 19
	main._route()
	await shot("lair-barynya")
	await next_sheets(1)
	main._fight()
	await shot("boss-barynya")
	main._show(main._wall)
	await shot("wall")
	main.run.trophies = [{"fam": "spirit", "pid": "mirror", "brand": ""}]
	main._ending()
	await shot("ending-choice")
	main._show(main._bestiary)
	await shot("bestiary-full")
