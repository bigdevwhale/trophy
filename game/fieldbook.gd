extends Control
signal advance
## Illustrated examples are isolated from the real run and the bestiary.
const U = preload("res://game/ui.gd")
const T = preload("res://game/texts.gd")
const M = preload("res://game/meta.gd")
const Card = preload("res://game/card.gd")
const BASIC := ["weak", "hit_part", "trophy", "trail", "pack", "reserve"]
# Subject, card, situation and consequence in each language.
const EXAMPLES := {
	"rally": ["drowned","sol","В начале хода 9 из 30 здоровья. Вы сыграли «Уклон».","Соль по рукам даёт второе дыхание. Следующий удар в тело удвоится.","You began at 9 of 30 HP and played Sidestep.","Salt on the Arms triggers Second Wind. Your next body hit doubles."],
	"weak": ["drowned","sol","Соль против утопленника","5 + 3 за слабость  →  8 урона","Salt against a drowned one","5 + 3 for weakness  →  8 damage"],
	"hit_part": ["drowned","udar","Руки готовят удар на 4","Прочность рук 12 → 6. Они ещё ударят.","Arms prepare a hit for 4","Arms 12 → 6. They still strike."],
	"trophy": ["drowned","tesak","У рук осталось 10 прочности","Руки отрублены. Трофей ваш!","Arms have 10 strength left","Arms severed. The trophy is yours!"],
	"foreign": ["drowned","fakel","Огонь против утопленника","Урона нет. Свирепость +1","Fire against a drowned one","No damage. Ferocity +1"],
	"trail": ["drowned","sol","У колодца мокрые следы","Похоже на утопленника. Берите соль.","Wet footprints by the well","Likely a drowned one. Bring salt."],
	"pack": ["wolf","bolt","След ведёт к оборотню","Возьмите в сумку серебро.","A werewolf is near","Pack silver for the hunt."],
	"reserve": ["wolf","bolt","В руке нет серебра","Достаньте болт из запаса.","No silver in your hand","Draw a bolt from the reserve."],
	"execut": ["drowned","tesak","Палач бьёт на 10. У части осталось 6.","Часть отрублена. В тело уйдёт 4.","Executioner hits for 10. Part has 6 left.","Part severed. Body takes 4."],
	"alch": ["drowned","sol","На части уже есть железо","Добавьте соль. Реакция нанесёт ещё 9.","Iron has already struck this part","Salt triggers 9 extra damage."],
	"trap": ["drowned","kapkan","Руки с 9 прочности собираются бить","Капкан отрубает руки до удара.","Arms with 9 strength prepare to hit","The trap severs them before they strike."],
	"ferocity": ["drowned","tesak","Лёгкие бьют на 5","Отрубите руки. Лёгкие ударят на 6.","Lungs strike for 5","Cut off the Arms. Lungs now hit for 6."],
	"bleed": ["drowned","tesak","У зверя отрублены две части","Конец хода  →  тело теряет 6","Two parts have been severed","End turn  →  body loses 6"],
	"natisk": ["drowned","udar","Первый удар в тело на 6","Ещё два в тело  →  8 и 10","First body hit deals 6","Two more body hits  →  8 and 10"],
	"cover": ["drowned","udar","Нарост прикрывает руки","Вместо 6 урона пройдёт 3.","Shells cover the Arms","Only 3 of 6 damage gets through."],
	"silhouette": ["drowned","udar","Прочность 12. Удар неизвестен.","Зверь ходит. Это руки!","Strength 12. Unknown attack.","The beast acts. Arms revealed!"],
	"alien_part": ["drowned","bolt","У утопленника волчья челюсть","Серебро бьёт по челюсти на 3 сильнее.","A drowned one with a wolf jaw","Silver hits the jaw for 3 extra."],
	"agony": ["drowned","uklon","Две части отрублены. Осталось тело.","Тело бьёт на 8 + 2. Защититесь!","Both parts severed. Only the body remains.","Body strikes for 8 + 2. Guard!"],
	"regrow": ["wolf","bolt","У оборотня отрублена челюсть","Три хода спустя челюсть снова на месте.","The wolf lost its jaw","Three turns later the jaw is back."],
	"curse": ["witch","porcha","Порча осталась в руке","Конец хода  →  здоровье −2","A Hex stays in your hand","End turn  →  lose 2 health"],
	"drain": ["upyr","uklon","Упырь бьёт на 8. Защита 5.","Вы теряете 3. Упырь лечится на 3.","An upyr hits for 8. Guard 5.","You lose 3. The upyr heals 3."],
	"anchors": ["spirit","udar","У духа остался один якорь","Удар в тело не пройдёт.","The spirit has one anchor left","The body takes no damage."],
	"grow": ["leshy","fakel","Леший пережил ход","Его части стали прочнее.","The leshy survived the turn","Its parts grow stronger."],
	"postmortem": ["dead","tesak","Мертвяку отрубили часть","Она успеет ударить ещё раз.","A part is cut off an undead beast","It strikes once more."],
	"brood": ["swarm","fakel","Гнездо лишилось части","Через два хода часть вернулась.","The swarm lost a part","Two turns later it grows back."],
	"lie": ["changeling","uklon","На табличке обещан слабый удар","Подменыш обманул. Оставьте запас защиты.","The plaque promises a weak hit","A lie. Keep extra guard."],
	"deal": ["imp","dogovor","Договор стоит 0 свечей","Сейчас 9 урона. Позже придётся платить.","Contract costs no candles","Deal 9 now. Pay later."],
	"toll": ["zvonar","uklon","Колокол цел. Сыграно две карты.","Третья карта  →  набат сквозь защиту","The bell is whole. Two cards played.","Third card  →  toll bypasses guard"],
	"blood": ["drowned","krov_udar","У заклинателя одна свеча","За вторую он отдаст 2 здоровья.","The Conjurer has one candle","Pay 2 health for the second candle."],
	"prayer": ["spirit","molitva","Тело духа защищает якорь","Молитва проходит сквозь защиту.","An anchor protects the spirit","Prayer bypasses its protection."],
	"knock": ["drowned","uklon","Зверь атакует на 12. Защита 5.","Пройдёт 7. Все карты останутся в руке.","Attack 12. Guard 5.","Only 7 gets through. No card lost."],
	"flee": ["wolf","udar","За зверя обещали 30 серебра","Он ушёл. Получите 15.","The order pays 30 silver","It escaped. Collect 15."],
	"village": ["drowned","tesak","После охоты остались раны","Зайдите к знахарке до нового заказа.","Wounded after a hunt","Visit the healer before your next order."],
	"water": ["miller","sol","Соль лежит с краю руки","Сыграйте её, пока не затопило.","Salt is at the edge of your hand","Use it before the water rises."],
	"brand": ["wolf","bolt","Вы продали волчью челюсть","Увидите клеймо — узнаете свой трофей.","You sold a wolf jaw","Your brand will identify it later."]
}

const QUIZ := {
	"weak": ["Сколько урона нанесёт соль?", "How much damage will salt deal?", "5", "8", 1],
	"hit_part": ["Руки ещё ударят?", "Will the Arms still attack?", "Да", "Нет", 0],
	"trophy": ["Что даст трофей?", "How do you earn a trophy?", "Удар в тело", "Отсечь руки", 1],
	"trail": ["Что взять к колодцу?", "What should you take to the well?", "Соль", "Серебро", 0],
	"pack": ["Что взять на оборотня?", "What works on a werewolf?", "Соль", "Серебро", 1],
	"reserve": ["Где взять болт в бою?", "Where can you draw a bolt?", "Запас", "Лавка", 0],
}
const ANSWER_EN := {"Да":"Yes","Нет":"No","Удар в тело":"Hit body","Отсечь руки":"Sever Arms","Соль":"Salt","Серебро":"Silver","Запас":"Reserve","Лавка":"Shop"}
var arrow := Vector2.ZERO

func _draw() -> void:
	var book := Rect2(Vector2(-12, -6), size + Vector2(18, 18))
	draw_style_box(U.Binding.new("book"), book)
	if arrow != Vector2.ZERO:
		var tip := arrow + Vector2(14,-2)
		draw_line(arrow - Vector2(13,-3),tip,U.RUST,1.7,true)
		draw_line(tip,tip + Vector2(-9,-5),U.RUST,2,true)
		draw_line(tip,tip + Vector2(-7,7),U.RUST,2,true)

func setup(id: String, area: Vector2) -> void:
	var ru := M.lang() == "ru"
	var ex: Array = EXAMPLES[id]
	var slot := 2 if ru else 4
	var tall := area.y > area.x
	var sheet := U.sheet()
	add_child(sheet)
	var compact := tall and area.y < 680
	var blank := StyleBoxEmpty.new()
	blank.content_margin_top = 12
	blank.content_margin_bottom = 30 if compact else 65
	blank.content_margin_left = 40
	blank.content_margin_right = 28
	sheet.add_theme_stylebox_override("panel", blank)
	var col := U.vbox(3 if compact else 8)
	sheet.add_child(col)
	var title := U.title(T.rule_name(id), 26 if tall else 29, U.RUST)
	col.add_child(title)
	if not compact:
		col.add_child(U.divider(200, false))
	var copy := U.hand(T.rule_text(id), 18 if compact else 22, U.INK, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(copy)
	var w := minf(area.x - 36, 510) if tall else minf(area.x * 0.49, 520)
	copy.custom_minimum_size.x = w - 68
	copy.size.x = w - 68
	if M.d.rules.has(id) and str(M.d.rules[id]) != "":
		var note := U.hand(("Впервые · " if ru else "First seen · ") + str(M.d.rules[id]), 17, U.RUST, HORIZONTAL_ALIGNMENT_CENTER)
		note.custom_minimum_size = Vector2(w - 68, 23)
		note.size.x = w - 68
		note.max_lines_visible = 2
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(note)
	sheet.custom_minimum_size.x = w
	sheet.modulate.a = 0
	sheet.size = Vector2(w, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	sheet.reset_size()
	sheet.modulate.a = 1
	var h := sheet.size.y
	sheet.position = Vector2((area.x - w) / 2, area.y - h) if tall else Vector2(area.x - w - 116, (area.y - h) / 2)
	var scene := Vector2(area.x, area.y - h - 4) if tall else Vector2(area.x - w - 116, area.y)
	var stage := maxf(54, scene.y - (169 if tall else 220))
	# Show the beast as the hunter meets it in battle, falling back to the old standing figure.
	var art := "res://art/combat/%s.png" % ex[0]
	if not ResourceLoader.exists(art):
		art = "res://art/bodies/%s.png" % ex[0]
	var beast := U.image(art, Vector2(scene.x * 0.51, stage))
	beast.position = Vector2(scene.x * (0.4 if tall else 0.48), 26)
	if id == "silhouette":
		beast.modulate = Color(0.06, 0.05, 0.05)
	add_child(beast)
	var short := {"kapkan": ["До удара", "Before hit"], "porcha": ["−2", "−2"], "dogovor": ["Долг 3", "Debt 3"], "molitva": ["+3 × вера", "+3 × faith"]}
	var caption: String = short[ex[1]][0 if ru else 1] if short.has(ex[1]) else ""
	var card := Card.new().setup(ex[1], minf(138, minf(scene.x * 0.29, stage * 0.64)), -1, caption)
	card.position = Vector2(scene.x * (0.16 if tall else 0.26), 26 + (stage - card.size.y) * 0.5)
	card.rotation_degrees = -4
	card.draggable = false
	add_child(card)
	arrow = Vector2(card.position.x + card.size.x + 21, stage/2 + 26)
	queue_redraw()
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(strip)
	strip.position = Vector2(50 if tall else 134, stage + 29)
	strip.size = Vector2(scene.x - (86 if tall else 170), 74)
	var label := U.hand(ex[slot], 19, U.INK, HORIZONTAL_ALIGNMENT_CENTER)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	strip.add_child(label)
	var action := U.seal_button("Показать пример" if ru else "Show example", func(): pass, 19)
	action.name = "Example"
	add_child(action)
	action.size = Vector2(minf(320, scene.x - 86), 52)
	action.position = Vector2((scene.x - action.size.x) / 2 + (6 if tall else 48), stage + 108)
	var number: String = {"weak":"−8", "hit_part":"−6", "trophy":"−10", "foreign":"0", "cover":"−3", "bleed":"−6", "trap":"−9", "alch":"+9", "anchors":"0", "natisk":"−10"}.get(id, "")
	var hit := U.title(number, 42, Color("ffe6ad"))
	hit.add_theme_constant_override("outline_size", 7)
	hit.add_theme_color_override("font_outline_color", Color("521710"))
	hit.modulate.a = 0
	add_child(hit)
	var solved := [false]
	var demo := func():
		if action.disabled:
			return
		action.disabled = true
		label.text = ex[slot]
		label.add_theme_color_override("font_color", U.INK)
		if id == "silhouette":
			beast.modulate = Color(0.06, 0.05, 0.05)
		var home := card.position
		var tw := create_tween()
		tw.tween_property(card, "position", home + Vector2(scene.x * 0.22, -8), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			U.sfx("hit" if number != "" else "page")
			if number != "":
				hit.position = Vector2(scene.x * 0.65, stage * 0.44)
				hit.modulate.a = 1
				var fly := hit.create_tween().set_parallel(true)
				fly.tween_property(hit, "position:y", stage * 0.14, 0.75)
				fly.tween_property(hit, "modulate:a", 0.0, 0.24).set_delay(0.51)
			beast.modulate = Color(1.6, 1.28, 0.86)
			label.text = ex[slot + 1]
			label.add_theme_color_override("font_color", U.RUST))
		tw.tween_property(beast, "modulate", Color.WHITE, 0.32)
		tw.parallel().tween_property(card, "position", home, 0.32)
		tw.tween_callback(func():
			action.disabled = false
			action.text = ("Дальше  →" if ru else "Next  →") if solved[0] else ("Ещё раз" if ru else "Replay"))
	if QUIZ.has(id):
		var q: Array = QUIZ[id]
		var answers := U.hbox(5)
		answers.position = action.position
		answers.size = action.size
		answers.hide()
		add_child(answers)
		var question := func():
			if solved[0]:
				advance.emit()
				return
			if action.disabled:
				return
			label.text = q[0 if ru else 1]
			action.hide()
			answers.show()
		for i in 2:
			var answer: String = q[2+i]
			var choose := func():
				if i != q[4]:
					label.text = "Попробуйте ещё раз" if ru else "Try again"
					return
				solved[0] = true
				answers.hide()
				action.show()
				demo.call()
			answers.add_child(U.button(answer if ru else ANSWER_EN.get(answer,answer), choose,17,true))
		card.picked.connect(func(_card):
			answers.hide()
			action.show()
			demo.call())
		action.text = "Проверить себя" if ru else "Try it"
		action.pressed.connect(question)
	else:
		action.pressed.connect(demo)
		card.picked.connect(func(_card): demo.call())
