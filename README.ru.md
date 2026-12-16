<div align="center">

<img src="docs/logo.png" width="96" alt="Трофей" />

# Трофей

### Карточный рогалик в духе народного хоррора: выследи зверя, собери сумку, разбери его на части

[Сайт](https://bigdevwhale.github.io/stillcraft/apps/trophy/) · [Скачать APK](https://github.com/bigdevwhale/trophy/releases/latest/download/Trophy.apk) · [English](README.md) · [Изменения](CHANGELOG.md)

</div>

Приказ посылает вас в волость, где кто-то топит скотину, звонит в колокол без звонаря и баюкает детей. Прочитайте следы, угадайте, кто это, соберите сумку против этого зверя, а в бою разберите его по частям. Каждая отсечённая часть становится трофеем на продажу, а зверь теряет её удар.

На русском и английском. Без рекламы, без покупок, без интернета.

<p align="center">
<img src="docs/screenshots/0-title.png" width="160" alt="Заставка">
<img src="docs/screenshots/1-trail.png" width="160" alt="След">
<img src="docs/screenshots/2-pack.png" width="160" alt="Сборы">
<img src="docs/screenshots/3-fight.png" width="160" alt="Бой">
<img src="docs/screenshots/4-boss.png" width="160" alt="Великий зверь в логове">
<img src="docs/screenshots/5-village.png" width="160" alt="Деревня">
</p>

## Как играть

- **След.** Осматривайте места в деревне и собирайте улики. Первый осмотр безопасен, а с каждым следующим наступает ночь и зверь становится сильнее.
- **Сумка.** Соль, железо, серебро, осина и огонь. Каждое семейство боится одного материала, а другой ему нипочём. Соберите двенадцать карт против зверя, которого, как вам кажется, вы выслеживаете.
- **Бой.** У зверя есть тело и части, у каждой части свой удар. Бейте по части, чтобы отсечь её и забрать трофей, или бейте в тело, чтобы закончить бой быстрее.
- **Доска заказов.** Тихие, обычные и опасные заказы, погони и ночные бдения. Соперники возвращаются с вашим клеймом.
- **Пять охотников.** Палач, Алхимик, Охотник, Заклинатель и Инквизитор, у каждого своё правило.
- **Цифры:** 28 семейств, 8 великих зверей в своих логовах, 70 карт, 53 оберега, 40 дорожных событий, 3 волости, 4 концовки и 12 лет растущей сложности.
- **Портретная и альбомная ориентация.**

## Сборка

Godot 4.5.1 (GL Compatibility). Откройте `project.godot` в редакторе или запустите проверки без окна:

```
godot --headless --path . -s tests/hunt.gd       # правила боя
godot --headless --path . -s tests/rules.gd      # характер классов и коридоры баланса
godot --headless --path . -s tests/run_sim.gd    # целые забеги, сыгранные ботом
sh tools/shots.sh                                # скриншоты всех экранов в build/screens
godot --headless --path . --install-android-build-template --export-debug Android build/trophy.apk
```

Заметки о дизайне, история баланса и полный список проверок (на английском) лежат в [docs/DESIGN.md](docs/DESIGN.md). Пакет: `com.trophy.game`. Тег `v*` собирает подписанный APK в GitHub Actions и публикует релиз с описанием из `CHANGELOG.md`.

## Лицензия

MIT. Шрифты: Alegreya, Kurale, Triodion, Ruslan Display, Marck Script, Bad Script и Neucha (SIL OFL, лицензии в `art/type`). Картинки сделаны с помощью нейросети, промпты лежат в `tools/gen_art.py`, `tools/jobs_full.py` и `tools/gen_tools.py`.
