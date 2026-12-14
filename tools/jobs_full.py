"""Art jobs for the full game: the remaining seven families, seven more great beasts, places, maps, scenes.
Imported by gen_art.py (JOBS/STORY/OBJECTS are extended from here)."""

def jobs(BODY, PART, PAIR):
    J = {}
    # ---- upyr (vampires): weak aspen
    J["body_upyr"] = BODY + ("The body of an upyr, a risen vampire corpse: very tall, gaunt and grey-white, a rotten embroidered burial kaftan of a rich man, "
                             "dark stains down the chest, bare long feet, long lank black hair over the whole face.")
    J["upyr_fangs"] = PART + ("The lower half of a corpse's face to be laid over a face: grey bloodless lips drawn back from long thin needle fangs, "
                              "a dark stain on the chin. Seen from the front. Square 1:1.")
    J["upyr_wings"] = PART + ("A PAIR of bat-like membranous wings of a vampire, half spread, symmetrical, seen from the BACK of the monster as they rise behind "
                              "its shoulders: long finger bones, torn thin grey leathery membrane, the joined roots in the lower middle. Landscape 3:2.")
    J["upyr_gaze"] = PART + ("A narrow strip of grey forehead and brow skin with two deep-set eyes glowing a dim cold white in dark sockets, to be laid over the "
                             "upper face. Seen from the front. Landscape 3:1.")
    J["upyr_hand"] = PART + PAIR + ("Long gaunt grey-white arms of a vampire, each hanging straight down from the cut shoulder at the top to a hand with five very "
                                    "long fingers ending in black hooked nails. Portrait 2:3.")
    J["upyr_membrane"] = PART + ("A high stiff collar of grey leathery bat membrane stretched on thin finger bones, standing up around a neck and over the shoulders "
                                 "like a cape collar, seen from the front, an opening for the neck in the middle. Landscape 3:2.")
    J["upyr_heart"] = PART + ("A patch of a corpse's chest to be laid over a torso: grey skin opened along a stitched seam, inside a second dark heart, shrivelled "
                              "and black-red, with a thin iron pin through it. Flat, seen from the front. Square 1:1.")
    # ---- spirits: weak salt; their parts are things of the house
    J["body_spirit"] = BODY + ("The body of a house spirit: a tall thin pale woman made of fog and old linen, a long grey-white shroud hanging to the floor, "
                               "the hem dissolving into mist instead of feet, long pale hair over the whole face, half transparent at the edges.")
    J["spirit_mirror"] = PART + ("A small old round hand mirror in a dark wooden frame, the glass cracked and clouded grey, hanging on a short cord, as it would hang "
                                 "on a chest. Seen from the front. Square 1:1.")
    J["spirit_cradle"] = PART + ("A small old wooden hanging cradle of a peasant hut, dark wood and bast, hanging from four ropes gathered at the top, empty, "
                                 "a grey rag inside. Seen from the front. Portrait 2:3.")
    J["spirit_clock"] = PART + ("A small old wall clock with a round dark face and a long pendulum hanging below it, the hands stopped, rusty weights on chains. "
                                "Seen from the front. Portrait 2:3.")
    J["spirit_portrait"] = PART + ("A small old oval portrait in a dark frame, a painted woman whose face is scraped off and blank, as it would be held over a face "
                                   "like a mask. Seen from the front. Portrait 3:4.")
    J["spirit_candle"] = PART + ("A thick tallow church candle stuck on an iron spike, a pale cold flame, wax running down, as it would stand on a shoulder. "
                                 "Seen from the front. Portrait 1:2.")
    J["spirit_door"] = PART + ("An old narrow wooden hut door of dark planks with iron hinges and a latch, slightly ajar, darkness behind the gap, standing "
                               "upright as it would stand behind a figure. Seen from the front. Portrait 1:2.")
    # ---- leshy: weak fire
    J["body_leshy"] = BODY + ("The body of a leshy, a forest master: very tall and gaunt, a man's shape grown out of old wood and bark, a ragged peasant coat "
                              "overgrown with moss and lichen, root-like feet, a mass of grey lichen and twigs hanging over the whole face.")
    J["leshy_horns"] = PART + ("A pair of huge branching antlers made of dead grey branches and twigs, growing up from a ragged band of bark that sits on the top of "
                               "a head, symmetrical, seen from the front. Landscape 3:2.")
    J["leshy_roots"] = PART + PAIR + ("Long legs made of twisted dark roots, each from the hip at the top to a spread of root toes at the bottom, earth and moss "
                                      "on them. Portrait 2:3.")
    J["leshy_bark"] = PART + ("A thick plate of rough grey oak bark with lichen, shaped like a pauldron that covers a LEFT shoulder and upper arm, seen from "
                              "the front. Square 1:1.")
    J["leshy_moss"] = PART + ("A thick patch of wet green-grey moss with tiny pale mushrooms growing in it, to be laid over a chest, roughly round, flat. "
                              "Seen from the front. Square 1:1.")
    J["leshy_nest"] = PART + ("A tangle of dead branches rising behind a pair of shoulders with an old bird's nest in it, three dark eggs, a few black "
                              "feathers. Seen from the front. Landscape 3:2.")
    J["leshy_beard"] = PART + ("A long beard of grey-green hanging lichen and old man's beard moss, as it hangs from the lower half of a face down to the chest. "
                               "Seen from the front. Portrait 2:3.")
    # ---- the dead (mertvyaki): weak aspen
    J["body_dead"] = BODY + ("The body of a risen dead man: gaunt, grey-brown, in a torn burial shirt and trousers caked with grave earth, a burial band "
                             "across the forehead, bare dark feet, thin hair and a dark rag hiding the face.")
    J["dead_jaw"] = PART + ("A dead man's lower jaw to be laid over the lower face: dried grey skin pulled back from long brown teeth, the jaw hanging a "
                            "little open. Seen from the front. Square 1:1.")
    J["dead_hand"] = PART + PAIR + ("Arms of a dead man, each hanging straight down from the cut shoulder at the top: grey-brown dried skin, grave earth under "
                                    "the long nails, five fingers on each hand. Portrait 2:3.")
    J["dead_ribs"] = PART + ("A bare ribcage of yellowed bone to be laid over a chest like a cage, seen from the front, rags of a shirt caught on it. "
                             "Square 1:1.")
    J["dead_shroud"] = PART + ("A grey linen burial shroud hanging from the top of a head over the face and down to the chest, tied with a thin cord at the "
                               "neck, earth stains. Seen from the front. Portrait 2:3.")
    J["dead_gut"] = PART + ("A patch of a corpse's belly to be laid over a torso: grey sunken skin torn open, inside dark dried rot and grave roots, "
                            "flat, not swollen. Seen from the front. Square 1:1.")
    J["dead_bell"] = PART + ("A small dark iron grave bell hanging on a short frayed rope, as it would hang at a belt. Seen from the front. Portrait 1:2.")
    # ---- the swarm (nest): weak fire
    J["body_swarm"] = BODY + ("The body of a man hollowed by a hive: tall and gaunt, his skin turned to grey papery wasp-nest layers, a ragged shirt, "
                              "dark holes in the chest, bare feet, a hood of paper comb over the whole face.")
    J["swarm_mandibles"] = PART + ("A pair of large dark insect mandibles, curved and serrated, growing from a ragged patch of chitin, to be laid over the "
                                   "lower face. Seen from the front. Square 1:1.")
    J["swarm_sting"] = PART + ("A long dark segmented insect abdomen ending in a sting, hanging straight down, the top end a cut edge where it grows from "
                               "the lower back. Seen from the front. Portrait 1:2.")
    J["swarm_larvae"] = PART + ("A flat patch of grey paper comb with pale fat larvae in its cells, to be laid over a belly, roughly round. Seen from the "
                                "front. Square 1:1.")
    J["swarm_wings"] = PART + ("A PAIR of long thin veined insect wings, smoky grey, symmetrical, rising behind a pair of shoulders, their roots in the "
                               "lower middle. Seen from the back. Landscape 3:2.")
    J["swarm_carapace"] = PART + ("A plate of dark glossless segmented chitin shaped like a pauldron that covers a LEFT shoulder and upper arm, seen from "
                                  "the front. Square 1:1.")
    J["swarm_web"] = PART + ("A shawl of dense grey web with dead moths caught in it, draped around a neck and over the shoulders, an opening for the "
                             "neck in the middle. Seen from the front. Landscape 3:2.")
    # ---- changelings: weak iron
    J["body_changeling"] = BODY + ("The body of a changeling: stretched too tall and too thin, in a long grey peasant child's shirt to the shins, bare "
                                   "long feet, the head small, wisps of pale hair over the whole face; something wrong with its proportions.")
    J["changeling_face"] = PART + ("A smooth pale wax mask of a sweet child's face with closed painted eyes, slightly cracked, to be laid over a face. "
                                   "Seen from the front. Square 1:1.")
    J["changeling_voice"] = PART + ("A small carved wooden bird-whistle on a thin cord with a few small brass bells, as it would hang at a throat. Seen "
                                    "from the front. Portrait 2:3.")
    J["changeling_fingers"] = PART + PAIR + ("Very thin pale arms, each hanging straight down from the cut shoulder at the top to a hand with five far "
                                             "too long thin fingers reaching to the knees. Portrait 1:2.")
    J["changeling_skin"] = PART + ("A patch of smooth waxy pale skin with no navel and no marks at all, very slightly shiny, to be laid over a chest. "
                                   "Seen from the front. Square 1:1.")
    J["changeling_cry"] = PART + ("A small swaddled bundle in grey linen tied with red thread, hanging on a cord, nothing visible inside the swaddling. "
                                  "Seen from the front. Portrait 2:3.")
    J["changeling_joints"] = PART + PAIR + ("Long thin pale legs bent the wrong way at the knee, each from the hip at the top to a long bare foot. "
                                            "Portrait 1:2.")
    # ---- imps (besy): weak silver
    J["body_imp"] = BODY + ("The body of an imp in human shape: lanky and black as soot, a long shabby merchant's coat buttoned to the throat, thin legs "
                            "in tall boots, a cap pulled low and only darkness where the face is.")
    J["imp_horns"] = PART + ("A pair of short twisted black goat horns growing from a ragged patch of sooty scalp, to sit on the top of a head. Seen from "
                             "the front. Landscape 2:1.")
    J["imp_tail"] = PART + ("A long thin black tail with a tuft at the end, hanging straight down and curling, the top end a cut edge where it grows "
                            "from the lower back. Portrait 1:2.")
    J["imp_hooves"] = PART + PAIR + ("Thin black goat legs, each from the haunch at the top to a split hoof, bent backwards at the hock, sooty fur. "
                                     "Portrait 1:2.")
    J["imp_tongue"] = PART + ("The lower half of a sooty face to be laid over a face: a thin grin and a long forked black tongue hanging down. Seen "
                              "from the front. Portrait 2:3.")
    J["imp_seal"] = PART + ("A folded sheet of old contract paper pinned to a chest with an iron nail, a big blob of dull red wax seal on it, scrawled "
                            "lines without readable letters. Seen from the front. Square 1:1.")
    J["imp_wings"] = PART + ("A PAIR of burnt ragged bat wings, charred black and grey at the edges, half spread behind a pair of shoulders, roots in "
                             "the lower middle. Seen from the back. Landscape 3:2.")
    # ---- great beasts: bodies and their own parts
    J["body_vozhak"] = BODY + ("The body of the Pack Leader, a werewolf boss: much bigger than a man, a massive gaunt grey-white wolfish torso with "
                               "old scars, ragged trousers, huge clawed feet, a heavy mane of white-grey hair over the whole face.")
    J["vozhak_pelt"] = PART + ("A huge white wolf pelt worn as a cape, the wolf's head with empty eye holes at the top lying over a pair of shoulders, "
                               "the pelt hanging behind; seen from the front, opening for the neck. Landscape 3:2.")
    J["body_barynya"] = BODY + ("The body of the Lady, an upyr boss: a very tall gaunt noblewoman in a rotten grey ball gown with a long train, "
                                "a black lace veil over the whole face, pale bare feet under the hem.")
    J["barynya_veil"] = PART + ("A long black lace mourning veil with a thin silver diadem, hanging from the top of a head over the face down to the "
                                "chest. Seen from the front. Portrait 2:3.")
    J["body_hozyain"] = BODY + ("The body of the Forest Master, a leshy boss: enormous and gaunt, an old oak trunk in the shape of a man, rotten "
                                "hollows in the chest, moss coat, roots for feet, a curtain of lichen over the whole face.")
    J["hozyain_crown"] = PART + ("A crown of dead antlers and branches with small bones and bird skulls hanging from it on red threads, to sit on the "
                                 "top of a head. Seen from the front. Landscape 3:2.")
    J["body_matka"] = BODY + ("The body of the Queen of the Swarm: tall, hunched, a woman's shape wrapped in layers of grey paper comb like a heavy "
                              "dress, the belly long and segmented under it, bare feet, a veil of comb over the whole face.")
    J["matka_comb"] = PART + ("A huge grey wasp-nest comb shaped like a tall hump rising behind a pair of shoulders, dark cells, a few insects. Seen "
                              "from the front. Landscape 3:2.")
    J["body_zvonar"] = BODY + ("The body of the Bell-Ringer, a dead boss: an enormous gaunt dead man in a torn black cassock caked with grave earth, "
                               "bare feet, a burial cloth tied over the whole face.")
    J["zvonar_bell"] = PART + ("A heavy cracked bronze church bell hung on a thick rusty chain, as it would hang on a chest. Seen from the front. "
                               "Square 1:1.")
    J["body_nyanka"] = BODY + ("The body of the Nanny, a changeling boss: a very tall thin old woman in a long grey sarafan and apron, too long neck, "
                               "bare feet, a white kerchief pulled down over the whole face.")
    J["nyanka_spindle"] = PART + ("A tall wooden distaff with a bundle of grey tow and a hanging spindle, held as it would stand at a waist. Seen from "
                                  "the front. Portrait 1:2.")
    J["body_shinkar"] = BODY + ("The body of the Innkeeper, an imp boss: tall and soot-black, a long greasy innkeeper's coat and apron, tall boots, a "
                                "fur hat low over the face, only darkness and a glint under it.")
    J["shinkar_ledger"] = PART + ("A thick old debt ledger bound in dark leather, hung on an iron chain, as it would hang at a belt, red wax seals on it. "
                                  "Seen from the front. Portrait 2:3.")
    return J

def scenes(SCENE_PREFIX):
    S = {}
    for k, v in {
        "bg_torf": "a peat bog at night: flat black cut peat banks in steps, smouldering peat with thin threads of smoke rising from the ground and a few dull orange "
                   "embers glowing in the cracks, stacked peat bricks drying on a rack on the left, dead birches, low smoke mixing with fog",
        "bg_burelom": "a forest windfall at night: fallen spruce trunks piled across each other, roots in the air, fog low between them, moon behind the trees",
        "bg_ovrag": "a deep forest ravine at night: steep wet clay sides with roots, a thin stream at the bottom, dark firs leaning over, fog",
        "bg_hall": "the empty hall of an abandoned manor at night: tall cracked windows with moonlight, a dusty parquet floor, a covered chandelier, rotten curtains",
        "bg_pogost": "a village graveyard at night: leaning wooden crosses, low mounds, a broken fence, a small dark chapel far behind, fog between the crosses",
        "bg_chapel": "inside a small abandoned wooden chapel at night: dark icons with scraped faces, an overturned lectern, moonlight through a narrow window, dust",
        # Lairs of the great beasts: each boss fights in its own place, not on an ordinary hunting ground.
        "bg_lair_vozhak": "the den of a wolf pack in a forest windfall at night: a dark hollow under heaped fallen spruce trunks, gnawed bones and tufts of grey fur "
                          "on the snags, a rusty broken chain hanging from a stump, trampled snow-wet earth, cold fog",
        "bg_lair_barynya": "the dining hall of an abandoned manor at night: a very long table laid for a feast long rotted, running from the foreground into the depth; tall silver candelabra along it with MANY LIT candles burning with small, perfectly still, steady flames, warm light on the dust; at the FAR END of the table, in the middle of the picture, an EMPTY high-backed carved armchair waits at the head of the table; portraits on the walls with faces covered by black cloth",
        "bg_lair_hozyain": "the bottom of a deep forest ravine at night: steep wet clay walls with hanging roots on both sides, old trees leaning in from both edges so that their trunks and branches MEET AND INTERLOCK OVERHEAD like a vault, closing off the sky except a few gaps of moonlight; a thin stream, moss, fog",
        "bg_lair_matka": "a rotten log causeway across a bog going straight from the foreground into thick fog; under and between the planks, just above the black water, HUGE pale ochre wild honeycombs have grown, clearly hexagonal wax cells, swelling up through the gaps of the causeway, wax dripping into the water, a faint amber glow inside the cells, dead bees on the logs, dead birches in the fog",
        "bg_lair_zvonar": "inside a ruined wooden chapel at night, looking toward the altar end: the roof partly fallen in, icons scraped, an overturned lectern; high above, seen through the broken ceiling, an open wooden belfry where a large bronze bell hangs TILTED in mid-swing as if moving by itself, its rope hanging slack; a long rickety wooden ladder leans up toward the belfry; moonlight, dust and fog",
        "bg_lair_nyanka": "the nursery of an abandoned manor at night: rows of empty wooden cradles, a spinning wheel with grey yarn, peeling wallpaper with faded birds, "
                          "rag dolls on the floor, a single dying candle, dust",
        "bg_lair_shinkar": "a crooked old log tavern standing right INSIDE a village graveyard at night: leaning wooden grave crosses and low mounds all around it in the foreground and on both sides, the tavern porch with a lit lantern and a wooden sign with no letters, a warm glow from a small window, a barrel by the door, a broken graveyard fence, fog between the crosses",
    }.items():
        S[k] = SCENE_PREFIX + v + ". Straight frontal view, wide, the middle and lower part of the picture empty for a figure to stand in."
    return S

def story(SHEET):
    S = {}
    for k, v in {
        "bg_map_forest": "Straight top-down view of a hand-drawn map of a black forest district on old paper, ink and faded wash: a winding forest road, "
                         "a forester's hut, a windfall, a ravine, a charcoal burners' clearing, a lone chapel, a sawmill by a stream, dense dark firs. "
                         "No writing, no labels. The paper fills the whole picture.",
        "bg_map_manor": "Straight top-down view of a hand-drawn map of a district of manors and graveyards on old paper, ink and faded wash: an abandoned manor "
                        "house with a park, a church with a graveyard, a stable yard, an orchard, a pond with a gazebo, a village of a few huts. "
                        "No writing, no labels. The paper fills the whole picture.",
        "bg_village_forest": "A forest village at dusk: dark log huts among tall firs, smoke from one chimney, a carved wooden gate, mud road, fog.",
        "bg_village_manor": "A village under an abandoned manor at dusk: a few huts, the dark manor house on a hill behind, bare lime trees, a church dome, fog.",
        "sc_road_event": "A lonely forest road at night: a cart with a broken wheel abandoned in the mud, a lantern lying on the ground still burning, fog.",
        "sc_seam": "Close view of a hunter's gloved hand turning over a severed grey monster arm on a table by candlelight; at the shoulder a neat even surgical seam "
                   "of dull red thread and a small burned brand mark. No face.",
        "sc_ignat_notes": "An open old book on a table by a candle, the margins full of small dense handwriting impossible to read, a dried flower pressed between "
                          "the pages, a lock of a girl's braid tied with red thread.",
        "sc_draft": "A dark workshop at night seen through a door: a long table with a figure under a grey sheet, stitched parts hanging on hooks on the wall, "
                    "a single lamp; quiet, not gory.",
        "sc_workshop": "Inside a dark workshop: a long table, jars, hooks with hanging parts under cloth, a tall gaunt man in a long coat seen from behind at the table, "
                       "his face never visible, a single lamp.",
        "sc_end_burn": "A workshop burning at night seen from outside in the fog, flames in the windows, sparks rising, a figure without a face watching from the road.",
        "sc_end_give": "A long table in a dim workshop, a grey sheet pulled back, a pale girl's hand lying open on the table; a man's gloved hand holding it; dawn light "
                       "through a small window. Quiet and sad, not horror.",
        "sc_end_take": "A village shop counter at dusk with trophies on hooks behind it, each with a burned brand mark; a hunter's gloved hands resting on the counter, "
                       "no face.",
        "sc_end_none": "An empty workshop with bare tables and empty hooks, a tall gaunt man in a long coat sitting alone on a stool with his head down, seen from "
                       "the side in shadow, a cold stove.",
        "sc_chapter2": "A road through a black forest at dusk, a cart with a lantern going into the trees, crows on a dead branch.",
        "sc_chapter3": "An abandoned manor house on a hill at night, one window lit, bare trees, a graveyard fence in front, fog.",
    }.items():
        S[k] = SHEET + v
    return S

EMBLEMS2 = ("Image: ONE interface object for a dark folk-horror card game, alone in the middle, seen exactly from the front, flat, no perspective, "
            "no shadow on the background, no text, no letters. Two emblems side by side with a wide gap, each a small dark object: LEFT a long curved "
            "surgeon's needle with dull red thread through a patch of grey stitched skin, RIGHT a burning pitch torch bound with a wooden prayer rope. "
            "Landscape 2:1.")
