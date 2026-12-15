extends RefCounted
## Only the display string changes. Saved text, names and combat calculations stay literal.
const M = preload("res://game/meta.gd")
const INFO := {
	"hp":["Здоровье","Health","При нуле здоровья охотник погибает, а зверь повержен. Лечение восстанавливает здоровье до максимума.","At zero health the hunter dies or the beast falls. Healing restores health up to its maximum."],
	"coins":["Монеты","Coins","Серебро за заказы и проданные трофеи. Им платят в деревне и на переправе.","Earn silver from jobs and trophy sales. Spend it in the village or at the ferry."],
	"guard":["Защита","Guard","Поглощает урон от ударов зверя. В начале вашего хода остаток обычно сгорает.","Absorbs damage from the beast. Unused guard normally expires at the start of your turn."],
	"power":["Сила","Power","Нужна для розыгрыша карт. Цена указана на печати. Сила восстанавливается в начале хода.","Spend power to play cards. Each seal shows the cost. Power replenishes at the start of your turn."],
	"damage":["Урон","Damage","Уменьшает здоровье или прочность части. Защита и броня могут уменьшить урон.","Reduces health or a part’s durability. Guard and armour can reduce damage."],
	"armor":["Броня","Armour","Уменьшает урон по телу или части зверя. Некоторые эффекты обходят броню.","Reduces damage to the beast’s body or parts. Some effects bypass armour."],
	"deck":["Карта","Card","Действие охотника. Выберите карту в руке и, если нужно, укажите цель. Удерживайте карту для подробностей.","A hunter action. Select a card in your hand and choose a target if needed. Hold a card for details."],
	"loot":["Трофей","Trophy","Отсеките часть до гибели зверя. Трофеи можно продать или превратить в карты.","Sever a part before the beast dies. Sell trophies or turn them into cards."],
	"charm":["Оберег","Charm","Даёт постоянный бонус до конца вылазки. Действует автоматически.","Grants an automatic bonus until the end of the run."],
	"ink":["Чернила","Ink","Остаются после поражения. В тетради Игната за них можно открыть уроки и улучшения.","Kept even on defeat. Spend ink on lessons and upgrades in Ignat’s notebook."],
	"weak":["Слабость","Weakness","Зверь и его части уязвимы к определённым материалам. Совпадение даёт +3 к урону.","The body and each part are vulnerable to certain materials. A match adds 3 damage."],
	"ferocity":["Свирепость","Ferocity","Усиливает удары зверя. Растёт при потере частей и ударах чужим материалом.","Strengthens the beast’s blows. Rises when it loses parts or is hit with a foreign material."],
	"bleed":["Кровотечение","Bleeding","В конце вашего хода тело теряет 3 здоровья за каждую отсечённую часть. Броня не спасает.","At the end of your turn the body loses 3 health per severed part, bypassing armour."],
	"onslaught":["Натиск","Onslaught","За удары подряд по одной цели в течение хода вы получаете +2, +4, затем +6 урона.","Consecutive hits on one target in a turn add 2, then 4, then 6 damage."],
	"hex":["Порча","Hex","Если эта карта осталась в руке в конце хода, вы потеряете 2 здоровья сквозь защиту.","If this card remains in hand at the end of your turn, lose 2 health through guard."],
	"poison":["Яд","Poison","После успешного удара наносит урон в конце ваших ходов. Игнорирует броню.","After a damaging hit, poison deals damage at the end of your turns. It ignores armour."]
}

# Keep the joiners so wrapping cannot trim the icon's em space at either edge.
const SLOT := "\u2060\u2003\u2060"
const FORMS := {
	"hp":r"(?<!бог )здоровь[еяю]|здоровьем|зд(?:ор)?\.|health|hp",
	"coins":r"монет(?:а|ы|е|у|ой|ою|ам|ами|ах)?|(?:silver )?coins?|(?<=\d )(?:extra )?silver|(?<=\d )серебра|(?<=за )серебро|(?<=меньше )серебра|(?<=здоровье, )серебро|(?<=for )silver|(?<=health, )silver",
	"guard":r"защит(?:а|ы|е|у|ой|ою)|защ\.|guard|defen[cs]e",
	"power":r"сил(?:а|ы|е|у|ой|ою)(?! (?:удара|зверя|атак|воли))|power",
	"damage":r"урон(?:а|у|ом|е)?|damage|dmg",
	"armor":r"брон(?:я|е|и|ю|ёй|ей)|armou?r",
	"deck":r"карт(?:а|ы|у|ой|ою|ам|ами|ах)?(?! (?:местности|района|земель))|(?<!на )(?<!по )(?<!к )карте|cards?",
	"loot":r"трофе(?:й|я|ю|ем|е|и|ев|ям|ями|ях)|troph(?:y|ies)",
	"charm":r"оберег(?:а|и|у|е|ом|ов|ам|ами|ах)?(?! у порога)|charms?",
	"ink":r"чернил(?:а|ам|ами|ах)?|ink",
	"weak":r"слабост(?:ь|и|ью|ей|ям|ями|ях)|weakness(?:es)?",
	"ferocity":r"свирепост(?:ь|и|ью)|ferocity",
	"bleed":r"кровотечени(?:е|я|ю|ем|и)|bleeding",
	"onslaught":r"натиск(?:а|у|ом|е)?|onslaught",
	"hex":r"порч(?:а|у|и|е|ей)|hex(?:es)?",
	"poison":r"яд(?:а|ом|у|е)?|poison"
}
# A glyph stands in for the word only for the everyday quantities and only next to
# a number ("6 damage", "health 4"). Everywhere else the word stays and the glyph
# goes in front of it, so a sentence never has a picture where a word should be.
const ICONIC := ["hp","coins","guard","power","damage","armor"]
static var _terms: RegEx
static var _num_before := RegEx.create_from_string(r"[+\-−–]?\d+%?\s*$")
static var _num_after := RegEx.create_from_string(r"^\s*[+\-−–]?\d")

static func matches(copy: String) -> Array:
	if copy.is_empty():
		return []
	if not _terms:
		var patterns := PackedStringArray()
		for key in FORMS:
			patterns.append("(?<%s>%s)" % [key,FORMS[key]])
		_terms = RegEx.create_from_string(r"(?i)(?<![\p{L}_«])(?:"+"|".join(patterns)+r")(?![\p{L}_»])")
	var result := []
	for hit in _terms.search_all(copy.to_lower()):
		for key in hit.names:
			if hit.get_start(key) >= 0:
				var s := hit.get_start()
				var e := hit.get_end()
				var iconic: bool = key in ICONIC and (_num_before.search(copy.substr(maxi(0,s-8),s-maxi(0,s-8)))!=null or _num_after.search(copy.substr(e,8))!=null)
				result.append([s,e,key,iconic])
				break
	return result

static func path(key: String) -> String:
	return "res://art/icons/engraved/%s.png" % key

static func title(key: String) -> String:
	return INFO[key][0 if M.lang()=="ru" else 1]

class Glyph extends TextureRect:
	var key: String
	var armed := false
	var start: Vector2

	func _has_point(point: Vector2) -> bool:
		return Rect2(Vector2.ZERO,size).grow(clampf((30.0-size.x)/2,0,5)).has_point(point)

	func _notification(what: int) -> void:
		if what==NOTIFICATION_SCROLL_BEGIN:
			armed = false

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion or event is InputEventScreenDrag:
			if event.position.distance_to(start) > 10:
				armed = false
			return
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
			return
		if not (event is InputEventMouseButton or event is InputEventScreenTouch):
			return
		accept_event()
		if event.pressed:
			start = event.position
			armed = true
		elif armed:
			armed = false
			if not event.canceled and _has_point(event.position):
				get_tree().call_group("term_guide","show_term",key,get_global_rect())

static func glyph(parent: Control, key: String) -> Glyph:
	var g := Glyph.new()
	g.key = key
	g.texture = load(path(key))
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g.mouse_default_cursor_shape = Control.CURSOR_HELP
	g.mouse_filter = Control.MOUSE_FILTER_STOP
	g.accessibility_name = title(key)
	g.set_meta("inline_term",key)
	parent.add_child(g)
	return g

static func rich(copy: String, edge: int) -> String:
	var spans := matches(copy)
	spans.reverse()
	for hit in spans:
		var image := "[url=term_%s][img=%dx%d]%s[/img][/url]" % [hit[2],edge,edge,path(hit[2])]
		copy = copy.left(hit[0])+image+(copy.substr(hit[1]) if hit[3] else "\u00a0"+copy.substr(hit[0]))
	return copy
