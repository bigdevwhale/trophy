extends RefCounted
## Interface strings, rule explanations, and card / part descriptions built from their effects.

const D = preload("res://game/data.gd")
const M = preload("res://game/meta.gd")
const B = preload("res://game/battle.gd")

const JOBS := {
	"chase":[["Погоня","Chase"],["Убейте зверя за 4 хода. Потом он скроется, и вы получите полплаты.","Kill the beast in 4 turns. If it escapes, you get half pay."]],
	"watch":[["Дозор","Vigil"],["Защитите огонь 4 хода или убейте зверя. Удары растут на 2 за ход. Пропустите урон в двух ответах зверя — огонь погаснет, плата упадёт вдвое.","Defend the flame for 4 turns or kill the beast. Blows grow by 2 each turn. Take damage on two enemy turns and the flame dies for half pay."]]
}
const PACT_TEXT := {
	"ember":[["Угольное сердце","Ember Heart"],["Старуха выгребает из печи живой уголёк. «Прижми к груди. Сердце забьётся быстрее. Только имена забудешь».","An old woman lifts a live ember from the stove. “Hold it to your heart. It will beat faster. You’ll forget the names, though.”"],["Каждый ход получаете на 1 силу больше, но берёте на 1 карту меньше.","Gain 1 extra power but draw 1 fewer card every turn."]],
	"mirror":[["Мёртвое зеркало","Dead Mirror"],["В чёрном стекле ваш двойник всё ещё держит щит. «Оставь мне первый удар. Я сберегу остальное».","Your reflection still holds its shield. “Give me the first blow. I’ll keep the rest safe.”"],["Сохраняйте до 8 защиты между ходами. В первый ход каждого боя у вас на 1 силу меньше.","Keep up to 8 unused guard between turns. Start each fight with 1 less power."]],
	"bone":[["Костяной долг","Bone Debt"],["Из мешка Скупщика доносится стук. Кости просят отпустить их на охоту. «Мы знаем, где рвутся жилы».","Bones rattle in the Buyer’s sack. They beg to join your hunt. “We know where the sinews tear.”"],["Ваши карты наносят на 5 больше урона частям и на 3 меньше телу. Ловушки не меняются.","Cards deal 5 more damage to parts and 3 less to the body. Traps are unchanged."]]
}

static func job_name(id: String) -> String:
	return L(JOBS[id][0])

static func job_tip(id: String) -> String:
	return L(JOBS[id][1])

static func pact_name(id: String) -> String:
	return L(PACT_TEXT[id][0])

static func pact_tip(id: String) -> String:
	return L(PACT_TEXT[id][2])

static func storm_tip() -> String:
	return L(["За ход нанесите урон двумя разными материалами, затем новым материалом попадите по слабости. Гроза бьёт по всем целым частям на %d, даёт 2 силы и до двух карт.","Deal damage with two materials, then hit a weakness with a new material that turn. Hit each intact part for %d, gain 2 power and draw up to two cards."]) % B.STORM_DMG

static func reap_tip() -> String:
	return L(["За один ход получите защиту от карты и возьмите два трофея в любом порядке. Награда — %d защиты и +%d к следующему удару картой по телу. «Второе дыхание» удваивает и этот бонус.","Gain guard from a card and take two trophies in the same turn, in either order. Gain %d guard and +%d on the next direct body hit. Second Wind doubles the bonus too."]) % [B.REAP_GUARD,B.REAP_DMG]

const OMEN_TEXT := {
	"knell": [["Поминальный звон","Death Knell"],["Колокол под землёй звонит в такт вашему сердцу.","A bell underground keeps time with your heart."],["Потеряете 10 здоровья сквозь защиту.","Lose 10 HP through guard."]],
	"hunger": [["Волчий голод","Ravenous Hunger"],["Из одной пасти воет целая стая.","A whole pack howls from a single throat."],["До конца боя зверь бьёт на 4 сильнее.","The beast gains +4 damage for the rest of the fight."]],
	"frost": [["Мёрзлый сон","Frozen Sleep"],["Иней ползёт с пряжки сумки на пальцы.","Frost creeps from the buckle to your fingers."],["В следующий ход потеряете 2 карты и 1 силу.","Draw 2 fewer cards and lose 1 power next turn."]]
}

static func omen_name(id: String) -> String:
	return L(OMEN_TEXT[id][0])

static func omen_effect(id: String) -> String:
	return L(OMEN_TEXT[id][2])

static func omen_tip(id: String) -> String:
	return L(["Проклятие сработает в конце %d-го хода. ","The curse strikes at the end of turn %d. "]) % B.DEADLINE + omen_effect(id)

const LESSON_TEXT := {
	"shelter":[["Оберег у порога","Threshold Ward"],["Начинайте каждый бой с защитой +%d.","Start each fight with +%d guard."]],
	"remedy":[["Живая вода","Living Water"],["Первый трофей в бою лечит до %d здоровья.","The first trophy each fight heals up to %d HP."]],
	"instinct":[["Звериное чутьё","Hunter’s Instinct"],["Урон по слабости +%d.","Hitting a weakness deals %d extra damage."]]
}

static func lesson_name(id: String) -> String:
	return L(LESSON_TEXT[id][0])

static func lesson_tip(id: String, rank_level: int) -> String:
	return L(LESSON_TEXT[id][1]) % (rank_level if id == "instinct" else rank_level*2)

static func haul_tip() -> String:
	return L(["За последний трофей сразу получите %d защиты и до %d здоровья.", "Take the last trophy for %d guard and up to %d HP immediately."]) % [B.HAUL_GUARD,B.HAUL_HEAL]

static func mutation_name(id: String) -> String:
	return L(["Железная кора","Iron Bark"] if id == "bark" else ["Живая смола","Living Resin"])

static func mutation_tip(id: String) -> String:
	if id == "bark":
		return L(["В первый ход +%d брони. За трофей получите %d защиты.", "+%d armour on turn one. Take the trophy for %d guard."]) % [B.BARK_ARMOR,B.BARK_GUARD]
	return L(["Прочность +%d. Трофей вернёт до %d здоровья.", "+%d part HP. Take the trophy to heal up to %d HP."]) % [B.SAP_HP,B.SAP_HEAL]

const UI := {
	"title": ["Трофей", "Trophy"],
	"begin": ["Начать", "Begin"],
	"continue": ["Продолжить забег", "Continue the run"],
	"skip": ["Пропустить вступление", "Skip the opening"],
	"next": ["Дальше", "Next"],
	"hunt": ["На охоту", "Go hunting"],
	"bestiary": ["Бестиарий", "Bestiary"],
	"journal": ["Журнал", "Journal"],
	"rules": ["Правила", "Rules"],
	"settings": ["Настройки", "Settings"],
	"lang": ["Язык: русский", "Language: English"],
	"explain_on": ["Объяснения правил: вкл.", "Rule explanations: on"],
	"explain_off": ["Объяснения правил: выкл.", "Rule explanations: off"],
	"back": ["Назад", "Back"],
	"choose_class": ["Кого посылает Приказ?", "Whom does the Prikaz send?"],
	"board": ["Доска заказов", "Job Board"],
	"take": ["Взять заказ", "Take the job"],
	"pay": ["Плата", "Pay"],
	"free_clue": ["Примета", "Sign"],
	"trail": ["След", "The Trail"],
	"trail_hint": ["Каждое место – одна улика и время. Одно место – сумерки, два – ночь (+1 к ударам), три – глухая ночь (+2, тело крепче).", "Each place gives one clue and costs time. One place – dusk, two – night (+1 to its blows), three – dead of night (+2, a tougher body)."],
	"to_pack": ["Собирать сумку", "Pack the satchel"],
	"pack": ["Сборы", "Packing"],
	"arsenal": ["Арсенал", "Arsenal"],
	"bag": ["Сумка", "Satchel"],
	"reserve": ["Запас", "Reserve"],
	"to_fight": ["В бой", "To the fight"],
	"known": ["Что известно", "What is known"],
	"end_turn": ["Конец хода", "End turn"],
	"body": ["Тело", "Body"],
	"power": ["Сила", "Power"],
	"guard": ["Защита", "Guard"],
	"health": ["Здоровье", "Health"],
	"ferocity": ["Свирепость", "Ferocity"],
	"bleed": ["Кровотечение", "Bleeding"],
	"onslaught": ["Натиск", "Onslaught"],
	"water": ["Вода", "Water"],
	"use_reserve": ["Достать запас", "Draw the reserve"],
	"belt": ["Пояс", "Belt"],
	"win": ["Победа", "Victory"],
	"fled": ["Зверь ушёл", "The beast got away"],
	"lose": ["Охотник пал", "The hunter has fallen"],
	"reward": ["Награда", "Reward"],
	"pick_card": ["Карта в арсенал – одна из трёх", "A card for the arsenal – one of three"],
	"skip_card": ["Не брать", "Take none"],
	"trophies": ["Трофеи", "Trophies"],
	"village": ["Деревня", "Village"],
	"shop": ["Лавка", "Shop"],
	"healer": ["Знахарка", "Wise Woman"],
	"workshop": ["Мастерская", "Workshop"],
	"buyer": ["Скупщик", "The Buyer"],
	"tavern": ["Кабак", "Tavern"],
	"leave": ["В путь", "Move on"],
	"sell": ["Продать", "Sell"],
	"keep": ["Оставить", "Keep"],
	"forge": ["Выковать", "Forge"],
	"brew": ["Сварить", "Brew"],
	"raw": ["В арсенал сырым", "Into the arsenal raw"],
	"heal": ["Подлечиться (+8)", "Mend (+8)"],
	"rumor": ["Слух о звере", "A rumour about the beast"],
	"gold": ["Серебро", "Silver"],
	"boss": ["Логово", "The Lair"],
	"run_won": ["Волость очищена", "The district is cleared"],
	"run_lost": ["Вылазка окончена", "The hunt is over"],
	"to_hub": ["В приказную избу", "To the Prikaz hut"],
	"unknown": ["неизвестно", "unknown"],
	"silhouette": ["Силуэт", "Silhouette"],
	"covers": ["прикрывает", "covers"],
	"intent": ["готовит", "readies"],
	"weak": ["слабость", "weak to"],
	"no_clue": ["Улик нет: все части будут силуэтами.", "No clues: every part will be a silhouette."],
	"time": [["сумерки", "ночь", "глухая ночь"], ["dusk", "night", "dead of night"]],
	"brand_own": ["ваше клеймо", "your brand"],
	"brand_alien": ["чужое клеймо", "a stranger's brand"],
	"trace": ["след", "track"],
	"word": ["показание", "testimony"],
	"hp_short": ["зд.", "hp"],
	"wants": ["Просит", "Asks for"],
	"empty": ["пусто", "empty"],
	"tap_part": ["Выберите цель: часть или тело", "Choose a target: a part or the body"],
}

## Rules, explained once in the journal when they first fire. [ru name, ru text, en name, en text]
const RULES := {
	"rally": ["Второе дыхание","Начните ход с третью здоровья или меньше. За этот ход разыграйте защиту и нанесите урон по слабости в любом порядке. Один раз за бой получите 2 силы, до 2 карт и двойной урон следующего удара картой по телу.","Second Wind","Start a turn at one third HP or less. Gain guard from a card and damage a weakness that turn, in either order. Once per fight, gain 2 power, draw up to 2 cards and double the next card strike that damages the body."],
	"hit_part": ["Удар в часть", "Каждая атака бьёт тело или выбранную часть. Каждая способность зверя живёт в своей части.", "Striking a part", "Every attack hits the body or a chosen part. A part is where an ability lives."],
	"trophy": ["Трофей", "Отсеките часть до гибели зверя. За последний трофей получите 4 защиты и до 4 здоровья. За победу со всеми трофеями по заказу Приказ доплатит 15 монет. Первая такая победа за вылазку даст ещё и оберег.", "Trophy", "Sever parts before the beast dies. The last trophy grants 4 guard and up to 4 HP. Win a job with every trophy for 15 extra silver and, once per run, a charm."],
	"weak": ["Слабость", "Материал, которого боится семейство, даёт +3 урона.", "Weakness", "A material the family fears deals +3 damage."],
	"foreign": ["Чужой материал", "Материал, чужой семейству, урона не наносит и злит зверя: +1 свирепости.", "Wrong material", "A material foreign to the family deals no damage and enrages the beast: +1 ferocity."],
	"trail": ["След", "Каждое место даёт улику и съедает время. Чем дольше ищете, тем злее зверь ночью.", "The trail", "Each place gives a clue and eats time. The longer you search, the fiercer the beast at night."],
	"pack": ["Сборы", "В бой идёт только сумка на 12 карт и запас на две. Собирайте её под этого зверя.", "Packing", "Only the 12-card satchel and the 2-card reserve go into the fight. Pack for this beast."],
	"execut": ["Замах", "Неистраченная сила переходит на следующий ход (до 3). Натиск не сбрасывается между ходами, пока бьёте ту же часть. Перебор урона по части уходит в тело.", "Wind-up", "Unspent power carries over (up to 3). Onslaught does not reset between turns while you hit the same part. Overkill on a part goes into the body."],
	"alch": ["Пояс и реакция", "Склянки на поясе разыгрываются бесплатно, каждая раз за бой. Два разных материала на одной части – реакция: 9 урона мимо брони.", "Belt and reaction", "Vials on the belt play free, once a fight. Two different materials on one part react: 9 damage past armour."],
	"trap": ["Капкан", "Капкан ставится на часть и срабатывает, когда она действует, – раньше её удара. Часть, отрубленную капканом, зверь не замечает: свирепость от неё не растёт.", "Trap", "A trap is set on a part and springs when it acts – before its blow. A part a trap takes off goes unnoticed: it adds no ferocity."],
	"ferocity": ["Свирепость", "+1 ко всем ударам зверя за каждую отрубленную часть.", "Ferocity", "+1 to all the beast's blows for each severed part."],
	"bleed": ["Кровотечение", "В конце вашего хода тело теряет 3 здоровья за каждую отрубленную часть, мимо брони.", "Bleeding", "At the end of your turn the body loses 3 health per severed part, past armour."],
	"natisk": ["Натиск", "Удары подряд в одну цель за ход разгоняются: +2, +4, +6. Смена цели сбрасывает натиск.", "Onslaught", "Hits in a row on one target build up: +2, +4, +6. Switching target resets it."],
	"cover": ["Прикрытие", "Прикрытая часть или тело получает половину урона, пока цел тот, кто прикрывает.", "Cover", "A covered part or body takes half damage while its cover stands."],
	"silhouette": ["Силуэт", "Часть, о которой на следе не нашлось улик, видна силуэтом: известна прочность, неизвестно остальное. Раскроется, когда сработает.", "Silhouette", "A part with no clue on the trail shows as a silhouette: its strength is known, nothing else. It reveals itself when it acts."],
	"alien_part": ["Чужая часть", "Пришитая часть другого семейства боится своего материала, а не материала тела.", "A foreign part", "A part sewn on from another family fears its own material, not the body's."],
	"agony": ["Агония", "Без частей тело бьёт само – и тем сильнее, чем больше отрублено.", "Agony", "With no parts left the body strikes by itself – harder for every part severed."],
	"regrow": ["Отрастание", "У оборотня отрубленное отрастает через три хода – слабее и без трофея.", "Regrowth", "A werewolf's severed part grows back in three turns – weaker, and without a trophy."],
	"curse": ["Порча", "Порча лежит в сумке до конца боя. Осталась в руке к концу хода – минус 2 здоровья.", "Hex", "A Hex stays in the satchel until the fight ends. Left in hand at the end of a turn – lose 2 health."],
	"drain": ["Пьют", "Упырь лечит тело на весь урон, что дошёл до вас. Защита от него – это и удар по нему.", "They drink", "An upyr heals its body by every point of damage that gets through to you. Guarding against it is striking it."],
	"anchors": ["Якоря", "Тела духа не коснуться, пока цела хоть одна вещь-якорь. Сначала дом – потом хозяйка.", "Anchors", "A spirit's body cannot be touched while any of its anchors stands. First the house, then the mistress."],
	"grow": ["Растут", "Части лешего каждый ход набирают прочность. Чем дольше бой, тем дороже каждый трофей.", "They grow", "A leshy's parts gain toughness every turn. The longer the fight, the dearer every trophy."],
	"postmortem": ["Мёртвое не кровит", "Мертвяк не истекает кровью, а отрубленная часть ещё раз бьёт сама.", "The dead do not bleed", "The dead do not bleed, and a severed part strikes once more by itself."],
	"brood": ["Плодятся", "У гнезда каждые два хода отрастает отрубленная часть – без второго трофея.", "They breed", "Every two turns the swarm grows back a severed part – with no second trophy."],
	"lie": ["Лгут", "Подменыш показывает ложные намерения, и улики о нём бывают ложными.", "They lie", "A changeling shows false intents, and clues about it can be false."],
	"deal": ["Сделки", "Бес кладёт в руку «Договор»: сильный удар сейчас, плата здоровьем в его ход.", "Deals", "An imp puts a Contract in your hand: a strong blow now, paid with health on its turn."],
	"toll": ["Набат", "Каждая пятая ваша карта – удар колокола сквозь защиту; пока цел Колокол – каждая третья. Считайте карты.", "The toll", "Every fifth card you play rings the bell through your guard; while the Bell holds, every third. Count your cards."],
	"blood": ["Кровью", "Заклинателю можно играть карты дороже его силы: недостаток платится здоровьем – 2 за единицу.", "In blood", "The Conjurer may play cards dearer than his power: the shortfall is paid with health – 2 for each point."],
	"prayer": ["Молитва", "Молитва тратит всю веру и бьёт прямо в тело – мимо прикрытия и брони. Вера копится каждый ход зверя и в ходы, когда вы не бьёте по частям; отрубленная часть сбивает всю веру. Рана от молитвы не заживает до конца хода зверя.", "Prayer", "A prayer spends all your faith and strikes the body itself – past cover and armour. Faith gathers on every turn of the beast and on turns you strike no part; a severed part breaks all of it. A wound from a prayer does not heal until the beast's turn is over."],
	"knock": ["Выбивают из рук", "Если сквозь защиту прошло 8 урона и больше, утопленник выбивает карту из следующей руки.", "Knocked away", "A drowned one's blow of 8 or more through your guard knocks a card out of your next hand."],
	"reserve": ["Запас", "Две карты за поясом можно достать раз за бой – страховка на случай, если догадка неверна.", "Reserve", "The two cards on your belt can be drawn once a fight – insurance in case your guess was wrong."],
	"flee": ["Уход", "Раненый зверь может уйти: бой кончится, плата – половина.", "Getting away", "A wounded beast can get away: the fight ends and you get half the pay."],
	"village": ["Деревня", "Лечение, лавка, мастерская класса, Скупщик и слухи. Здоровье само не вернётся.", "The village", "Healing, a shop, your class's workshop, the Buyer and rumours. Health does not come back by itself."],
	"water": ["Вода поднимается", "Мельник поднимает воду каждый ход; вода топит карты с краёв руки.", "The water rises", "The Miller raises the water every turn; it drowns cards from the edges of your hand."],
	"brand": ["Клеймо", "Охотник клеймит свои трофеи. Клеймо остаётся на части, куда бы она ни ушла.", "The brand", "A hunter brands his trophies. The brand stays on a part wherever it goes."],
}

static func t(key: String) -> Variant:
	var v = UI.get(key, [key, key])
	return v[1] if M.lang() == "en" else v[0]

static func L(pair: Array) -> String:
	if pair.size() >= 3:
		return pair[2] if M.lang() == "en" else pair[1]
	return pair[1] if M.lang() == "en" else pair[0]

static func rule_name(id: String) -> String:
	var r: Array = RULES[id]
	return r[2] if M.lang() == "en" else r[0]

static func rule_text(id: String) -> String:
	var r: Array = RULES[id]
	return r[3] if M.lang() == "en" else r[1]

static func nm(d: Dictionary) -> String:
	return d.get(M.lang(), d.get("ru", "?"))

static func mat(m: String) -> String:
	if m == "":
		return ""
	return D.MAT_NAME[m][1 if M.lang() == "en" else 0]

static func material_families(material: String, property: String) -> String:
	var names := PackedStringArray()
	for family in D.families.values():
		if not family.get("boss",false) and family[property] == material:
			names.append(nm(family))
	return ", ".join(names)

static func material_help(material: String, bonus: int, blocked := false) -> String:
	var ru := M.lang()=="ru"
	var weak := material_families(material,"weak")
	var immune := material_families(material,"foreign")
	var text := ("+%d к урону — %s." if ru else "+%d damage — %s.") % [bonus,weak]
	if material == "fire":
		if blocked:
			text = "Здесь огонь не даёт бонуса за слабость." if ru else "Fire gives no weakness bonus here."
		else:
			text += " Вода отменяет бонус." if ru else "Water cancels the bonus."
	if immune != "":
		text += ("\n0 урона и +1 к свирепости — " if ru else "\nNo damage and +1 ferocity — ") + immune + "."
	return text

static func card_name(id: String) -> String:
	return nm(D.card(id))

const Effects = preload("res://game/card_effects.gd")

## The log, trophy previews and inspection sheet share the same effect names.
static func card_text(id: String, context := {}) -> String:
	var d := D.card(id)
	var lines := PackedStringArray()
	for effect in Effects.describe(d,context):
		lines.append(effect.label)
	if d.get("target") == "part" or d.has("unplayable"):
		lines.append(Effects.scope(d))
	return ". ".join(lines) + "." if not lines.is_empty() else ""

## What a part does, built from its effects.
static func part_text(p: Dictionary, include_damage := true) -> String:
	var en := M.lang() == "en"
	var fx: Dictionary = p.fx
	var out := []
	if include_damage and int(fx.get("dmg", 0)) > 0:
		var s := ("hits %d" if en else "бьёт на %d") % int(fx.dmg)
		if int(fx.get("hits", 1)) > 1:
			s += " ×%d" % int(fx.hits)
		out.append(s)
	var m := {
		"draw_minus": ["на карту меньше в след. ход", "one card fewer next turn"], "power_minus": ["−1 силы в след. ход", "−1 power next turn"],
		"half_block": ["ваша защита вдвое слабее", "your guard halves"], "tax": ["карта в руке дороже на 1", "a card costs 1 more"],
		"body_armor": ["броня телу", "armours the body"], "heal_parts": ["лечит другие части", "mends the other parts"],
		"fer_plus": ["вой: +1 свирепости", "howl: +1 ferocity"], "curse": ["порча в сумку", "a hex into your satchel"],
		"hide": ["скрывает намерения", "hides intents"], "double": ["зверь ходит двумя частями", "the beast acts with two parts"],
		"flee": ["ходов до ухода: %d", "leaves in %d turns"], "pierce": ["пробивает слабую защиту", "ignores weak guard"],
		"bonus_open": ["сильнее по незащищённому", "harder on the unguarded"], "water": ["поднимает воду", "raises the water"],
		"drain2": ["пьёт: лечит тело на двойной урон", "drinks: heals the body by twice the damage"], "fly": ["в полёте: по телу – половина урона", "in flight: the body takes half"],
		"lock": ["запирает карту в руке", "locks a card in your hand"], "strip_block": ["срывает защиту перед ударом", "tears your guard away first"],
		"revive": ["тело встанет ещё раз", "the body rises once more"], "mirror": ["возвращает первый удар", "returns the first blow"],
		"lull": ["усыпляет самую дорогую карту", "lulls your dearest card"], "night": ["торопит ночь", "hurries the night"],
		"dark": ["гасит свет", "puts out the light"], "door": ["защита дороже на 1", "guard costs 1 more"],
		"ramp": ["бьёт сильнее с каждым ходом", "hits harder every turn"], "roots": ["рука добирается не полностью", "your hand does not fully refresh"],
		"parts_armor": ["броня частям", "armours the parts"], "heal_body": ["лечит тело", "heals the body"],
		"renest": ["отращивает отрубленное", "grows back what was cut"], "swap": ["путает цены карт", "muddles card costs"],
		"infect": ["заражает: урон в начале хода", "infects: damage at the start of your turn"], "grab": ["держит карту из сумки", "holds a card from your satchel"],
		"shroud": ["снова прячет части в силуэты", "hides the parts in silhouette"], "raise": ["поднимает отрубленное", "raises what was cut"],
		"venom": ["яд: урон в начале хода", "venom: damage at the start of your turn"], "breed": ["плодит быстрее", "breeds faster"],
		"evade": ["ваш первый удар в след. ход – мимо", "your first blow next turn misses"], "false_face": ["намерение ложно", "the intent is false"],
		"echo": ["повторяет вашу карту против вас", "repeats your card against you"], "steal": ["крадёт карту до конца боя", "steals a card for the fight"],
		"slip": ["первый удар за ход соскальзывает", "the first blow each turn slips"], "cry": ["пока плачет – не тронуть", "cannot be touched while it cries"],
		"joints": ["меняет прочность частей местами", "swaps the parts' toughness"], "vs_debt": ["сильнее против должника", "harder on a debtor"],
		"knock": ["выбивает карту из рук", "knocks a card away"], "deal": ["кладёт «Договор» в руку", "puts a Contract in your hand"],
		"collect": ["взыскивает долг вдвое", "collects the debt twice over"], "dodge_cost": ["уходит от дорогих карт", "dodges costly cards"],
	}
	for k in m:
		if fx.has(k):
			var txt: String = m[k][1 if en else 0]
			if "%d" in txt:
				txt = txt % int(p.get("flee", fx[k]))
			out.append(txt)
	if p.get("on_cut", {}).has("burst"):
		out.append("lashes out when cut" if en else "лопается, когда отрубят")
	if p.get("decoy", false):
		out.append("takes hits meant for another" if en else "принимает удары за другую часть")
	return ", ".join(out)
