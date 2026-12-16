<div align="center">

<img src="docs/logo.png" width="96" alt="Trophy" />

# Trophy

### A folk-horror card roguelike: track the beast, pack for it, take it apart

[Website](https://bigdevwhale.github.io/stillcraft/apps/trophy/) · [Download APK](https://github.com/bigdevwhale/trophy/releases/latest/download/Trophy.apk) · [Русский](README.ru.md) · [Changelog](CHANGELOG.md)

</div>

You are a hunter sent by the Prikaz to a district where something drowns cattle, rings bells by itself and sings children to sleep. Read the signs it left, guess what it is, pack your satchel for that one beast, and in the fight cut it apart piece by piece: every part you sever is a trophy to sell, and a blow the beast will not strike again.

In Russian and English. No ads, no purchases, no internet.

<p align="center">
<img src="docs/screenshots/0-title.png" width="160" alt="The title">
<img src="docs/screenshots/1-trail.png" width="160" alt="The trail">
<img src="docs/screenshots/2-pack.png" width="160" alt="Packing the satchel">
<img src="docs/screenshots/3-fight.png" width="160" alt="A fight">
<img src="docs/screenshots/4-boss.png" width="160" alt="A great beast in its lair">
<img src="docs/screenshots/5-village.png" width="160" alt="The village">
</p>

## How it plays

- **The trail.** Search places in a village for clues. The first look is safe; every look after it lets night fall and makes the beast stronger.
- **The satchel.** Salt, iron, silver, aspen and fire: each family fears one material and shrugs off another. Pack twelve cards for the beast you think you are hunting.
- **The fight.** The beast is a body with parts, each part with its own blow. Strike a part to sever it and take it as a trophy, or go for the body and end the fight sooner.
- **The board.** Quiet, ordinary and dangerous jobs, chases and vigils, rivals who come back with your brand on them.
- **Five hunters.** Executioner, Alchemist, Trapper, Conjurer and Inquisitor, each with a rule of their own.
- **Numbers:** 28 families, 8 great beasts in their own lairs, 70 cards, 53 charms, 40 road events, 3 districts, 4 endings and 12 years of growing difficulty.
- **Portrait and landscape.**

## Build

Godot 4.5.1 (GL Compatibility). Open `project.godot` in the editor, or run the checks headless:

```
godot --headless --path . -s tests/hunt.gd       # fight rules
godot --headless --path . -s tests/rules.gd      # class identity and balance corridors
godot --headless --path . -s tests/run_sim.gd    # whole runs played by a bot
sh tools/shots.sh                                # screenshots of every screen to build/screens
godot --headless --path . --install-android-build-template --export-debug Android build/trophy.apk
```

Design notes, balance history and the full list of checks are in [docs/DESIGN.md](docs/DESIGN.md). Package id: `com.trophy.game`. Pushing a `v*` tag builds a signed APK in GitHub Actions and publishes a release with the notes from `CHANGELOG.md`.

## License

MIT. Fonts: Alegreya, Kurale, Triodion, Ruslan Display, Marck Script, Bad Script and Neucha (SIL OFL, licences in `art/type`). Pictures were made with the help of a neural network; the prompts are in `tools/gen_art.py`, `tools/jobs_full.py` and `tools/gen_tools.py`.
