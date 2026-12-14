"""Charms (50). fx keys (fight, read by battle.gd): block_start, draw_first, power_first, weak_plus, mat_<mat>, trap_plus,
poison_plus, bleed_start, reveal_start, thorns, heal_cut, body_plus, part_plus, guard_plus, natisk_plus.
fx keys (run, read by run.gd): max_hp, gold_fight, heal_fight, shop_off, clue_extra, sell_plus, heal_price_off."""
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent

CH = {}
def ch(k, ru, en, fx, dru, den, rare=0):
    CH[k] = {"ru": ru, "en": en, "fx": fx, "desc_ru": dru, "desc_en": den, "rare": rare}

ch("salt_pouch", "Мешочек соли", "Salt Pouch", {"mat_salt": 2}, "Удары солью +2.", "Salt blows +2.")
ch("silver_ring", "Серебряное кольцо", "Silver Ring", {"mat_silver": 2}, "Удары серебром +2.", "Silver blows +2.")
ch("aspen_chip", "Осиновая щепа", "Aspen Chip", {"mat_aspen": 2}, "Удары осиной +2.", "Aspen blows +2.")
ch("tinder", "Огниво", "Tinderbox", {"mat_fire": 2}, "Удары огнём +2.", "Fire blows +2.")
ch("horseshoe", "Подкова", "Horseshoe", {"mat_iron": 2}, "Удары железом +2.", "Iron blows +2.")
ch("wolf_tooth", "Волчий зуб на шнурке", "Wolf Tooth on a Cord", {"weak_plus": 2}, "Удары по слабости +2.", "Hitting a weakness deals 2 more.")
ch("rowan", "Рябиновые бусы", "Rowan Beads", {"block_start": 2}, "Каждый ход начинаете с 2 защиты.", "You begin every turn with 2 guard.")
ch("belt_knot", "Узел на поясе", "Knot in the Belt", {"draw_first": 2}, "В первый ход +2 карты.", "+2 cards on the first turn.")
ch("rooster", "Петушиное перо", "Rooster Feather", {"power_first": 1}, "В первый ход +1 силы.", "+1 power on the first turn.")
ch("snare_wire", "Проволока", "Snare Wire", {"trap_plus": 3}, "Капканы +3 урона.", "Traps deal 3 more.")
ch("hemlock", "Болиголов", "Hemlock", {"poison_plus": 1}, "Каждый яд на части сильнее на 1.", "Every poison on a part is 1 stronger.")
ch("butcher_hook", "Мясницкий крюк", "Butcher's Hook", {"bleed_start": 1}, "Кровотечение +1 с начала боя.", "Bleeding +1 from the start of the fight.")
ch("lantern_glass", "Фонарное стекло", "Lantern Glass", {"reveal_start": 1}, "В начале боя раскрыт один силуэт.", "One silhouette is revealed when the fight begins.")
ch("thorn_collar", "Колючий ворот", "Thorn Collar", {"thorns": 2}, "Ударившая вас часть получает 2 урона.", "A part that hits you takes 2.")
ch("bone_needle", "Костяная игла", "Bone Needle", {"heal_cut": 2}, "За каждую отрубленную часть +2 здоровья.", "+2 health for every part you sever.")
ch("cleaver_mark", "Зарубка на топоре", "Notch on the Axe", {"part_plus": 1}, "Удары по частям +1.", "Blows to parts +1.")
ch("heart_nail", "Гвоздь от гроба", "Coffin Nail", {"body_plus": 2}, "Удары по телу +2.", "Blows to the body +2.")
ch("tin_icon", "Жестяной образок", "Tin Icon", {"guard_plus": 1}, "Защита с каждой карты +1.", "Every guard +1.")
ch("grip_tape", "Обмотка рукояти", "Grip Wrapping", {"natisk_plus": 1}, "Натиск +1 за удар.", "Onslaught +1 per blow.")
ch("bear_fat", "Медвежий жир", "Bear Fat", {"max_hp": 5}, "+5 к здоровью.", "+5 maximum health.")
ch("purse", "Кожаный кошель", "Leather Purse", {"gold_fight": 6}, "+6 серебра за каждую охоту.", "+6 silver after every hunt.")
ch("plantain", "Подорожник", "Plantain Leaf", {"heal_fight": 3}, "После боя +3 здоровья.", "+3 health after every fight.")
ch("haggler", "Купеческая гирька", "Merchant's Weight", {"shop_off": 25}, "В лавке на четверть дешевле.", "A quarter off in the shop.")
ch("dowsing", "Лоза", "Dowsing Rod", {"clue_extra": 1}, "На следе можно осмотреть ещё одно место.", "You may search one more place on the trail.")
ch("scales", "Весы", "Scales", {"sell_plus": 25}, "Трофеи продаются на четверть дороже.", "Trophies sell for a quarter more.")
ch("herb_bundle", "Пучок трав", "Herb Bundle", {"heal_price_off": 5}, "Знахарка берёт на 5 меньше.", "The wise woman charges 5 less.")
ch("salt_circle", "Соль в узелке", "Salt in a Knot", {"block_start": 1, "mat_salt": 1}, "Каждый ход 1 защиты, удары солью +1.", "1 guard every turn, salt +1.")
ch("grave_dirt", "Земля с погоста", "Graveyard Earth", {"body_plus": 1, "heal_cut": 1}, "По телу +1, за отрубленное +1 здоровья.", "Body +1, +1 health per severed part.")
ch("raven_skull", "Вороний череп", "Raven Skull", {"reveal_start": 1, "draw_first": 1}, "Один силуэт раскрыт, в первый ход +1 карта.", "One silhouette revealed, +1 card on the first turn.")
ch("church_wax", "Церковный воск", "Church Wax", {"guard_plus": 2, "max_hp": -3}, "Защита +2, но здоровье −3.", "Guard +2, but maximum health −3.")
ch("black_thread", "Чёрная нитка", "Black Thread", {"part_plus": 2, "heal_fight": -2}, "По частям +2, после боя −2 здоровья.", "Parts +2, −2 health after every fight.")
ch("iron_filings", "Железные опилки", "Iron Filings", {"mat_iron": 1, "trap_plus": 2}, "Железо +1, капканы +2.", "Iron +1, traps +2.")
ch("dried_frog", "Сушёная лягушка", "Dried Frog", {"poison_plus": 2, "max_hp": -2}, "Яд +2, здоровье −2.", "Poison +2, maximum health −2.")
ch("wedding_ring", "Чужое обручальное кольцо", "A Stranger's Wedding Ring", {"gold_fight": 10, "sell_plus": -10}, "+10 серебра за охоту, трофеи дешевле.", "+10 silver per hunt, trophies sell for less.")
ch("pike_jaw", "Щучья челюсть", "Pike Jaw", {"weak_plus": 1, "part_plus": 1}, "Слабость +1, по частям +1.", "Weakness +1, parts +1.")
ch("hare_foot", "Заячья лапка", "Hare's Foot", {"draw_first": 1, "power_first": 1}, "В первый ход +1 карта и +1 силы.", "+1 card and +1 power on the first turn.")
ch("bell_tongue", "Язычок от колокольчика", "Little Bell's Clapper", {"thorns": 1, "block_start": 1}, "Колючки 1, каждый ход 1 защиты.", "Thorns 1, 1 guard every turn.")
ch("wax_seal", "Сломанная печать", "Broken Seal", {"natisk_plus": 1, "body_plus": 1}, "Натиск +1, по телу +1.", "Onslaught +1, body +1.")
ch("moth", "Мёртвая бабочка", "Dead Moth", {"clue_extra": 1, "max_hp": -3}, "Ещё одно место на следе, здоровье −3.", "One more place on the trail, maximum health −3.")
ch("tooth_box", "Шкатулка с зубами", "Box of Teeth", {"sell_plus": 40, "max_hp": -4}, "Трофеи дороже на 40%, здоровье −4.", "Trophies sell for 40% more, maximum health −4.")
ch("ignat_flask", "Фляга Игната", "Ignat's Flask", {"heal_fight": 5}, "После боя +5 здоровья.", "+5 health after every fight.", 1)
ch("ignat_whetstone", "Брусок Игната", "Ignat's Whetstone", {"part_plus": 2, "natisk_plus": 1}, "По частям +2, натиск +1.", "Parts +2, onslaught +1.", 1)
ch("ignat_glove", "Перчатка Игната", "Ignat's Glove", {"guard_plus": 2, "block_start": 2}, "Защита +2, каждый ход 2 защиты.", "Guard +2, 2 guard every turn.", 1)
ch("buyer_coin", "Монета Скупщика", "The Buyer's Coin", {"sell_plus": 50, "gold_fight": 5}, "Трофеи в полтора раза дороже, +5 серебра за охоту.", "Trophies sell for half as much again, +5 silver per hunt.", 1)
ch("seam_thread", "Нить со шва", "Thread from the Seam", {"weak_plus": 3, "heal_cut": 2}, "Слабость +3, за отрубленное +2 здоровья.", "Weakness +3, +2 health per severed part.", 1)
ch("pelt_tuft", "Клок седой шерсти", "Tuft of Grey Fur", {"max_hp": 8}, "+8 к здоровью.", "+8 maximum health.", 1)
ch("veil_lace", "Кружево с вуали", "Lace from the Veil", {"reveal_start": 2}, "В начале боя раскрыты два силуэта.", "Two silhouettes revealed when the fight begins.", 1)
ch("comb_wax", "Воск из сот", "Wax from the Comb", {"heal_fight": 3, "poison_plus": 1}, "После боя +3 здоровья, яд +1.", "+3 health after every fight, poison +1.", 1)
ch("bell_shard", "Осколок колокола", "Bell Shard", {"thorns": 3}, "Ударившая вас часть получает 3 урона.", "A part that hits you takes 3.", 1)
ch("ledger_page", "Лист из долговой книги", "Page from the Ledger", {"gold_fight": 12, "shop_off": 15}, "+12 серебра за охоту, лавка дешевле.", "+12 silver per hunt, the shop is cheaper.", 1)

(ROOT / "data" / "charms.json").write_text(json.dumps({"_doc": __doc__, **CH}, ensure_ascii=False, indent=1), encoding="utf-8")
print("charms", len(CH))
