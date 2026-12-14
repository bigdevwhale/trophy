"""Road events (40): one on the road between districts. region '' = any.
Choice fx: gold, hp, heal (= hp, capped), max_hp, card ("class" | "common" | id), curse (hexes into the arsenal),
charm ("random" | id), remove ("curse" | "basic"), trophy ("region"), note (an Ignat note), learn ("weak"), rumor,
chance + fail {...}, need_gold."""
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent

EV = {}
def ev(k, ru, en, choices, region=""):
    EV[k] = {"ru": ru, "en": en, "region": region, "choices": choices}
def o(ru, en, **fx):
    return {"ru": ru, "en": en, "fx": fx}

ev("cart", "На обочине перевёрнута телега. Под ней – чей-то сундучок. Возница лежит рядом, не шевелится.", "An overturned cart by the road. Beneath it, a small chest. The driver lies beside it, not moving.",
   [o("Открыть сундучок", "Open the chest", gold=30, chance=0.6, fail={"hp": -6}), o("Похоронить возницу", "Bury the driver", charm="random", hp=-2), o("Проехать мимо", "Ride past")])
ev("pilgrim", "Богомолка просит подвезти до часовни. Говорит, что знает слово против нечисти.", "A pilgrim woman asks for a lift to the chapel. She says she knows a word against the unclean.",
   [o("Подвезти", "Give her a lift", card="common", hp=-2), o("Спросить про слово", "Ask about the word", learn="weak"), o("Отказать", "Refuse")])
ev("ferry", "Паромщик просит плату вперёд. Вода под паромом слишком тихая.", "The ferryman wants paying in advance. The water under the ferry is too quiet.",
   [o("Заплатить 15", "Pay 15", gold=-15, need_gold=15, heal=8), o("Переплыть на чужой лодке", "Cross in a stranger's boat", hp=-7, gold=10), o("Ждать утра", "Wait for morning", heal=4)], "swamp")
ev("well_voice", "Из колодца у дороги зовут по имени. Голос ваш.", "Someone calls your name from a roadside well. The voice is yours.",
   [o("Ответить", "Answer", charm="random", chance=0.5, fail={"curse": 1}), o("Бросить соль", "Throw in salt", remove="curse"), o("Заткнуть уши", "Stop your ears")], "swamp")
ev("fisherman", "Рыбак вытащил в сетях что-то тяжёлое и боится тянуть дальше.", "A fisherman has netted something heavy and is afraid to haul further.",
   [o("Тянуть вместе", "Haul together", trophy="region", hp=-5), o("Перерезать сеть", "Cut the net", gold=8), o("Посоветовать бросить", "Tell him to let it go")], "swamp")
ev("reeds", "В камышах – брошенный лагерь охотника. Котелок ещё тёплый.", "In the reeds, an abandoned hunter's camp. The pot is still warm.",
   [o("Обыскать лагерь", "Search the camp", card="class"), o("Доесть похлёбку", "Finish the stew", heal=8), o("Уйти, пока хозяин не вернулся", "Leave before its owner returns")], "swamp")
ev("leech_woman", "Старуха с пиявками предлагает «выпустить дурную кровь».", "An old woman with leeches offers to \"let out the bad blood\".",
   [o("Согласиться", "Agree", max_hp=-3, remove="curse"), o("Купить пиявок (12)", "Buy leeches (12)", gold=-12, need_gold=12, charm="hemlock"), o("Отказаться", "Decline")], "swamp")
ev("drowned_bell", "На дне пересохшего пруда лежит колокол. На нём – ваше клеймо.", "On the bottom of a dried-up pond lies a bell. It bears your brand.",
   [o("Достать", "Dig it out", charm="bell_tongue", hp=-4), o("Записать и уехать", "Note it and ride on", note=1)], "swamp")
ev("charcoal", "Углежоги зовут к огню. Один всё время смотрит на вашу сумку.", "Charcoal burners call you to their fire. One keeps looking at your satchel.",
   [o("Погреться", "Warm yourself", heal=6, chance=0.7, fail={"gold": -15}), o("Купить уголь (8)", "Buy charcoal (8)", gold=-8, need_gold=8, card="fakel"), o("Не останавливаться", "Don't stop")], "forest")
ev("hunter_grave", "Свежий холм у тропы, на нём – чужой нож и бестиарий без обложки.", "A fresh mound by the path, on it a stranger's knife and a bestiary without a cover.",
   [o("Взять нож", "Take the knife", card="class", curse=1), o("Взять бестиарий", "Take the bestiary", learn="weak", note=1), o("Оставить как есть", "Leave it be", heal=3)], "forest")
ev("woodcutter", "Дровосек просит помочь свалить сухую сосну. Говорит, в ней кто-то стучит.", "A woodcutter asks for help felling a dead pine. Says something knocks inside it.",
   [o("Помочь", "Help", gold=15, hp=-4), o("Срубить и посмотреть", "Fell it and look", trophy="region", chance=0.5, fail={"hp": -9}), o("Отказать", "Refuse")], "forest")
ev("antlers", "На поляне – рога, сброшенные лешим. Вокруг ни одной птицы.", "In a clearing lie antlers a leshy has shed. Not a single bird about.",
   [o("Забрать", "Take them", charm="random", curse=1), o("Сжечь", "Burn them", card="fakel", hp=-2), o("Обойти поляну", "Go round the clearing")], "forest")
ev("forest_child", "На тропе сидит ребёнок и просит отвести его домой. Ноги у него во мху.", "A child sits on the path asking to be taken home. His feet are covered in moss.",
   [o("Отвести", "Take him home", gold=25, chance=0.5, fail={"hp": -10, "curse": 1}), o("Дать хлеба и уйти", "Give him bread and leave", charm="random", chance=0.3, fail={}), o("Ткнуть железом", "Prod him with iron", learn="weak")], "forest")
ev("bee_tree", "Дупло, полное дикого мёда. Гул внутри ниже, чем у пчёл.", "A hollow full of wild honey. The hum inside is lower than bees'.",
   [o("Взять мёд", "Take the honey", heal=10, chance=0.6, fail={"hp": -8}), o("Окурить и взять", "Smoke them out", heal=5, card="common"), o("Не трогать", "Leave it")], "forest")
ev("hermit", "Отшельник предлагает обменять вашу карту на свою. «Всё равно умрёшь – так с хорошей».", "A hermit offers to trade one of your cards for his. \"You'll die anyway – may as well with a good one.\"",
   [o("Обменять", "Trade", remove="basic", card="class"), o("Попросить благословения", "Ask for a blessing", max_hp=3), o("Пройти мимо", "Walk past")], "forest")
ev("toll_bridge", "Мост перегорожен. Сторож хочет денег, а глаза у него жёлтые.", "The bridge is barred. The keeper wants money, and his eyes are yellow.",
   [o("Заплатить 20", "Pay 20", gold=-20, need_gold=20), o("Пройти силой", "Force your way", hp=-8, gold=12), o("Вброд", "Ford the river", hp=-4)], "forest")
ev("manor_ball", "В пустой усадьбе играет музыка. В окнах – танцующие тени.", "Music plays in an empty manor. Dancing shadows in the windows.",
   [o("Войти", "Go in", charm="random", chance=0.5, fail={"hp": -10}), o("Заглянуть в окно", "Look through the window", learn="weak"), o("Уехать", "Ride on")], "manor")
ev("crypt_door", "Дверь склепа приоткрыта. Изнутри тянет теплом.", "The crypt door is ajar. Warmth seeps out from inside.",
   [o("Войти с факелом", "Go in with a torch", gold=35, hp=-6), o("Заколотить дверь", "Nail the door shut", max_hp=2), o("Уйти", "Leave")], "manor")
ev("governess", "Гувернантка просит отвезти письмо в город. Конверт запечатан чёрным воском.", "A governess asks you to take a letter to town. The envelope is sealed in black wax.",
   [o("Взять письмо", "Take the letter", gold=20, curse=1), o("Вскрыть", "Open it", note=1, rumor=1), o("Отказать", "Refuse")], "manor")
ev("estate_sale", "На торгах распродают имущество умершего барина. Дёшево. Подозрительно дёшево.", "The late master's estate is being auctioned. Cheap. Suspiciously cheap.",
   [o("Купить шкатулку (20)", "Buy the box (20)", gold=-20, need_gold=20, charm="random"), o("Купить книгу (10)", "Buy the book (10)", gold=-10, need_gold=10, card="class"), o("Посмотреть и уйти", "Look and leave")], "manor")
ev("gravedigger", "Могильщик просит помочь закопать гроб. Гроб стучит.", "A gravedigger asks for help burying a coffin. The coffin knocks.",
   [o("Закопать", "Bury it", gold=15, curse=1), o("Открыть", "Open it", trophy="region", hp=-6), o("Вбить кол и закопать", "Drive a stake and bury it", card="kol")], "manor")
ev("portrait_sale", "Старьёвщик продаёт портрет. Глаза на нём следят за вами.", "A junk dealer sells a portrait. Its eyes follow you.",
   [o("Купить (15)", "Buy it (15)", gold=-15, need_gold=15, charm="lantern_glass"), o("Порезать холст", "Slash the canvas", learn="weak", hp=-2), o("Отвернуться", "Turn away")], "manor")
ev("blind_priest", "Слепой поп у ворот погоста. «Ты от Приказа? Отпущу тебе один грех».", "A blind priest at the churchyard gate. \"From the Prikaz? I'll absolve one sin.\"",
   [o("Исповедаться", "Confess", remove="curse"), o("Пожертвовать 10", "Donate 10", gold=-10, need_gold=10, max_hp=4), o("Промолчать", "Say nothing")], "manor")
ev("buyer_road", "На перекрёстке стоит Скупщик. Будто ждал. «Подвезти? Нам по пути».", "The Buyer stands at the crossroads. As if he'd been waiting. \"A lift? We're going the same way.\"",
   [o("Сесть в его бричку", "Get in his gig", gold=30, curse=1), o("Продать ему тайну", "Sell him a secret", gold=15, note=1), o("Идти пешком", "Walk", hp=-3)])
ev("rain", "Ливень. До деревни далеко, у дороги – пустой сарай.", "A downpour. The village is far; there's an empty shed by the road.",
   [o("Переждать в сарае", "Wait it out in the shed", heal=8, chance=0.8, fail={"hp": -5}), o("Идти дальше", "Keep going", hp=-3, gold=5)])
ev("smith", "Кузнец у дороги правит подковы. «Могу и твоё железо поправить».", "A roadside smith is mending horseshoes. \"I can fix your iron too.\"",
   [o("Перековать (15)", "Reforge (15)", gold=-15, need_gold=15, card="class"), o("Купить подкову (10)", "Buy a horseshoe (10)", gold=-10, need_gold=10, charm="horseshoe"), o("Поблагодарить", "Thank him")])
ev("dead_horse", "Ваша лошадь пала ночью. На шее – две точки.", "Your horse died in the night. Two marks on its neck.",
   [o("Идти пешком", "Go on foot", hp=-6), o("Купить новую (25)", "Buy another (25)", gold=-25, need_gold=25), o("Выследить, кто это", "Track whoever did it", trophy="region", hp=-9)])
ev("gamblers", "Ямщики играют в кости. Зовут. «Ставь, сколько не жалко».", "Coachmen playing dice. They call you over. \"Stake whatever you can spare.\"",
   [o("Ставка 20", "Stake 20", need_gold=20, gold=20, chance=0.5, fail={"gold": -20}), o("Смотреть за руками", "Watch their hands", learn="weak", chance=0.3, fail={}), o("Отказаться", "Decline")])
ev("wounded_hunter", "Раненый охотник из другого Приказа. Клеймо на его ремне – три черты под дугой.", "A wounded hunter from another Prikaz. The brand on his belt – three slashes under an arc.",
   [o("Перевязать", "Bandage him", hp=-3, charm="random"), o("Расспросить про клеймо", "Ask about the brand", note=1), o("Забрать его сумку", "Take his satchel", card="class", curse=1)])
ev("night_market", "Ночная ярмарка в поле. Торговцы без теней.", "A night fair in a field. Traders with no shadows.",
   [o("Купить оберег (25)", "Buy a charm (25)", gold=-25, need_gold=25, charm="random"), o("Продать кровь", "Sell blood", max_hp=-4, gold=35), o("Уйти до рассвета", "Leave before dawn")])
ev("shrine", "Придорожный крест, обвешанный лентами. Под ним – подношения.", "A wayside cross hung with ribbons. Offerings beneath it.",
   [o("Оставить серебро (5)", "Leave silver (5)", gold=-5, need_gold=5, heal=6), o("Взять подношения", "Take the offerings", gold=12, curse=1), o("Помолиться", "Pray", heal=3)])
ev("cripple", "Калека просит милостыню. У него нет рук, а пальцы шевелятся в рукавах.", "A cripple begs alms. He has no arms, yet fingers move in his sleeves.",
   [o("Подать 5", "Give 5", gold=-5, need_gold=5, charm="random", chance=0.4, fail={}), o("Проверить серебром", "Test him with silver", learn="weak"), o("Пройти мимо", "Walk past")])
ev("old_bestiary", "В трактире забыта книга – бестиарий с пометками. Почерк знакомый.", "A book left behind in a tavern – a bestiary with notes. The handwriting is familiar.",
   [o("Прочитать", "Read it", note=1, learn="weak"), o("Продать хозяину (10)", "Sell it to the landlord (10)", gold=10)])
ev("soldiers", "Солдаты ищут дезертира. Требуют бумаги.", "Soldiers hunting a deserter. They ask for your papers.",
   [o("Показать грамоту", "Show the warrant", gold=-5), o("Помочь искать", "Help them search", gold=20, hp=-5), o("Свернуть в лес", "Turn into the woods", hp=-2)])
ev("mill_bread", "Мельничиха даёт хлеб в дорогу. «От нечисти избавил – дай тебе Бог здоровья».", "The miller's wife gives you bread for the road. \"You rid us of the unclean – thank you for that.\"",
   [o("Взять", "Take it", heal=8), o("Отказаться и спросить про прежнего охотника", "Refuse and ask about your predecessor", note=1)])
ev("fog", "Туман такой густой, что лошадь встаёт. Впереди кто-то идёт – вашей походкой.", "Fog so thick the horse stops. Someone walks ahead – with your gait.",
   [o("Догнать", "Catch up", charm="random", chance=0.4, fail={"hp": -8}), o("Ждать, пока рассеется", "Wait for it to lift", heal=3), o("Свернуть", "Turn off", gold=-5)])
ev("ignat_cache", "Под мостом – схрон. Узел перевязан так, как вязал Игнат.", "A cache under the bridge. The bundle is tied the way Ignat tied his.",
   [o("Развязать", "Untie it", charm="ignat_flask"), o("Оставить: он может вернуться", "Leave it: he may come back", note=1)])
ev("bonfire", "Костёр ряженых. Пляшут в звериных масках. Одна маска – не маска.", "A mummers' bonfire. They dance in beast masks. One mask is not a mask.",
   [o("Плясать с ними", "Dance with them", heal=5, chance=0.6, fail={"hp": -7, "curse": 1}), o("Указать на него", "Point it out", trophy="region", hp=-6), o("Уйти в темноту", "Go into the dark")])
ev("teacher", "Отставной охотник учит деревенских ребят. Просит показать приём.", "A retired hunter teaching village boys. He asks to see a move of yours.",
   [o("Показать", "Show him", card="class"), o("Поучиться у него", "Learn from him", remove="basic", max_hp=2), o("Отказать", "Refuse")])
ev("seam_dream", "Вам снится шов. Длинный, через всю грудь. Нитка ещё влажная.", "You dream of a seam. Long, across your whole chest. The thread is still wet.",
   [o("Потянуть за нитку", "Pull the thread", max_hp=-3, charm="seam_thread"), o("Проснуться", "Wake up", heal=2)])

(ROOT / "data" / "events.json").write_text(json.dumps({"_doc": __doc__, **EV}, ensure_ascii=False, indent=1), encoding="utf-8")
print("events", len(EV))
