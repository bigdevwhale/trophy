"""Full-game content: clue places for three districts, clues for all families, the seven new great beasts, battle places.
Re-running overwrites the same keys."""
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
def load(n): return json.loads((ROOT / "data" / n).read_text(encoding="utf-8"))
def save(n, d): (ROOT / "data" / n).write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")

# ------------------------------------------------------------------ clue places
clues = load("clues.json")
for k in clues["places"]:
    clues["places"][k]["region"] = "swamp"
clues["places"].update({
    "lodge": {"ru": "Сторожка", "en": "Forester's Lodge", "kind": "word", "region": "forest"},
    "windfall": {"ru": "Бурелом", "en": "Windfall", "kind": "trace", "region": "forest"},
    "ravine": {"ru": "Овраг", "en": "Ravine", "kind": "trace", "region": "forest"},
    "charcoal": {"ru": "Угольные ямы", "en": "Charcoal Pits", "kind": "word", "region": "forest"},
    "chapel": {"ru": "Часовня", "en": "Wayside Chapel", "kind": "word", "region": "forest"},
    "watermill": {"ru": "Лесная мельница", "en": "Forest Mill", "kind": "trace", "region": "forest"},
    "brook": {"ru": "Ручей", "en": "Brook", "kind": "trace", "region": "forest"},
    "house": {"ru": "Барский дом", "en": "Manor House", "kind": "word", "region": "manor"},
    "churchyard": {"ru": "Погост", "en": "Churchyard", "kind": "trace", "region": "manor"},
    "stable": {"ru": "Конюшня", "en": "Stables", "kind": "trace", "region": "manor"},
    "orchard": {"ru": "Сад", "en": "Orchard", "kind": "trace", "region": "manor"},
    "gazebo": {"ru": "Беседка у пруда", "en": "Pond Gazebo", "kind": "trace", "region": "manor"},
    "servants": {"ru": "Людская", "en": "Servants' Hall", "kind": "word", "region": "manor"},
    "crypt": {"ru": "Склеп", "en": "Family Crypt", "kind": "trace", "region": "manor"},
})

C = {}
def c(cid, kind, points, ru, en):
    C[cid] = {"kind": kind, "points": points, "ru": ru, "en": en}

# upyr
c("f_up1", "trace", ["fam:upyr"], "У покойника на шее две точки, а гроб стоит не так, как ставили.", "Two small marks on the dead man's neck, and the coffin is not as they left it.")
c("f_up2", "trace", ["fam:upyr", "fam:dead"], "Земля на свежей могиле осела внутрь, будто изнутри тянули.", "The earth on a fresh grave has sunk inwards, as if pulled from below.")
c("f_up3", "word", ["fam:upyr"], "«Покойный кум приходил. Сел за стол, есть не стал. Смотрел на дочь».", "\"My late godfather came. Sat at the table, didn't eat. Looked at my daughter.\"")
c("up_fangs", "trace", ["upyr.fangs", "wolf.jaw"], "Ранки на шее у тёлки – две, ровные, кровь не текла.", "Wounds on a heifer's neck – two, neat, and no blood ran.")
c("up_wings", "word", ["upyr.wings", "swarm.wings", "imp.wings"], "«Над крышей хлопало. Как бельё на ветру, а ветра не было».", "\"Something flapped over the roof. Like washing in the wind, and there was no wind.\"")
c("up_gaze", "word", ["upyr.gaze", "witch.eye"], "«Глянул на меня через окно – я до утра встать не мог».", "\"He looked at me through the window – I couldn't get up till morning.\"")
c("up_hand", "trace", ["upyr.hand", "dead.hand"], "На подоконнике следы ногтей – длинных, жёлтых, обломанных.", "Nail marks on the windowsill – long, yellow, broken.")
c("up_membrane", "trace", ["upyr.membrane", "upyr.wings"], "В трубе застрял лоскут тонкой кожи, как у летучей мыши.", "A scrap of thin skin caught in the chimney, like a bat's.")
c("up_heart", "word", ["upyr.heart", "fam:upyr"], "«Кол ему вбивали. В прошлую зиму. А он опять ходит».", "\"They drove a stake in him. Last winter. And he walks again.\"")
# spirit
c("f_sp1", "trace", ["fam:spirit"], "В пустой избе на столе три ложки, и все мокрые.", "In the empty hut three spoons lie on the table, all wet.")
c("f_sp2", "trace", ["fam:spirit", "fam:changeling"], "Вещи в доме за ночь переставлены – аккуратно, по-старому.", "The things in the house have been moved overnight – neatly, the old way.")
c("f_sp3", "word", ["fam:spirit"], "«Барыня-покойница по дому ходит. Слуги уж не ночуют».", "\"The late mistress walks the house. The servants won't sleep there now.\"")
c("sp_mirror", "trace", ["spirit.mirror", "witch.eye"], "Зеркало в сенях запотело изнутри, а в нём – отпечаток ладони.", "The mirror in the porch is misted from inside, with a palm print in it.")
c("sp_cradle", "word", ["spirit.cradle", "changeling.cry"], "«Колыбель качается. Пустая. Третью ночь».", "\"The cradle rocks. Empty. Third night now.\"")
c("sp_clock", "word", ["spirit.clock"], "«Часы в зале встали двадцать лет назад. А нынче бьют».", "\"The clock in the hall stopped twenty years ago. Now it strikes.\"")
c("sp_portrait", "trace", ["spirit.portrait", "changeling.face"], "У портрета в гостиной соскоблено лицо – свежая краска под ногтями у служанки.", "The face on the parlour portrait is scraped off – fresh paint under a maid's nails.")
c("sp_candle", "trace", ["spirit.candle", "imp.seal"], "Огарок в подсвечнике горит без фитиля, и воск течёт вверх.", "A candle stub burns with no wick, and the wax runs upwards.")
c("sp_door", "trace", ["spirit.door", "fam:spirit"], "Дверь в чулан забита снаружи. Изнутри – царапины.", "The pantry door is nailed shut from outside. There are scratches inside.")
# leshy
c("f_le1", "trace", ["fam:leshy"], "Тропа, которой ходили сорок лет, к утру заросла.", "A path walked for forty years has grown over by morning.")
c("f_le2", "trace", ["fam:leshy", "fam:wolf"], "Следы ведут в чащу и из чащи – и все пятками вперёд.", "Tracks lead into the thicket and back – heels first.")
c("f_le3", "word", ["fam:leshy"], "«Аукало в лесу. Пошёл на голос – три дня выходил».", "\"Something called in the woods. I went to the voice – took three days to get out.\"")
c("le_horns", "trace", ["leshy.horns", "imp.horns"], "Ветви на высоте двух ростов обломаны, а на коре – свежий сок.", "Branches broken off two men high, fresh sap on the bark.")
c("le_roots", "trace", ["leshy.roots", "changeling.joints"], "Земля под окном вспахана, будто корни ночью ворочались.", "The earth under the window is ploughed up, as if roots turned in the night.")
c("le_bark", "trace", ["leshy.bark", "swarm.carapace"], "На углу избы ободрана кора, хотя изба из тёсаного бревна.", "Bark rubbed off the corner of the hut, though the hut is of hewn logs.")
c("le_moss", "trace", ["leshy.moss", "drowned.hair"], "На пороге – мох. Сырой, живой, и пахнет баней.", "Moss on the doorstep. Damp, alive, and it smells of the bathhouse.")
c("le_nest", "word", ["leshy.nest", "swarm.larvae"], "«Птицы в лесу молчат. Все. А в ветвях будто кто гнездится».", "\"The birds in the woods are silent. All of them. And something nests in the branches.\"")
c("le_beard", "word", ["leshy.beard", "fam:leshy"], "«Видел мужика в лесу. Борода зелёная до пояса, а в ней шишки».", "\"Saw a man in the woods. Green beard to his belt, with cones in it.\"")
# dead
c("f_de1", "trace", ["fam:dead"], "Пахнет тленом. Собаки лают на пустую дорогу.", "A smell of rot. The dogs bark at the empty road.")
c("f_de2", "trace", ["fam:dead", "fam:upyr"], "Крест на могиле повален, а земля сверху сухая.", "The cross on the grave is knocked down, and the earth on top is dry.")
c("f_de3", "word", ["fam:dead"], "«Мертвяки с погоста гуляют. Шаг тяжёлый, не прячутся».", "\"The dead walk from the churchyard. Heavy steps, they don't hide.\"")
c("de_jaw", "trace", ["dead.jaw", "wolf.jaw"], "Обглоданная кость – не зубами зверя, а будто человек грыз.", "A gnawed bone – not by a beast's teeth, as if a man had chewed it.")
c("de_hand", "trace", ["dead.hand", "upyr.hand"], "На шее у сторожа синяки от пальцев. Холодных, говорит.", "Finger bruises on the watchman's neck – cold fingers, he says.")
c("de_ribs", "trace", ["dead.ribs", "fam:dead"], "У ограды – обломок ребра, лёгкий, сухой, как солома.", "By the fence – a piece of rib, light and dry as straw.")
c("de_shroud", "trace", ["dead.shroud", "spirit.door"], "На кусте рябины висит белый лоскут – саванное полотно.", "A white rag hangs on the rowan bush – shroud linen.")
c("de_gut", "word", ["dead.gut", "drowned.belly"], "«Воняло так, что лошади встали. Как от раздутой коровы».", "\"It stank so the horses stopped. Like a bloated cow.\"")
c("de_bell", "word", ["dead.bell", "spirit.clock"], "«Ночью колокольчик звенел. Тот, что к покойнику в гроб кладут».", "\"A little bell rang at night. The kind they put in a dead man's coffin.\"")
# swarm
c("f_sw1", "trace", ["fam:swarm"], "Пол в амбаре шуршит. Под половицами – шевеление.", "The barn floor rustles. Something stirs under the boards.")
c("f_sw2", "trace", ["fam:swarm", "fam:leshy"], "Улей выпит до дна, а пчёл нет ни одной.", "The hive is drained to the bottom and not one bee is left.")
c("f_sw3", "word", ["fam:swarm"], "«Гудит в лесу. Не пчёлы. Ниже гудит и злее».", "\"Humming in the woods. Not bees. Lower, angrier.\"")
c("sw_mandibles", "trace", ["swarm.mandibles", "dead.jaw"], "Жерди у плетня перекушены, края зазубренные.", "Fence poles bitten through, the edges jagged.")
c("sw_sting", "trace", ["swarm.sting", "imp.tail"], "У пастушонка на ноге опухоль с кулак, и в ней чёрный шип.", "A lump the size of a fist on the shepherd boy's leg, with a black spine in it.")
c("sw_larvae", "trace", ["swarm.larvae", "leshy.nest"], "В соломе белые личинки величиной с палец.", "White grubs as big as a finger in the straw.")
c("sw_wings", "word", ["swarm.wings", "upyr.wings"], "«Стрекотало над полем, будто кто серпы точит».", "\"Chirring over the field, like someone sharpening sickles.\"")
c("sw_carapace", "trace", ["swarm.carapace", "leshy.bark"], "Под сосной – сброшенный панцирь, пустой, с телёнка.", "Under a pine – a shed carapace, empty, the size of a calf.")
c("sw_web", "trace", ["swarm.web", "fam:swarm"], "Между стогами натянута паутина – толстая, как бечёвка.", "A web strung between the haystacks – thick as twine.")
# changeling
c("f_ch1", "trace", ["fam:changeling"], "Ребёнок в зыбке ест за троих и не растёт.", "The child in the cradle eats for three and does not grow.")
c("f_ch2", "trace", ["fam:changeling", "fam:spirit"], "Мать не узнаёт дочь: «Та, да не та. Пахнет лесом».", "The mother does not know her daughter: \"It's her and it isn't. She smells of the woods.\"")
c("f_ch3", "word", ["fam:changeling"], "«Подменили. Я знаю. Он смеётся, когда я плачу».", "\"They swapped him. I know it. He laughs when I cry.\"")
c("ch_face", "word", ["changeling.face", "spirit.portrait"], "«Сосед шёл – вылитый. Только лицо не двигалось».", "\"My neighbour went past – the image of him. Only his face didn't move.\"")
c("ch_voice", "word", ["changeling.voice", "witch.tongue"], "«Звала меня мать. Мать два года как в земле».", "\"My mother called me. Mother's been in the ground two years.\"")
c("ch_fingers", "trace", ["changeling.fingers", "drowned.arms"], "Пропали ложки, иголки, кольцо – всё мелкое, блестящее.", "Spoons, needles, a ring gone – all small and shiny.")
c("ch_skin", "trace", ["changeling.skin", "fam:changeling"], "На лавке – сброшенная кожа, тонкая, как бумага. Детская.", "On the bench – a shed skin, thin as paper, shaped like a child.")
c("ch_cry", "word", ["changeling.cry", "spirit.cradle"], "«Под мостом младенец плачет. Ночью. Никто не идёт».", "\"A baby cries under the bridge. At night. No one goes.\"")
c("ch_joints", "trace", ["changeling.joints", "leshy.roots"], "Следы на снегу – колени назад, как у кузнечика.", "Tracks in the snow – knees bending backwards, like a grasshopper's.")
# imp
c("f_im1", "trace", ["fam:imp"], "Пахнет серой. На печи – выжженный след копыта.", "A smell of sulphur. A hoof print burned into the stove.")
c("f_im2", "trace", ["fam:imp", "fam:witch"], "Мужики проигрались в кости все разом, и кости те пропали.", "The men all lost at dice at once, and the dice vanished.")
c("f_im3", "word", ["fam:imp"], "«Подписал я бумагу. Кровью. Думал – шутка».", "\"I signed a paper. In blood. I thought it was a joke.\"")
c("im_horns", "trace", ["imp.horns", "leshy.horns"], "Дверной косяк расщеплён на высоте лба, и пахнет палёным рогом.", "The doorframe split at forehead height, smelling of burnt horn.")
c("im_tail", "trace", ["imp.tail", "drowned.tail"], "В золе – борозда, тонкая, с кисточкой на конце.", "A furrow in the ash, thin, with a tuft at the end.")
c("im_hooves", "trace", ["imp.hooves", "witch.leg"], "Следы раздвоенных копыт – по крыше.", "Cloven hoof prints – on the roof.")
c("im_tongue", "word", ["imp.tongue", "witch.tongue"], "«Уговаривал меня кто-то. Сладко. Я половины не помню».", "\"Someone talked me into it. Sweetly. I don't remember half.\"")
c("im_seal", "trace", ["imp.seal", "spirit.candle"], "На двери – сургучная печать, тёплая, хотя никто её не ставил.", "A wax seal on the door, still warm, though nobody set it.")
c("im_wings", "word", ["imp.wings", "upyr.wings"], "«Через трубу вылетело. Чёрное, обгорелое, и смеялось».", "\"It flew out of the chimney. Black, scorched, and laughing.\"")
# swamp extras for drowned/witch on new parts
c("dr_lungs2", "trace", ["drowned.lungs"], "Бадья с водой у колодца пуста, а вокруг пузыри в грязи.", "The bucket by the well is empty, and bubbles stand in the mud around it.")
c("wi_hump2", "word", ["witch.hump", "leshy.moss"], "«Горбатая собирала травы на покосе. В полночь».", "\"A hunchbacked woman gathered herbs on the hayfield. At midnight.\"")
# the great beasts' rumours
c("vo_pelt", "word", ["vozhak.pelt"], "«Вожак у них – седой, шкура на нём как тулуп. Пули отскакивают».", "\"Their leader is grey, his hide like a sheepskin coat. Bullets bounce off.\"")
c("vo_pack", "word", ["fam:wolf"], "«Чем больше их бьёшь, тем злее стая. Он их за собой тянет».", "\"The more of them you kill, the angrier the pack. He pulls them along.\"")
c("ba_veil", "word", ["barynya.veil"], "«Барыня под вуалью. Кто ей в лицо глянул – тот слёг».", "\"The mistress wears a veil. Whoever looked her in the face took to his bed.\"")
c("ba_rule", "word", ["fam:upyr"], "«У барыни порядок: за столом больше трёх блюд не подают. И гостям».", "\"The mistress keeps order: never more than three dishes at table. For guests too.\"")
c("ho_crown", "word", ["hozyain.crown"], "«Хозяин леса в венце из рогов. Пока венец на нём – лес его прячет».", "\"The Master of the Wood wears a crown of antlers. While it's on him the forest hides him.\"")
c("ho_rule", "word", ["fam:leshy"], "«В его чаще не видно, кто перед тобой. Каждую минуту другое».", "\"In his thicket you can't see what's in front of you. Something different every minute.\"")
c("ma_comb", "word", ["matka.comb"], "«Матка сидит в сотах из воска и кости. Пока соты целы – рой не кончится».", "\"The queen sits in a comb of wax and bone. While the comb holds, the swarm never ends.\"")
c("ma_rule", "word", ["fam:swarm"], "«Рубишь – а их не убывает. Каждую минуту новые».", "\"You cut them down and there are no fewer. New ones every minute.\"")
c("zv_bell", "word", ["zvonar.bell"], "«Звонарь мёртвый на колокольне. Как ударит – у живых сердце встаёт».", "\"The dead bell-ringer in the tower. When he strikes, the hearts of the living stop.\"")
c("zv_rule", "word", ["fam:dead"], "«Считай удары. На пятый – падай. Пока колокол цел – на третий».", "\"Count the strokes. On the fifth – drop. While the bell holds – on the third.\"")
c("ny_spindle", "word", ["nyanka.spindle"], "«Нянька прядёт и поёт. Под её веретено засыпают и не просыпаются».", "\"The nanny spins and sings. Under her spindle folk fall asleep and don't wake.\"")
c("ny_rule", "word", ["fam:spirit"], "«Нянька баюкает самое тяжёлое, что у тебя в руках. Чтоб не уронил».", "\"The nanny lulls the heaviest thing in your hands. So you won't drop it.\"")
c("sh_ledger", "word", ["shinkar.ledger"], "«У шинкаря книга. Кто в неё записан – тот платит вдвое».", "\"The tavern-keeper has a ledger. Whoever's written in it pays double.\"")
c("sh_rule", "word", ["fam:imp"], "«Наливает в долг. Щедро. Только всё, что дороже копейки, – в книгу».", "\"He pours on credit. Generously. Only anything dearer than a kopek goes in the book.\"")
clues["clues"].update(C)
save("clues.json", clues)

# ------------------------------------------------------------------ battle places
places = load("places.json")
places["pond"]["region"] = "swamp"; places["gat"]["region"] = "swamp"; places["forest"]["region"] = "forest"
places.update({
    "burelom": {"ru": "Бурелом", "en": "Windfall", "art": "burelom", "region": "forest",
                "rule_ru": "Завал: зверь не уйдёт, но и вы пробираетесь с трудом – в первый ход на карту меньше.",
                "rule_en": "Deadfall: the beast cannot get away, but you come in awkwardly – one card fewer on the first turn.",
                "no_flee": 1, "first_draw_minus": 1},
    "ovrag": {"ru": "Овраг", "en": "Ravine", "art": "ovrag", "region": "forest",
              "rule_ru": "Склон: вы выше – первый удар каждого хода сильнее на 3.",
              "rule_en": "The slope: you stand higher – the first blow of every turn deals 3 more.",
              "first_hit_plus": 3},
    "hall": {"ru": "Барская зала", "en": "Manor Hall", "art": "hall", "region": "manor",
             "rule_ru": "Свечи и зеркала: на одну часть в силуэте меньше.",
             "rule_en": "Candles and mirrors: one part fewer hidden in silhouette.",
             "extra_silhouette": -1},
    "pogost": {"ru": "Погост", "en": "Churchyard", "art": "pogost", "region": "manor",
               "rule_ru": "Освящённая земля: ваше лечение вдвое сильнее.",
               "rule_en": "Hallowed ground: your healing is twice as strong.",
               "heal_mul": 2},
    "chapel": {"ru": "Разорённая часовня", "en": "Ruined Chapel", "art": "chapel", "region": "manor",
               "rule_ru": "Ладан: каждый ход вы начинаете с 3 защиты.",
               "rule_en": "Incense: you begin every turn with 3 guard.",
               "start_block": 3},
})
save("places.json", places)

# ------------------------------------------------------------------ the great beasts
fams = load("families.json")
def boss_fam(key, ru, en, weak, foreign, habit, hru, hen, hp, pid, pru, pen, php, fx, value, tro):
    fams[key] = {"ru": ru, "en": en, "boss": True, "weak": weak, "foreign": foreign, "habit": habit,
                 "habit_ru": hru, "habit_en": hen, "bodies": {"boss": {"hp": hp}},
                 "parts": {pid: {"ru": pru, "en": pen, "hp": php, "fx": fx, "value": value, "trophy": tro}}}
H = {f: (fams[f]["habit"], fams[f]["habit_ru"], fams[f]["habit_en"]) for f in ["wolf", "upyr", "leshy", "swarm", "dead", "spirit", "imp"]}
boss_fam("vozhak", "Вожак", "The Pack Leader", "silver", "aspen", *H["wolf"], 135, "pelt", "Седая шкура", "Grey Pelt", 18,
         {"dmg": 7}, 6, {"ru": "Шкура вожака", "en": "Leader's Pelt", "cost": 2, "target": "none", "block": 16, "keep_block": 1})
boss_fam("barynya", "Барыня", "The Mistress", "aspen", "silver", *H["upyr"], 140, "veil", "Вуаль", "Veil", 20,
         {"dmg": 4, "lock": 1}, 6, {"ru": "Вуаль барыни", "en": "Mistress's Veil", "cost": 1, "target": "part", "skip": 1, "reveal": 1})
boss_fam("hozyain", "Хозяин леса", "The Master of the Wood", "fire", "salt", *H["leshy"], 190, "crown", "Венец", "Antler Crown", 24,
         {"dmg": 8, "parts_armor": 4}, 6, {"ru": "Венец", "en": "Antler Crown", "cost": 2, "target": "all", "dmg": 7})
boss_fam("matka", "Матка", "The Queen", "fire", "iron", *H["swarm"], 130, "comb", "Соты", "Comb", 22,
         {"dmg": 3, "venom": 2}, 6, {"ru": "Соты", "en": "Comb", "cost": 1, "target": "none", "heal": 6, "draw": 1})
boss_fam("zvonar", "Звонарь", "The Bell-Ringer", "aspen", "silver", *H["dead"], 130, "bell", "Колокол", "Bell", 22,
         {"dmg": 6, "raise": 1}, 6, {"ru": "Язык колокола", "en": "Bell Clapper", "cost": 2, "target": "any", "dmg": 16})
boss_fam("nyanka", "Нянька", "The Nanny", "salt", "aspen", *H["spirit"], 110, "spindle", "Веретено", "Spindle", 20,
         {"dmg": 4, "lull": 1}, 6, {"ru": "Веретено", "en": "Spindle", "cost": 0, "target": "part", "skip": 1, "draw": 1})
boss_fam("shinkar", "Шинкарь", "The Tavern-Keeper", "silver", "fire", *H["imp"], 175, "ledger", "Долговая книга", "Ledger", 22,
         {"dmg": 3, "collect": 1}, 6, {"ru": "Долговая книга", "en": "Ledger", "cost": 0, "target": "none", "energy": 2, "draw": 1, "exhaust": 1})
save("families.json", fams)

bosses = load("bosses.json")
bosses["miller"]["region"] = "swamp"
def boss(key, ru, en, place, region, parts, covers, rule, rru, ren, rumors):
    bosses[key] = {"ru": ru, "en": en, "body": key, "age": "boss", "place": place, "art": key, "lair": "sc_lair_" + key,
                   "region": region, "parts": parts, "covers": covers, "rule": rule, "rule_ru": rru, "rule_en": ren, "rumors": rumors}
boss("vozhak", "Вожак", "The Pack Leader", "burelom", "forest", ["wolf.jaw", "wolf.scruff", "vozhak.pelt", "wolf.claws", "wolf.legs"],
     {"wolf.scruff": "vozhak.pelt"}, "pack",
     "Стая: пока цела Седая шкура, каждая отрубленная часть злит зверя вдвое.",
     "The pack: while the Grey Pelt holds, every severed part enrages the beast twice over.",
     ["vo_pelt", "vo_pack", "wo_jaw", "wo_scruff", "wo_legs"])
boss("barynya", "Барыня", "The Mistress", "hall", "manor", ["upyr.fangs", "spirit.mirror", "barynya.veil", "upyr.hand", "spirit.portrait"],
     {"spirit.portrait": "barynya.veil"}, "manners",
     "Порядок: не больше трёх карт за ход, пока цела Вуаль.",
     "Manners: no more than three cards a turn while the Veil holds.",
     ["ba_veil", "ba_rule", "up_fangs", "sp_mirror", "sp_portrait"])
boss("hozyain", "Хозяин леса", "The Master of the Wood", "ovrag", "forest", ["leshy.horns", "leshy.bark", "hozyain.crown", "leshy.roots", "leshy.nest"],
     {"leshy.bark": "hozyain.crown"}, "thicket",
     "Чаща: пока цел Венец, каждый ход одна часть уходит в силуэт.",
     "The thicket: while the Crown holds, every turn one part slips into silhouette.",
     ["ho_crown", "ho_rule", "le_horns", "le_bark", "le_nest"])
boss("matka", "Матка", "The Queen", "gat", "swamp", ["swarm.mandibles", "swarm.carapace", "matka.comb", "swarm.sting", "swarm.wings"],
     {"swarm.carapace": "matka.comb"}, "queen",
     "Рой: пока целы Соты, отрубленное отрастает каждый ход.",
     "The swarm: while the Comb holds, a severed part grows back every turn.",
     ["ma_comb", "ma_rule", "sw_mandibles", "sw_carapace", "sw_sting"])
boss("zvonar", "Звонарь", "The Bell-Ringer", "chapel", "manor", ["dead.jaw", "dead.ribs", "zvonar.bell", "dead.hand", "dead.shroud"],
     {"dead.shroud": "zvonar.bell"}, "toll",
     "Набат: каждая пятая ваша карта – удар колокола, 3 урона сквозь защиту; пока цел Колокол – каждая третья.",
     "The toll: every fifth card you play rings the bell for 3 damage through your guard; while the Bell holds, every third.",
     ["zv_bell", "zv_rule", "de_jaw", "de_ribs", "de_shroud"])
boss("nyanka", "Нянька", "The Nanny", "hall", "manor", ["spirit.cradle", "spirit.clock", "nyanka.spindle", "changeling.cry", "spirit.door"],
     {"spirit.door": "nyanka.spindle"}, "lullaby",
     "Колыбельная: каждый ход самая дорогая карта в руке засыпает; пока цело Веретено – две.",
     "The lullaby: every turn the dearest card in your hand falls asleep; while the Spindle holds – two.",
     ["ny_spindle", "ny_rule", "sp_cradle", "sp_clock", "ch_cry"])
boss("shinkar", "Шинкарь", "The Tavern-Keeper", "pogost", "manor", ["imp.horns", "imp.tongue", "shinkar.ledger", "imp.hooves", "imp.tail"],
     {"imp.tail": "shinkar.ledger"}, "tab",
     "В долг: каждый ход +1 силы, но каждая карта ценой 2 и выше записывается в долг на 2.",
     "On credit: +1 power every turn, but every card costing 2 or more puts 2 on your tab.",
     ["sh_ledger", "sh_rule", "im_horns", "im_tongue", "im_tail"])
save("bosses.json", bosses)
print("clues", len(clues["clues"]), "places", len(clues["places"]), "bosses", len(bosses) - 1)
