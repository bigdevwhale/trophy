extends RefCounted
## One description per resolved effect. The card face uses short, the log uses
## label, and the inspection leaf also shows body and the current fight values.
const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const B = preload("res://game/battle.gd")

static func _effect(icon: String, short: String, label: String, body := "") -> Dictionary:
	return {"icon":icon, "short":short, "label":label, "body":body}

static func _material(id: String) -> String:
	return D.MAT_NAME[id][0 if M.lang() == "ru" else 1]

static func damage(d: Dictionary) -> int:
	# The hunter's Tail bonus is applied to every hit in Battle._resolve.
	return int(d.get("dmg",0)) + int(d.get("bonus_open",0))

static func guard(d: Dictionary, context: Dictionary) -> int:
	var adjust: Callable = context.get("guard_value",Callable())
	return adjust.call(int(d.block)) if adjust.is_valid() else int(d.block)

static func material_for(d: Dictionary, context: Dictionary) -> String:
	if d.has("coat"):
		return d.coat
	if d.has("trap"):
		return d.trap.get("mat","")
	if d.has("dmg") and not d.has("prayer") and context.get("coat","") != "":
		return context.coat
	return d.get("mat","")

static func poison_text(n: int) -> String:
	var ticks := PackedStringArray()
	for i in range(n,0,-1):
		ticks.append(str(i))
	var total := n * (n + 1) / 2
	return (" → ".join(ticks) + (". Всего до %d урона мимо брони." if M.lang() == "ru" else ". Up to %d damage through armour.") % total)

static func scope(d: Dictionary) -> String:
	var ru := M.lang() == "ru"
	if d.has("unplayable"):
		return "Нельзя сыграть" if ru else "Unplayable"
	if d.has("prayer"):
		return "В тело без выбора цели" if ru else "Automatically hits the body"
	match d.get("target","none"):
		"any": return "Тело или одна часть" if ru else "Body or one part"
		"part": return "Только одна часть" if ru else "One part only"
		"body": return "Только тело" if ru else "Body only"
		"all": return "Все части сразу" if ru else "All parts at once"
	return "Без выбора цели" if ru else "No target needed"

static func describe(d: Dictionary, context := {}) -> Array:
	var ru := M.lang() == "ru"
	var rows := []
	var target: String = d.get("target","none")
	var dmg := damage(d)
	var material := material_for(d,context)
	if d.has("prayer"):
		var factor := int(d.prayer)
		var formula := ("%d урона + %d за ед. веры" if ru else "%d damage + %d per faith") % [dmg,factor]
		var info := "Тратит всю веру. Снимает броню тела и обходит прикрытие." if ru else "Spends all faith. Strips body armour and bypasses cover."
		if context.has("faith"):
			info = ("При вере %d получается %d. " if ru else "At %d faith, that gives %d. ") % [context.faith,dmg + factor * int(context.faith)] + info
		rows.append(_effect("@prayer",("+%d за веру" if ru else "+%d/faith") % factor,formula,info))
	elif dmg > 0:
		var amount := ("%d урона" if ru else "%d damage") % dmg
		var hits := int(d.get("hits",1))
		if hits > 1:
			amount = ("%d удара по %d" if ru else "%d hits of %d") % [hits,dmg]
		if target == "all":
			amount += " каждой части" if ru else " to each part"
		var tag := "Урон" if ru else "Damage"
		if material != "":
			tag = _material(material).capitalize()
			amount += " · " + _material(material)
		if target == "all":
			tag = "Всем частям" if ru else "All parts"
		rows.append(_effect(material if material != "" else "@claw",tag,amount))
	if d.has("poison") and target == "part":
		# Area hits do not enter the on-hit poison branch in Battle._resolve.
		var n := int(d.poison) + int(context.get("poison_plus",0))
		var label := ("Яд %d" if ru else "Poison %d") % n
		var when := "Если удар нанёс урон, яд срабатывает в конце каждого вашего хода. " if ru else "If the hit deals damage, poison ticks at the end of each of your turns. "
		rows.append(_effect("@vial",label,label,when + poison_text(n)))
	if d.has("mark"):
		var label := ("Метка +%d" if ru else "Mark +%d") % int(d.mark)
		rows.append(_effect("brand_own",label,label,
			"Каждый удар по отмеченной части сильнее. Метки складываются. На тело не действуют." if ru else "Each hit on the marked part gains damage. Marks stack and do not affect the body."))
	if d.has("trap"):
		var tr: Dictionary = d.trap
		material = tr.get("mat","")
		var title := ("Капкан · %d урона" if ru else "Trap · %d damage") % (int(tr.dmg) + int(context.get("trap_plus",0)))
		if material != "":
			title += " · " + _material(material)
		var info := "Сработает перед следующим действием части." if ru else "Springs just before this part next acts."
		if tr.get("cancel",0):
			title += " · срыв хода" if ru else " · cancel"
			info = "До действия части нанесёт урон и сорвёт её ход." if ru else "Deals damage before the part acts and cancels that action."
		var tag := "Капкан" if ru else "Trap"
		if tr.get("cancel",0):
			tag = "Срыв хода" if ru else "Cancel"
		rows.append(_effect("@trap",tag,title,info))
	if d.has("trap_all"):
		var n := int(d.trap_all) + int(context.get("trap_plus",0))
		rows.append(_effect("@trap",("Всем %d" if ru else "All %d") % n,("Капкан на каждую часть · %d" if ru else "Trap on each part · %d") % n,
			"Каждый капкан наносит урон перед действием своей части." if ru else "Each trap deals damage just before its part acts."))
	if d.has("block"):
		var n := guard(d,context)
		var detail := "Поглощает урон. Остаток сгорает в начале вашего следующего хода." if ru else "Absorbs damage. Unused guard expires at the start of your next turn."
		if n != int(d.block):
			detail = (("Базовая защита %d. Сейчас %d. " if ru else "Base guard %d. Now %d. ") % [d.block,n]) + detail
		rows.append(_effect("@shield",("Защита %d" if ru else "Guard %d") % n,("%d защиты" if ru else "%d guard") % n,detail))
	if d.has("natisk_block"):
		var n := int(d.natisk_block)
		rows.append(_effect("@shield","Защита" if ru else "Guard",("Защита за натиск · %d + %d за шаг" if ru else "Guard · %d + %d per streak step") % [n,B.NATISK],
			"Получите защиту и сбросьте серию ударов по одной цели." if ru else "Gain guard, then reset your streak of hits on the same target."))
	if d.has("bleed_plus"):
		rows.append(_effect("@drop","Кровь +1" if ru else "Bleed +1","Кровотечение +1" if ru else "Bleeding +1",
			"Если удар нанёс урон, до конца боя тело теряет на 1 здоровье больше за каждую отсечённую часть в конце вашего хода." if ru else "If the hit deals damage, the body loses 1 extra HP per severed part at the end of your turns for this fight."))
	if d.has("faith"):
		var label := ("Вера +%d" if ru else "Faith +%d") % int(d.faith)
		rows.append(_effect("@prayer",label,label,("Усиливает молитвы. Предел веры — %d. Отсечение части сбрасывает веру." if ru else "Powers prayers. Faith caps at %d. Severing a part resets it.") % B.FAITH_CAP))
	if d.has("blood"):
		var n := int(d.blood)
		rows.append(_effect("@drop",("−%d здор." if ru else "−%d HP") % n,("Плата · %d здоровья" if ru else "Pay %d HP") % n,
			"Защита не спасает. Останется хотя бы 1 здоровье." if ru else "Bypasses guard but leaves you at least 1 HP."))
	if d.has("debt"):
		var label := ("Долг %d" if ru else "Debt %d") % int(d.debt)
		rows.append(_effect("brand_alien",label,label,
			"Если зверь умеет взыскивать долги, в свой ход он нанесёт этот урон мимо защиты. Взыскатель удваивает сумму." if ru else "A beast that collects debts deals this damage through guard on its turn. A collector doubles it."))
	if d.has("rot"):
		var n := int(d.rot)
		rows.append(_effect("@skull","Порча" if ru else "Hex",("В конце хода · −%d здоровья" if ru else "End of turn · −%d HP") % n,
			"Если карта осталась в руке, вы теряете здоровье мимо защиты. Очищение убирает порчу." if ru else "If held at turn end, you lose HP through guard. Purge removes this card."))
	if d.has("heal"):
		var n := int(d.heal)
		rows.append(_effect("@herbs",("+%d здор." if ru else "+%d HP") % n,("Лечение · +%d здоровья" if ru else "Heal · +%d HP") % n,
			"Восстанавливает здоровье до вашего максимума." if ru else "Restores health up to your maximum."))
	if d.has("energy"):
		var n := int(d.energy)
		rows.append(_effect("@fire",("+%d силы" if ru else "+%d power") % n,("+%d силы сейчас" if ru else "+%d power now") % n))
	if d.has("power_next"):
		var n := int(d.power_next)
		rows.append(_effect("@candle",("+%d позже" if ru else "+%d next turn") % n,("+%d силы в следующий ход" if ru else "+%d power next turn") % n))
	if d.has("purge"):
		rows.append(_effect("@herbs","Очищение" if ru else "Purge",("Снять порчу · до %d" if ru else "Purge up to %d hexes") % int(d.purge),
			"Сначала из руки, затем из сброса и сумки." if ru else "From your hand first, then discard and draw piles."))
	if d.has("keep_natisk"):
		rows.append(_effect("@claw","Натиск" if ru else "Streak","Сохранение натиска" if ru else "Keep onslaught",
			"Можно сменить цель без потери серии. Повторные удары по одной цели дают больше урона." if ru else "Switch targets without losing your streak. Repeated hits on one target gain damage."))
	if d.has("natisk_x2"):
		rows.append(_effect("@claw","Натиск ×2" if ru else "Streak ×2","Двойной натиск" if ru else "Double onslaught",
			"Если материал совпал со слабостью цели, бонус за серию ударов удваивается." if ru else "Matching the target’s weakness doubles the damage bonus for consecutive hits."))
	if d.has("execute"):
		rows.append(_effect("@axe","Добивание" if ru else "Overkill","Добивание" if ru else "Overkill",
			"При отсечении части лишний урон переходит на тело. У Палача этот урон удваивается." if ru else "Excess damage on a severed part hits the body. The Executioner doubles this excess."))
	if d.has("lure"):
		rows.append(_effect("@eye","Приманка" if ru else "Lure","Часть ходит следующей" if ru else "Part acts next",
			"Меняет очередь зверя. Можно подвести часть под капкан." if ru else "Changes the beast’s turn order. Use it to trigger a trap."))
	if d.has("reveal"):
		rows.append(_effect("@eye","Раскрыть" if ru else "Reveal","Раскрывает все силуэты" if ru else "Reveal all silhouettes",
			"Станут видны скрытые части зверя." if ru else "All hidden parts become visible."))
	if d.has("strip"):
		rows.append(_effect("@shield","Без брони" if ru else "Strip","Срыв брони" if ru else "Strip armour",
			"Перед нанесением урона снимает всю броню цели." if ru else "Removes the target’s armour before damage."))
	if d.has("skip") or d.has("cancel"):
		rows.append(_effect("@trap","Пропуск" if ru else "Skip","Пропуск действия" if ru else "Skip action",
			"Выбранная часть пропустит своё следующее действие. Капканы всё равно сработают." if ru else "The part skips its next action. Traps still spring."))
	if d.has("turn"):
		rows.append(_effect("@eye","В тело" if ru else "Turn","Удар по своему телу" if ru else "Turn against the beast",
			"Вместо следующего действия часть ударит по телу зверя. Если у части нет урона, она просто пропустит действие." if ru else "The part strikes the beast’s body instead of acting next time. A non-damaging part just skips its action."))
	if d.has("draw"):
		var n := int(d.draw)
		var label := ("Добор %d" if ru else "Draw %d") % n
		rows.append(_effect("satchel",label,label,"Возьмите карты из сумки в руку." if ru else "Take cards from your satchel into your hand."))
	if d.has("coat"):
		var name := _material(d.coat)
		var info := "До конца хода заменяет материал обычных атак." if ru else "Replaces the material of regular attacks this turn."
		if dmg > 0:
			info += " Действует и на этот удар." if ru else " Includes this hit."
		rows.append(_effect("@vial",name.capitalize(),("Покрытие · " if ru else "Coating · ") + name,info))
	if d.get("exhaust",0) or d.get("pool","") == "belt" or context.get("belt",false):
		rows.append(_effect("@feather","Раз за бой" if ru else "Once","Один раз за бой" if ru else "Once per fight",
			"Эта копия снова доступна в следующем бою." if ru else "This copy is available again next fight."))
	return rows
