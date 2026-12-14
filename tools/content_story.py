"""Story for the full game: Ignat's notes up to 15, districts, lairs of every beast, chapters 2-4, the four endings, the workshop."""
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
P = ROOT / "data" / "story.json"
st = json.loads(P.read_text(encoding="utf-8"))

NOTES = [
    ["Лешего не руби у дерева. Он из дерева.", "Don't cut a leshy by a tree. He's made of tree."],
    ["Духа держит дом. Разбери дом – дух уйдёт сам.", "A spirit is held by the house. Take the house apart and the spirit leaves by itself."],
    ["Подменыш врёт глазами. Смотри на руки.", "A changeling lies with its eyes. Watch its hands."],
    ["С бесом не торгуйся. Даже если выгодно. Особенно если выгодно.", "Don't bargain with an imp. Even if it pays. Especially if it pays."],
    ["Мертвяк бьёт и без руки. Отрубил – отойди.", "The dead strike even without an arm. Cut it off – step back."],
    ["Рой не кончается. Кончается матка.", "A swarm never ends. The queen does."],
    ["Скупщик спрашивал про шов. Я не сказал. Он улыбнулся, как будто я сказал.", "The Buyer asked about the seam. I didn't tell him. He smiled as if I had."],
    ["Шов идёт через всю грудь. Я его не шил. Я помню, как его шили.", "The seam runs across my whole chest. I didn't sew it. I remember it being sewn."],
    ["Не хватает одной части. Он собирает. Я тоже собирал. Для него.", "One part is missing. He collects. So did I. For him."],
    ["Если читаешь это – не продавай ему последнюю. Или продай. Я уже не знаю, что правильно.", "If you are reading this – don't sell him the last one. Or do. I no longer know what's right."],
]
st["notes"] = st["notes"][:5] + NOTES

st["regions"] = {
    "swamp": {"ru": "Болотная волость", "en": "The Marsh District", "village": "village", "map": "map",
              "arrive": ["sc_swamp", "Болота. Здесь на ночь запирают скотину в избе и не ходят к воде.", "The marshes. Here they lock the cattle inside the hut at night and keep away from the water."]},
    "forest": {"ru": "Чёрный лес", "en": "The Black Forest", "village": "village_forest", "map": "map_forest",
               "arrive": ["village_forest", "Чёрный лес. Дороги здесь меняются за ночь, а углежоги не спрашивают, откуда вы.", "The Black Forest. The roads here change overnight, and the charcoal burners don't ask where you're from."]},
    "manor": {"ru": "Усадьбы и погосты", "en": "Manors and Churchyards", "village": "village_manor", "map": "map_manor",
              "arrive": ["village_manor", "Усадьбы. Господа уехали, слуги остались. Покойники тоже.", "The manors. The masters have left, the servants stayed. So have the dead."]},
}
st["road"] = ["sc_road_event", "Дорога в следующую волость.", "The road to the next district."]
st["lairs"] = {
    "miller": ["sc_lair_miller", "Мельница стоит в чёрной воде. Колесо крутится, хотя ручей давно высох.", "The mill stands in black water. The wheel turns, though the brook dried up long ago."],
    "vozhak": ["burelom", "Бурелом. Вой со всех сторон сразу. Вожак выходит последним – седой, огромный, на двух ногах.", "The windfall. Howling from every side at once. The leader comes out last – grey, huge, on two legs."],
    "barynya": ["hall", "Барская зала. Свечи горят ровно. Барыня сидит во главе стола под вуалью и ждёт гостя.", "The manor hall. The candles burn steady. The Mistress sits at the head of the table, veiled, waiting for her guest."],
    "hozyain": ["ovrag", "Овраг. Деревья сходятся над головой. Хозяин леса стоит, и лес стоит с ним.", "The ravine. Trees close overhead. The Master of the Wood stands, and the wood stands with him."],
    "matka": ["gat", "Гать в тумане. Под настилом гудит. Матка поднимается из сот, и с ней – весь рой.", "The causeway in fog. Humming beneath the planks. The Queen rises from her comb, and the whole swarm with her."],
    "zvonar": ["chapel", "Разорённая часовня. Колокол качается сам. Звонарь спускается с колокольни, не касаясь лестницы.", "The ruined chapel. The bell swings by itself. The Bell-Ringer comes down from the tower without touching the ladder."],
    "nyanka": ["hall", "Детская. Колыбель качается, веретено крутится. Нянька поёт, и вам хочется спать.", "The nursery. The cradle rocks, the spindle spins. The Nanny sings, and you want to sleep."],
    "shinkar": ["pogost", "Шинок на погосте. Шинкарь открывает книгу: «Вы у меня давно записаны».", "A tavern in the churchyard. The Tavern-Keeper opens his ledger: \"You've been in my book a long while.\""],
}
st["chapters"] = {
    "2": [["sc_chapter2", "Приказ отправляет вас дальше – в Чёрный лес и к усадьбам. Мельник был не один.", "The Prikaz sends you further – into the Black Forest and to the manors. The Miller was not alone."],
          ["sc_chapter2", "В бестиарии Игната – новые пометки. Он их не писал. Чернила свежие.", "New notes in Ignat's bestiary. He didn't write them. The ink is fresh."]],
    "3": [["sc_chapter3", "Скупщик ждёт вас на каждом перекрёстке. Он больше не делает вид, что проезжал мимо.", "The Buyer waits at every crossroads. He no longer pretends to be passing by."],
          ["sc_ignat_notes", "Последние записи Игната – про шов. Про то, что он собирал. И для кого.", "Ignat's last notes are about the seam. About what he collected. And for whom."]],
    "4": [["sc_seam", "Вы находите Игната. Вернее, то, что Скупщик из него собирает. Шов через всю грудь. Не хватает одной части.", "You find Ignat. Or rather, what the Buyer is assembling from him. A seam across the whole chest. One part is missing."],
          ["sc_draft", "«Вы принесли последнюю, – говорит Скупщик. – Я знал. Вы аккуратно работаете».", "\"You've brought the last one,\" says the Buyer. \"I knew you would. You work neatly.\""]],
}
st["endings"] = {
    "burn": [["sc_end_burn", "Вы поджигаете мастерскую. Скупщик смотрит из темноты и не мешает. «Жаль. Это была хорошая работа».", "You set the workshop alight. The Buyer watches from the dark and does not stop you. \"A pity. It was good work.\""],
             ["sc_end_burn", "Игнат горит молча. Утром на пепелище – только нитки.", "Ignat burns in silence. In the morning there is nothing on the ashes but thread."]],
    "give": [["sc_end_give", "Вы отдаёте часть. Скупщик пришивает её сам – быстро, аккуратно.", "You hand over the part. The Buyer sews it on himself – quickly, neatly."],
             ["sc_end_give", "Игнат открывает глаза. Смотрит на вас. Встаёт и уходит в лес, не оглядываясь. Скупщик платит втрое.", "Ignat opens his eyes. Looks at you. Stands and walks into the forest without looking back. The Buyer pays three times over."]],
    "take": [["sc_end_take", "«Мне нужен кто-то, кто будет собирать дальше», – говорит Скупщик и снимает перчатки.", "\"I need someone to go on collecting,\" says the Buyer, and takes off his gloves."],
             ["sc_end_take", "Перчатки вам впору. Длинное пальто тоже. На следующем перекрёстке вас уже ждёт охотник.", "The gloves fit you. So does the long coat. At the next crossroads a hunter is already waiting for you."]],
    "none": [["sc_end_none", "Вы не продали ему ни одной части. Ему не из чего собрать последнюю.", "You never sold him a single part. He has nothing to make the last one from."],
             ["sc_end_none", "Скупщик стоит над пустым столом. «Аккуратно, – говорит он. – Очень аккуратно». И исчезает.", "The Buyer stands over the empty table. \"Neatly,\" he says. \"Very neatly.\" And he is gone."]],
}
st["ending_q"] = ["Скупщик протягивает руку за последней частью.", "The Buyer holds out his hand for the last part."]
st["ending_opts"] = {"burn": ["Сжечь мастерскую", "Burn the workshop"], "give": ["Отдать часть", "Give him the part"],
                     "take": ["Занять его место", "Take his place"], "none": ["Показать пустые руки", "Show your empty hands"]}
st["workshop"] = ["sc_workshop", "Мастерская Игната. Теперь она ваша. На стене – всё, что вы не продали.", "Ignat's workshop. Yours now. On the wall – everything you never sold."]

P.write_text(json.dumps(st, ensure_ascii=False, indent=1), encoding="utf-8")
print("notes", len(st["notes"]))
