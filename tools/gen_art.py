"""Draws the game art with the Codex CLI image tool, one image per job, style reference attached.

    python tools/gen_art.py                    # every missing job
    python tools/gen_art.py body_drowned arms_drowned   # only these

Every request carries art/style/gouache.png as the style reference.
Results are copied to art/raw/<job>.png; existing files are skipped.
Monsters are assembled from layers: bodies have no arms (cloth-wrapped stumps at the shoulders),
parts are drawn alone on flat magenta and cut out by tools/cut.py.
"""
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "raw"
GEN = Path.home() / ".codex" / "generated_images"
STYLE_REF = ROOT / "art" / "style" / "gouache.png"

HEAD = "Use your image generation tool to create ONE image. Do nothing else (no file copying, no code).\n\n"
REF = ("The attached image is the STYLE reference from the same game: match its matte gouache brush work, "
       "simplified shapes, fog, low contrast and muted palette exactly. Do not copy its subject.\n\n")

STYLE = (
    "Style: a moody matte gouache painting with simplified shapes and visible dry brush, like a concept painting for a grim "
    "folk-horror film. Few small details. The figure is a dark simplified mass with a few cold highlights. "
    "Palette: desaturated teal, slate grey, dirty ochre, bone; at most one small dull red accent (a stitch, a thread). "
    "No neon, no gloss, no 3D render look, not cartoonish, not pixel art. "
    "No text, no letters, no numbers, no signatures, no frame."
)

# Shared light and scale so that any part sits on any body.
LIGHT = ("Lighting: one soft diffuse cold light from the upper LEFT, the same on every piece; shadows fall to the lower right. "
         "Same brush density and the same scale as a life-size gaunt human figure.")

MAGENTA = ("Background: flat solid pure magenta (#FF00FF) everywhere outside the subject: no fog, no ground, no shadow on the background, "
           "no gradient, and no magenta or pink inside the subject.")

BODY = ("Image: ONE monster body for a layered paper-doll system, portrait 2:3, seen exactly from the front, standing upright and slightly hunched, "
        "full figure from the top of the head to the feet, centred, filling about 85% of the height. "
        "IMPORTANT: the body has NO ARMS: both shoulders end in short stumps wrapped tightly in dark rags, because the arms are separate pieces "
        "added later. Nothing is held. The face is hidden. Tall, gaunt, menacing; dread, not gore; nothing comical or pitiful; "
        "no swollen throat, no bulging sacs or pouches.\n")

PART = ("Image: ONE separate body part of a monster for a layered paper-doll system, drawn alone, centred, filling about 75% of the picture, "
        "nothing else in the picture. Where the part would attach to a body, it ends in a cleanly cut edge. Dread, not gore; no blood splatter.\n")

PAIR = "A PAIR: the LEFT one and the RIGHT one side by side with a wide gap between them, mirror images. "

# Part images are named <family>_<part> as in data/families.json.
JOBS = {
    # bodies: no arms, cloth-wrapped stumps
    "body_drowned": BODY + "The body of a young drowned man risen from a mill pond: grey-green waterlogged skin, a rotten long burial shirt "
                    "torn at the hem, bare thin legs and bare feet, long wet hair like pond weed hanging over the whole face.",
    "body_witch": BODY + "The body of an old forest witch: very tall and thin, a long dark ragged woollen dress and a torn shawl over the shoulder stumps, "
                  "bare bony feet, long grey tangled hair over the whole face, a little bent forward.",
    "body_wolf": BODY + "The body of a man half turned into a wolf: gaunt sinewy torso with patches of coarse grey fur, ragged dark trousers torn at the shins, "
                 "long bare feet with dark nails, long matted grey-black hair hanging over the whole face, slightly hunched.",
    "body_miller": BODY + "The body of the Miller, a drowned boss monster: much taller and heavier-boned than a man, still gaunt, an old flour-stained smock "
                   "rotted grey-green by pond water and a stiff leather apron, a coil of wet rope round the waist, bare huge feet, long grey wet hair "
                   "over the whole face. He looks ancient and patient.",
    # drowned
    "drowned_arms": PART + PAIR + "Long thin arms of a drowned man, each hanging straight down from the cut shoulder at the top to the long-fingered hand at the bottom, "
                    "palms facing inward, grey-green waterlogged skin with dark veins. Exactly five fingers on each hand. Portrait 2:3.",
    "drowned_shells": PART + "A heavy crust of river mussel shells and barnacles grown together into a lump shaped like a pauldron that covers a LEFT shoulder "
                      "and upper arm, seen from the front: slate blue shells, bone-white barnacles, wet weed between them, its inner edge rough. Square 1:1.",
    "drowned_lungs": PART + "A patch of a drowned man's chest to be laid over a torso: an opening in grey-green skin with pale ribs, and behind them grey-blue lungs "
                     "dark and heavy with pond water, a trickle of dark water running down. Flat, not swollen. Seen from the front. Square 1:1.",
    "drowned_hair": PART + "A veil of long wet black-green hair like pond weed with tiny snail shells and duckweed tangled in it, as it hangs from the top of a head "
                    "over the face and down to the chest; the top edge is a ragged scalp. Seen from the front. Portrait 2:3.",
    "drowned_belly": PART + "A patch of a drowned man's belly to be laid over a torso: sunken grey-green skin with a long wound roughly stitched shut with black thread, "
                     "dark water seeping between the stitches. Flat and sunken, NOT swollen, NOT a sac. Seen from the front. Square 1:1.",
    "drowned_tail": PART + "A long dark eel-like fish tail with a ragged fin, slimy slate-green skin, hanging straight down and curling at the end; "
                    "the top end is a cut edge where it grows from the lower back. Seen from the front. Portrait 2:3.",
    # wolf
    "wolf_jaw": PART + "The lower half of a wolf's head to be worn over the lower half of a human face: a long narrow lean muzzle seen from the front and slightly below, "
                "the lower jaw open in a silent snarl, lips drawn back from long yellowed fangs, coarse dark grey fur, NO nose (the nose is not part of it). "
                "Hungry and menacing, not cute, not a dog. The upper edge is a ragged cut closed with coarse dull red stitches. Square 1:1.",
    "wolf_claws": PART + PAIR + "Werewolf forelimbs to be sewn onto a body in place of arms, each hanging straight down from the cut shoulder at the top: "
                  "shaggy dark grey fur, sinewy, ending in a long half-human paw with five long black hooked claws. The cut shoulder edge is closed "
                  "with a row of coarse dull red stitches. Portrait 2:3.",
    "wolf_scruff": PART + "A thick shaggy mantle of wolf fur, the scruff and mane of a huge wolf, lying over a pair of shoulders like a short cape, seen from the front, "
                   "with a ragged opening in the middle where the neck goes through. Coarse grey-black fur, bristling. Landscape 3:2.",
    "wolf_nose": PART + "The upper part of a wolf's snout to be sewn over the upper half of a human face like a mask: the long bridge of the muzzle and a black nose "
                 "with flared nostrils, seen from the front, coarse grey fur, the edges ragged and stitched with dull red thread. Square 1:1.",
    "wolf_throat": PART + "A wide collar of a wolf's throat to be laid around a neck: grey and pale fur, the skin over the windpipe pulled tight, a thin old scar; "
                   "seen from the front, ring-shaped with an opening for the neck. Landscape 3:2.",
    "wolf_legs": PART + PAIR + "Long digitigrade wolf hind legs, each from the haunch at the top to a large clawed paw at the bottom, bent backwards at the hock, "
                 "shaggy grey fur. Portrait 2:3.",
    # witch
    "witch_tongue": PART + "A piece of a witch's lower face to be laid over a face: thin cracked grey lips and a very long narrow black tongue hanging out "
                    "far down, wet and pointed. Seen from the front. Portrait 2:3.",
    "witch_eye": PART + "A third eye in an oval patch of wrinkled grey forehead skin, half open, the iris pale and milky, lashes sparse; seen from the front. Square 1:1.",
    "witch_braid": PART + "A single very long thick braid of grey-black hair, hanging straight down, from a ragged scalp edge at the top to a frayed end at the bottom, "
                   "a thin dull red thread woven through it, a few dry burrs and twigs caught in it. Portrait 2:3.",
    "witch_hump": PART + "A hump on a witch's back overgrown with dried herbs: a lump of grey skin covered with bundles of dry grass, wormwood and tansy tied with thread, "
                  "seen from the front as it rises above and behind a pair of shoulders. Landscape 3:2.",
    "witch_doll": PART + "A small ragged rag-doll charm hanging on a cord: a folk motanka doll of grey linen and straw with a blank cloth face, wrapped in red thread, "
                  "two iron pins stuck through it. Portrait 2:3.",
    "witch_leg": PART + "A single long leg made of old yellowed bone, from the hip at the top to a long bony foot at the bottom, the knee joint bound with rag and "
                 "twine, standing straight. Portrait 2:3.",
    # the Miller's own part
    "miller_stone": PART + "A cracked round millstone with a square hole, hung on a thick rusty chain, as it would hang around a neck and lie on the chest; "
                    "wet, mossy, heavy. Seen from the front. Square 1:1.",
    "wings_upyr": PART + "A PAIR of bat-like membranous wings of a vampire, half spread, symmetrical, seen from the BACK of the monster as they rise "
                  "behind its shoulders: long finger bones, torn thin grey leathery membrane, the joined roots in the lower middle where they meet the back. Landscape 3:2.",
}

KIT = ("Image: a sheet of separate game interface objects for a dark folk-horror card game, on flat solid pure magenta (#FF00FF), "
       "arranged in a strict grid of {cols} columns x {rows} rows of equal cells, one object per cell, centred, filling about 80% of its cell, "
       "nothing touching another cell. Every object is seen exactly from the front, flat, no perspective. No text, no letters. Landscape 3:2. Objects, left to right, top row first:\n")
KITS = {
    "kit_ui": (3, 2, ["a blank playing card of thick old yellowed paper with torn soft edges, portrait 5:7, completely empty inside, a faint dark edge",
                      "a round blob of dull red sealing wax with an impressed simple sign of a crossed axe and a ring",
                      "a short lit tallow candle in a small iron holder, a small warm flame",
                      "a worn leather hunter's satchel with a flap and a strap, front view",
                      "a small blank rectangular label of old paper, landscape, empty",
                      "a long narrow wooden plank board of dark old wood with two iron nails, landscape, empty"]),
    "kit_icons": (4, 3, ["a small silver coin with a cross (silver)", "a little heap of coarse white salt crystals (salt)", "a sharpened aspen stake (aspen)",
                         "a small tongue of flame (fire)", "a forged iron nail (iron)", "three parallel claw marks (a blow)",
                         "a round wooden shield (guard)", "a drop of dark blood (bleeding)", "an open staring eye (hidden or known)",
                         "a branding iron mark: a simple sign of a circle crossed by a vertical line, burned dark (the hunter's brand)",
                         "a different branding mark: three short slanted lines under an arc, burned dark (a stranger's brand)",
                         "a bundle of dried herbs tied with red thread (healing)"]),
}

# Single interface objects on magenta (one per image), for 9-slice panels and buttons.
OBJ = ("Image: ONE interface object for a dark folk-horror card game, alone in the middle, seen exactly from the front, flat, no perspective, "
       "no shadow on the background, no text, no letters, no symbols unless stated. ")
OBJECTS = {
    "ui_sheet": OBJ + "A large blank sheet of old thick hand-made paper, yellowed bone colour with faint brown foxing stains and a soft darker rim, "
                "the edges torn and slightly ragged on all four sides, completely empty inside. Portrait 3:4.",
    "ui_strip": OBJ + "A long narrow strip of old yellowed paper torn on all sides, like a label cut from a ledger, completely empty, "
                "very wide and short. Landscape 3:1, the strip fills the width.",
    "ui_strip_seal": OBJ + "A long narrow strip of old yellowed paper torn on all sides, completely empty, with a round blob of dull dark red sealing wax "
                     "pressed onto its LEFT end. Very wide and short. Landscape 3:1, the strip fills the width.",
    "ui_tag": OBJ + "A small paper luggage tag of old yellowed card with a punched hole near the left end reinforced by a metal ring, a short piece of "
              "coarse twine through the hole, completely empty. Landscape 2:1.",
    "ui_note": OBJ + "A small torn scrap of old paper pinned with a single iron nail at the top, slightly crumpled, completely empty. Square 1:1.",
    "ui_satchel": OBJ + "An old open leather hunter's satchel seen from the front, the flap thrown back, empty dark inside, worn brass buckles. Square 1:1.",
    "ui_divider": OBJ + "A thin horizontal hand-drawn ink flourish, a line with a small folk ornament in the middle, dark brown ink. Landscape 6:1.",
    "ui_emblems": OBJ + "Three emblems side by side with wide gaps, each a small dark iron object: LEFT a heavy executioner's axe, MIDDLE a leather belt "
                  "with three corked glass vials, RIGHT an open iron bear trap. Landscape 3:1.",
    "ui_smear": OBJ + "A single wide horizontal smear of dark soot and charcoal rubbed by a thumb, almost black in the middle, "
                "with ragged dry-brush edges fading out, slightly uneven thickness, no shape inside, nothing else. Landscape 4:1, fills the width.",
    "ui_hook": OBJ + "A small old forged iron butcher's hook with a ring at the top, dark rusty iron, hanging straight down. Portrait 1:2.",
    "ui_frame": OBJ + "An empty thin frame of dark old wood with small iron corner brackets, rectangular landscape, the opening in the middle is flat pure magenta. Landscape 3:2.",
}

# Story sheets and screen backgrounds: landscape, the important part in the middle so a portrait crop keeps it.
SHEET = ("Image: a story illustration for a card game, a single still painting. Landscape 3:2. The main subject sits in the MIDDLE THIRD of the picture "
         "so that a narrow portrait crop of the centre still tells the story; the sides are quiet. No text.\n")
STORY = {
    "sc_uezd": SHEET + "A wide view of a remote marsh district at dusk from a low hill: endless misty bog with black pools, a dark fir forest on the horizon, "
               "a far empty manor house with dark windows, a tiny village of log huts with one lit window, a crooked wooden church, crows. Vast, lonely, uneasy.",
    "sc_wrong": SHEET + "Night by an old water mill in fog: on the edge of the mill pond stands a tall gaunt drowned figure with long wet hair over its face, "
                "but its jaw is a huge wolf's jaw stitched on with dull red thread; far in the foreground two peasants with a lantern freeze, seen from behind. Dread, not gore.",
    "sc_road": SHEET + "Night. A small peasant cart drawn by a thin horse on a muddy road across a bog, a hunched silent driver in a sheepskin hat, his face hidden, "
               "a single lantern swinging on a pole, black fir forest far behind, a low moon in fog.",
    "sc_swamp": SHEET + "Arrival in a swamp district: a small village of dark log huts on a rise above a misty marsh, crooked fences, a well sweep, one window lit, "
                "pale dawn, reeds in the foreground. Palette shifted to murky green.",
    "sc_buyer": SHEET + "A tall polite man in a long dark coat and a wide-brimmed hat waits on the porch of a log hut at dusk, a lantern hung beside him; his face is lost "
                "in the shadow of the hat, one gloved hand open toward the viewer as in welcome. Calm, courteous and deeply wrong.",
    "sc_brand": SHEET + "Close up on a rough table by candlelight: a severed grey wolf paw lies on a cloth; in its fur, on the skin, a small burned branding mark of three "
                "short slanted lines under an arc. A hunter's knife beside it. Quiet, anatomical, no gore.",
    "sc_lair_miller": SHEET + "The lair of the Miller: a half-sunk ruined watermill in black still water at night, its great wheel turning slowly, mist, a pale moon, "
                      "something large standing in the dark doorway barely visible.",
    "sc_night": SHEET + "Inside a peasant log hut at night: cattle sleeping in the room behind a low partition, a single oil lamp on the table, a bench with a sheepskin, "
                "and on the small window the shadow of someone standing outside.",
    "sc_death": SHEET + "A fallen hunter lying still in wet black reeds at night, seen from above at a distance: a dark coat, one bare hand open in the water; "
                "his face is completely hidden by the brim of his hat and the reeds - no face is visible at all. A gloved hand reaches down from the right "
                "toward the hat brim, as if to close his eyes. Tender and terrible.",
    "bg_village": SHEET + "A village street at dusk in a swamp district: log huts with carved window frames, a well, a tavern with a lamp, fences, mud, low fog; "
                  "empty of people, calm, darker in the middle for interface.",
    "bg_prikaz": SHEET + "Interior of an old government office hut at night: a heavy desk with stacked papers, wax seals and a quill, a single candle, shelves of "
                 "scrolls, an icon corner dark, a small barred window. Calm, darker in the middle for interface.",
    "bg_table": SHEET + "Top-down view straight onto a hunter's dark wooden table: worn planks with knife marks, a few old stains, completely empty, evenly dim, "
                "faint candle light from the upper left.",
    "bg_board": SHEET + "Straight front view of a weathered wooden notice board on the wall of a village hut: dark vertical planks, old nail holes, "
                "torn corners of former notices, a little moss; evenly lit, completely empty of notices, fills the whole picture.",
    "bg_map": SHEET + "Straight top-down view of a hand-drawn map of a small swamp village on a large sheet of old paper, ink and faded wash: "
              "a winding road, log huts drawn as tiny pictures, a well, a small wooden church with an onion dome, a graveyard with crosses, "
              "a watermill on a pond, a bathhouse by the water, a cowshed, the dark edge of a forest, marsh tufts. No writing, no labels, no compass. "
              "The paper fills the whole picture.",
    "bg_book": SHEET + "Straight top-down view of a large old book lying open on a dark table: two blank yellowed pages with faint stains and brown "
               "ink smudges in the margins, a leather cover around them. The pages fill most of the picture and are empty.",
    "bg_title": SHEET + "A hunter's table at night seen at an angle: an old leather bestiary book, a candle, a hunting knife and a severed grey wolf jaw wrapped in cloth, "
                "all in the lower half; the upper half is dark empty fog for a title.",
}

# Places of battle: empty backdrops, the monster is composited in the middle.
PLACE = ("Image: an EMPTY backdrop for a battle scene in a card game, no figures, no creatures, no people. Landscape 3:2. "
         "The middle third of the picture is calm, open and darker, with low fog, because a tall standing figure will be placed there. "
         "Ground level is about 80% down the picture.\n")
SCENES = {
    "bg_pond": PLACE + "A mill pond at night: black still water across the lower part, an old wooden mill with a broken water wheel far on the left, "
               "reeds, bare trees, a pale moon behind cloud, thick low fog over the water. Swamp palette shifted to murky green.",
    "bg_gat": PLACE + "A narrow log causeway across a bog at night: rotten logs laid in a line into the fog, black bog water and tussocks on both sides, "
              "a few dead birches, a pale sky. Swamp palette shifted to murky green.",
    "bg_forest": PLACE + "A black forest at night: tall dark fir trunks close together, a small clearing with roots and moss, almost no light, "
                 "cold fog between the trunks. Palette shifted to deep blue.",
}


import jobs_full as _jf
JOBS.update(_jf.jobs(BODY, PART, PAIR))
SCENES.update(_jf.scenes(PLACE))
STORY.update(_jf.story(SHEET))
OBJECTS["ui_emblems2"] = _jf.EMBLEMS2

def prompt(job):
    if job in SCENES:
        return HEAD + REF + SCENES[job] + "\n\n" + STYLE
    if job in STORY:
        return HEAD + REF + STORY[job] + "\n\n" + STYLE
    if job in OBJECTS:
        return HEAD + REF + OBJECTS[job] + "\n\n" + STYLE + "\n" + MAGENTA
    if job in KITS:
        cols, rows, items = KITS[job]
        listing = "\n".join(f"{i + 1}: {t}." for i, t in enumerate(items))
        return HEAD + REF + KIT.format(cols=cols, rows=rows) + listing + "\n\n" + STYLE + "\n" + LIGHT
    return HEAD + REF + JOBS[job] + "\n\n" + STYLE + "\n" + LIGHT + "\n" + MAGENTA


def image_of(output):
    m = re.search(r"session id:\s*([0-9a-f-]+)", output)
    if not m:
        return None
    pngs = sorted((GEN / m.group(1)).glob("*.png"), key=lambda p: p.stat().st_mtime)
    return pngs[-1] if pngs else None


def run(job):
    dst = OUT / f"{job}.png"
    if dst.exists():
        print("skip", job, flush=True)
        return
    cmd = [shutil.which("codex.cmd") or "codex", "exec", "--skip-git-repo-check", "--sandbox", "read-only",
           "-i", str(STYLE_REF), "-"]
    r = subprocess.run(cmd, input=prompt(job), text=True, encoding="utf-8", errors="replace",
                       capture_output=True, cwd=str(ROOT))
    p = image_of((r.stdout or "") + (r.stderr or ""))
    if p is None:
        print("FAIL", job, (r.stdout or "")[-400:], (r.stderr or "")[-400:], flush=True)
        return
    shutil.copy(p, dst)
    print("ok", job, flush=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = sys.argv[1:] or list(JOBS) + list(SCENES) + list(KITS) + list(STORY) + list(OBJECTS)
    with ThreadPoolExecutor(5) as ex:
        list(ex.map(run, jobs))


if __name__ == "__main__":
    main()
