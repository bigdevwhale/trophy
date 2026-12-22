# Трофей (Trophy)

A single-player card roguelike about a monster hunter who takes monsters apart. Godot 4.5.1 (GL Compatibility), landscape and portrait (phone). The design brief is in `PROMPT.md`.

## What is in the game

- **20 ordinary monster families** have 120 parts. Every part acts on its own and gives a trophy card. Each family has a habit, a weakness and a material that enrages it.
  - The marshes now include rusalki, water masters and bog walkers.
  - The Black Forest now includes kikimoras, shishigas and frost walkers.
  - The manors now include bathhouse spirits, noonwraiths, moras and hearth keepers.
  - After the first run, each board offers distinct families. In regular hunts, one slot goes to a family missing from the bestiary if any are available in that district.
- **8 great beasts** fight in their own lairs (`art/bg/lair_<beast>.jpg`, the Miller in `sc_lair_miller.jpg`; jobs `bg_lair_*` in `tools/jobs_full.py`), each with their own rule and their own part: the Miller (rising water), the Pack Leader (the pack), the Mistress (manners), the Master of the Wood (the thicket), the Queen (the swarm), the Bell-Ringer (the toll), the Nanny (the lullaby), the Tavern-Keeper (on credit).
- **5 classes**:
  - Open from the start: Executioner, Alchemist, Trapper.
  - Unlocked: the Conjurer (pays with blood, sews trophies onto himself) and the Inquisitor (faith, prayers strike the body past cover).
- **A run** crosses three districts: the marshes, the Black Forest, and the manors and churchyards.
  - Each district has its own map, villages, places of battle and families.
  - At each crossing, take the high road for one of 40 events, pay 28–44 silver to skip the next job, or hunt an extra cursed beast. The great beast waits at the end.
  - Cursed jobs also appear before villages. Sever the marked part by the end of turn three and win to earn a rare charm. The curse can drain health through guard, strengthen the beast or weaken the next hand.
  - Second Wind, Storm and Reaping are no longer rules of every fight. Each comes with its own charm: the Last Breath Locket, the Thunderstone and the Reaper's Sickle. Without the charm, the combo never triggers. Until the hunter owns one of the three, the first ordinary charm offered (shop, event or mastery start) is always one of them.
  - The first run ends at the Miller at dusk. He has 100 HP, a visible 16 HP millstone and no tail. Later runs use the full five-part boss with 150 base HP.
  - With hints enabled, the first run asks one packing question: which material to rely on. Materials backed by clues are marked: the one most signs point to as "by the clues", the others as "maybe". The satchel is packed around the choice, or around the clues with Trust the clues. Choose Edit satchel for full control.
  - After the first run, later boards offer a chase or vigil alongside investigations. Choose Rush for an extra card and power or Scout for 8 guard and two reveals. In a chase, win within four turns or collect half pay. In a vigil, protect the flame for four turns or win sooner. Enemy blows grow by 2 per turn. Two damaging enemy replies put out the flame for half pay. Multiple hits in one reply count only once.
  - A village story in regular runs leads to one of three named opponents on a later forest board. Helping grants 8 opening guard against that opponent. Taking payment grants 20 silver immediately. Each beast has a distinct ability tied to a visible part.
  - Each board offers a quiet, an ordinary and a dangerous job, marked with one to three drops on the tabs. A quiet job has one part fewer and pays 6 less. A dangerous job has one part more and pays 12 more. Places do not repeat on a board: each district has three (the swamp: Mill Pond, Bog Causeway and Peat Bog, where fire blows deal 3 more). A chase or vigil is taken from an ordinary-risk job, so its +15 never stacks with the danger bonus. Compare jobs by type, risk and pay, tap resource counters for details and use Clue details to review active bonuses without spending a search. Fight results show the opponent and trophies. The trophy wall opens full portraits of defeated great beasts.
  - Once during a full regular run, a visitor offers a pact. Ember Heart exchanges one card for one power each turn. Dead Mirror carries up to 8 unused guard between turns at the cost of one opening power. Bone Debt adds 5 damage to card hits on parts and subtracts 3 on the body. Accept or decline for the rest of the run.
  - With its charm, Storm triggers once per combat after damaging weakness hits with three distinct materials in a turn. It grants 2 power, draws up to two cards and hits every intact part for 8. With its charm, Reaping triggers after gaining guard from a card and collecting two new trophies in the same turn. It grants 4 guard and +12 to the next direct body hit.
  - After the first run, beasts grow tougher along the run: bodies +6% in the Black Forest, +12% and +1 to every blow in the manors. Silent Years 11 adds another +1 to every blow and 12 adds 6% body health. Huts restore 16% health after a hunt instead of 20%.
- **Content**:
  - 70 cards, 21 of them common to every class.
  - 53 regular and boss charms in `data/charms.json`, plus five marked trophy charms and three full-haul charms in `data/hunt.json`.
  - 188 clues in `data/clues.json`. Testimony can lie, and a lie names a look-alike of the district. Most family signs name two families whose materials clash. Foreign parts come from the district, usually from a look-alike (`TWIN_PART`), and a trace searched third shows a sign of the body itself.
  - Ignat's notes: 15.
  - Chapters 1–4 and four endings, then Ignat's workshop.
- **Between runs**:
  - Ignat's notebook grants one ink per regular run, plus one each for completing four hunts, defeating the boss and each victory with a broken curse. Upgrade starting guard, healing on the first trophy or weakness damage for 1, 3 and 6 ink per rank. One lesson applies for the whole run. Daily hunts neither award ink nor use lessons.
  - The bestiary, filled in from what you saw.
  - The Buyer's memory: parts you sold come back on monsters, carrying your brand.
  - Class mastery.
  - "Глухие годы" (Silent Years): 12 difficulty levels.
  - The hunt of the day.
  - The trophy wall.
  - Mid-run save.

## Interface

The shared typeface is Alegreya, with variable weights and lining figures. The font licence is in `art/type/OFL-Alegreya.txt`. Painted surfaces are drawn in `game/binding.gd`. In a landscape fight narrower than 1500 px the journal folds into a button, like on the phone, so the beast and the hand get the room. Mentor notes pick a spot that covers neither the highlighted target, nor buttons, nor the creature and the hand (group `coach_avoid`). Android supports automatic rotation. Open All families in the bestiary to jump to a portrait. Each entry has tabs for discovered parts and clues. Tap a part to inspect its trophy card.

## Music

The title theme continues through the opening story and the prologue. The hut, order board and village share a theme. Settings keep the theme of the screen they came from. The Buyer has his own music in both the prologue and the village. Leaving him restores the local theme.

The trail, packing, reward, crossroads and road follow `run.region()`. The marshes use `marsh`, the Black Forest uses `forest` and the manors use `manor`. Wind continues underneath. In an ordinary fight the wind stops and the same theme plays on at 70% (`FIGHT_LEVEL` in `game/sound.gd`), under breath, drips and creaks. A great beast gets `boss` instead of these intermittent sounds. The end of a run starts `ending` once. The closing story and the trophy wall reached from it share that playback. Opening the wall from the hut keeps the hut theme.

The Snd autoload changes themes on the Music bus in turn: the old one fades out, then the new one fades in, so two keys never sound together. The volume defaults to 60% even for older saves. Android pauses playback and any active fade while the app is in the background. A missing track fades to silence.

Run `python tools/music.py` with FFmpeg and libvorbis installed. Put local WAV or MP3 masters in `audio/music/src/` using the track names. WAV takes priority. Missing sources leave existing OGGs alone. The cue sheet in the script is specific to these recordings, including the sung response in `boss`. Update the cues for different takes. To rebuild one track, run `python tools/music.py boss`. Import the OGGs in Godot after rebuilding.

The seven loops overlap the tail with the head using equal-power gains. The overlap is four seconds, shortened to one bar for `manor` and `boss`. The ending fades out. The script checks the decoded stereo 44.1 kHz Vorbis files against −18 LUFS (−16 for `boss`), a −1.5 dBTP ceiling and a combined 15 MB budget. Run `python tools/music.py --previews` to hear the last and first five seconds of each encoded loop in `build/music/all-seams.wav`.

## Navigation

Open Tutorial on the title screen to practise packing and combat. Open Rules from the title or the hut. Tap a card for an animated example or try a question on the six introductory pages. Six introductory topics are always available. New entries appear as you encounter them. Contents opens the list.

Swipe horizontally or use the arrows on book pages, class selection, clues and narrow order boards. Packing has tabs for the bag, reserve and arsenal. Once a zone holds five kinds of cards, a wooden strip filters it by kind and round seals by material (or the clues' materials); while a filter is on, the hint line shows the count and clears it. With the satchel full, tapping an arsenal card lists what each swap would change; tapping one compares both cards side by side before the swap. Bestiary · weaknesses lists the parts already seen and every family of the district with its weakness (once learned or pointed to by a clue), its foreign material and how many matching cards are packed. Long screens support dragging and Up/Down buttons. Android Back or Escape dismisses the active sheet or cancels a card selection before leaving a screen.

## Combat and controls

At the well, guess the family from the tracks for an extra point of power on the opening turn. There is no penalty in the prologue. Winning with both trophies adds 15 silver to the first regular run, on top of the decision at the Buyer.

On regular jobs, inspect at least one place to predict the family. Change or withdraw your guess on the trail or while packing. A correct guess grants one opening power and reveals one hidden part if available. A wrong guess costs one opening card. The reward sheet identifies false testimony you heard. Win with the right guess despite a lie for 10 extra silver.

From the third hunt, inspect a place to reveal any mutation. Iron Bark adds 5 armour for the first turn and grants 8 guard when taken. Living Resin adds 5 part HP and heals up to 6 HP when taken.

The last unique trophy grants 4 guard and heals up to 4 HP. Guard earned on the monster's turn applies next turn. Win a job with every trophy for 15 extra silver. The first such win per run also grants the charm shown on the board. Tap the reward for details. Raven Feather gives an extra card and power next turn after taking a trophy. Wolf Beads add 2 damage to card strikes against parts per trophy this fight. Miller’s Mirror adds half your guard to card strikes against the body, capped at 8.

The first search is safe. Each further search grants either one power (claws) or six guard (shield) for the opening turn. Searching still advances the night. Six optional encounters can interrupt a search. Payment and healing take effect immediately, while combat bonuses and penalties last for the current hunt. A saved game remembers the decision and any pending hunt reward.

On the second, fourth and sixth boards, one order carries a rare trophy. Recover the marked part and take it to the Buyer. Choose a free charm for this run, double base sale value, or the usual card processing. The trap charm is exclusive to the Trapper.

The prologue sale adds 20 silver to the first regular run. Keeping the trophy brings it into that run instead. In later runs, sold parts can reappear with four extra HP. Survive the hunt with the branded trophy to reclaim it for 15 extra silver and remove one matching sale from circulation.

Tap a targeted card to preview remaining health, then tap a ring on the creature, its label or the dot on the painted body. A thin thread links each label to its place on the body. The points are placed by hand per painting in `data/rig.json` (`combat`). Red marks the next attacker. Tap again to cancel. A question mark keeps hidden information secret. Hold a card to read its full effect. The status strip estimates health loss if you end the turn now. Hidden parts and deceptive enemies can leave that loss unknown.

On the trail, both the wax seal and the place name open a location. The note explains the cost of the next search. Duplicate cards form stacks. Tap to move one copy. Gold tabs mark materials suggested by clues. Packing remembers the scroll position and expanded clues while you move cards.

## Layout

- `data/*.json`: all content (families, bosses, cards, classes, places, clues, charms, events, story, rig).
- `game/battle.gd`: the fight rules: parts, habits, beast rules, places, charms, classes.
- `game/run.gd`: one run: districts, orders, the trail, rewards, the village, the road, charms, the end of the run.
- `game/meta.gd`: what is remembered between runs (chapters, open beasts and classes, mastery, the wall, endings).
- `game/main.gd`: every screen; `battle_view.gd` and `monster_view.gd`: the fight; `ui.gd`: shared drawing; `sound.gd`: sounds.
- `tests/rules.gd`: rule checks and balance per class and family. It fails when two classes fight alike or a family falls outside its win corridor (see "What the tests hold" below).
- `tests/trail_sim.gd`: what the trail is worth: the bot packs from the clues alone and fights honestly, without seeing through silhouettes.
- `tests/run_sim.gd`: whole runs played by the bot.
- `tests/rotation.gd` checks the tutorial, target selection across a window resize, and a rules exercise. Run with a window.
- `tests/screens.gd`: screenshots of every screen in both orientations.
- `tools/gen_art.py` and `tools/jobs_full.py`: art through the Codex CLI, with `art/style/gouache.png` attached to every request.
- `tools/cut.py`: keying, splitting pairs, rig measurement.
- `tools/district_sprites.gd` extracts the ten additional families and their 60 parts from four transparent sheets under `art/raw/districts/`. The prompts are in `art/raw/districts/prompts.md`.
- `tools/content_*.py`: content generators.
- `tools/sfx.py`: procedural sounds.

## Commands

```
play.cmd
godot --headless --path . --resolution 540x1170 -s tests/usability.gd
godot --headless --path . --resolution 540x1170 -s tests/navigation.gd
godot --headless --path . --install-android-build-template --export-debug Android build/trophy-folk.apk
godot --headless --path . -s tests/rules.gd          # TROPHY_N = fights per line (default 80)
godot --headless --path . -s tests/run_sim.gd        # TROPHY_RUNS = runs per class, TROPHY_YEARS = difficulty
godot --headless --path . -s tests/hunt.gd           # encounters, saves, special orders, Buyer and first Miller
godot --headless --path . -s tests/music.gd          # score, settings, combat, pause and missing tracks
godot --headless --path . -s tests/paths.gd          # crossroads, curses, Second Wind, notebook and retry
godot --headless --path . -s tests/wilds.gd          # starter satchel, timed jobs, pact saves and combo chains
godot --headless --path . -s tests/legends.gd        # village choices, rivals, flame, rewards and portraits
godot --headless --path . -s tests/panoramas.gd      # crossroads, clue review, story choices and endings in both languages
godot --headless --path . -s tests/districts.gd      # family coverage, regional boards, habits, gallery and trophies
godot --headless --path . -s tests/trail_sim.gd      # TROPHY_ORDERS = orders per class and district (default 96: at 32 the 0–8 point corridor was within noise)
godot --headless --path . -s build/dbg/classes.gd   # quick class table: TROPHY_N, TROPHY_STYLES=balanced,greedy,cautious
sh tools/shots.sh                                    # screenshots -> build/screens/
python tools/gen_art.py [job ...]                    # missing images -> art/raw
python tools/cut.py                                  # layers -> art/bodies, art/parts, art/ui; rig -> data/rig.json
godot --headless --path . --import                   # after new art or fonts
```

Godot: `%LOCALAPPDATA%\Temp\gemmine-godot-4.5.1\Godot_v4.5.1-stable_win64_console.exe`.

Set `TROPHY_FIRST=1` and `TROPHY_RUNS=32` for `tests/run_sim.gd` to compare three play styles on the same first-run seeds. This benchmark uses one search per order, skips optional encounters, uses the packing button's logic and starts without prologue rewards.

Set `TROPHY_PATH` to `road`, `ferry` or `detour` for full runs in `tests/run_sim.gd`. The default is `road`. Set `TROPHY_DECLINE=1` to decline the visitor's offer. Trail simulations compare investigation jobs only and use the same seed for packing ties on each strategy.

## What the tests hold

`tests/rules.gd` plays every class against every family with three bots: greedy (takes every part), cautious and balanced (in between).

- **Classes fight differently.** On the balanced bot each class leads in the number its combat rule is about:
  - Executioner: the hardest single blow.
  - Alchemist: the most trophies and the least damage into the body.
  - Trapper: the longest fights.
  - Conjurer: the shortest fights and the least health left.
  - Inquisitor: the fewest trophies and the most health kept.

  Every two classes are also apart on at least one of these: 0.4 trophies, 1 turn, 10% body share, 3 damage in the hardest blow.
- **Families are fair.** Averaged over the classes, greedy wins 55–90% against each family and cautious 85% or more. No class wins less than 55% against any family, even playing cautiously.

`tests/trail_sim.gd` follows the brief's rule: packing by the most likely guess beats packing by the first clue, but only a little (0–8 points). Packing blind is at least 5 points worse. The truth beats any guess. A third place costs at most 12 points. It also reports how often a careful reader has the family alone at the top after the free clue and 0–3 places: about 30/50/68/82%. Before look-alikes it was 52/73/88/93%: the first place gave the beast away and the third was never needed.

## Balance changes and why

- **Executioner.** Overkill on a part goes into the body; Execution sends it twice. His starting arsenal has the Maul (3 power, 22 damage) instead of one Strike. His rule was only "carry power", and on the numbers he fought like the Inquisitor and the Conjurer.
- **Alchemist.** The reaction deals 9, not 6, so priming a part pays off and the Alchemist becomes the class that takes parts apart.
- **Trapper.** A part taken off by a trap adds no ferocity. This gives traps a reason to be the way to cut. He starts with 33 health and a Torch in place of one Strike: on whole runs he trailed the other classes by 10–20 points.
- **Conjurer.** The Whisper no longer skips a turn: the part strikes its own body instead ("чужая воля" from the brief).
- **Inquisitor.**
  - Faith: +1 for a turn without striking a part, plus faith on every turn of the beast, one for each whole part beyond the first (cap 8). A severed part breaks all faith.
  - Prayers ignore a spirit's anchors (they are exorcism).
  - A prayer's wound does not heal until the beast's turn ends.
- **Family bodies.**
  - Dead: ×0.73. They do not bleed, so a greedy hunter had to hack the body under agony and won 27–52%.
  - Upyrs: ×0.9.
  - Wolves: ×0.93.
  - Spirits: ×1.27, part blows +1.
  - Swarm: ×1.17, part blows +1.
  - Changelings: ×1.12.
  - Witches: ×1.08.
- **Dead of night.** The body is 10% tougher, not 20%. At 20% the third place on the trail was never worth its time.
- **Swarm, changelings and spirits.** Bodies +3–5 health: after the Trapper buff the greedy bot crossed the 90% ceiling against them.
- **Inquisitor and Conjurer.** Inquisitor health 32 → 30, Conjurer 28 → 29 (still the lowest). Bot win rate per class, 120 runs: years 0 – 40–47%, years 12 – 5–7%.
- **Bot scoring.** Poison and marks count as damage still to come on the part (poison n deals n + (n-1) + … + 1, a mark about two more blows), not a flat bonus per point.
- **Shop prices.** A card costs by the power it asks: a 1-power common card 30, ±6 for every power above or below, class cards +12 (Flint 24, Strike 30, Boar Spear 36, Maul 42).
- **Card engravings.** 16 cards that used to share a generic woodcut have their own object on a second sheet, `art/ui/equipment2.png` (`card.gd` EQUIPMENT2). Drawn with `python tools/gen_tools.py` (Codex, the first sheet as style reference) and packed with `python tools/gen_tools.py --sheet`.
- **Upright fights.** On a phone the part plaques stand in a row over the beast and beside the body label, not at its sides, so nothing covers the painting.
- **Road events.** The scene picture is a third of the screen high and tutorial notes keep off it.
- **Phone hand.** Cards overlap a little more in the fan, so each is about 8% larger; the chosen card rises at 120%.
- **Free tutorial notes.** On a wide screen a note with no target tries a narrow 290 px form beside a centred column and keeps whichever covers fewer buttons.
- **Buttons.** A button falls back to the paint smear only under 96 px; the shop's Buy buttons are planks like the rest.
- **Village haul.** The trophies in the satchel sit on a dark plaque under the title, captioned, with a link to the Buyer.
- **Not changed.** The weakness bonus stays +3: at +5 the trail test showed no difference. The proof fight is untouched.

