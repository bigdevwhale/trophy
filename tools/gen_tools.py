"""Draws the second sheet of card engravings (art/ui/equipment2.png) with the Codex CLI.

    python tools/gen_tools.py            # draw every missing object into art/raw/tool_<id>.png
    python tools/gen_tools.py --sheet    # cut the magenta and pack the 16 objects into a 4x4 sheet

The first sheet, art/ui/equipment.png, is attached as the style reference, so the new objects
match the inked woodcut with dull red accents. Order here is the tile order: card.gd EQUIPMENT2.
"""
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gen_art import image_of, HEAD  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "art" / "raw"
REF = ROOT / "art" / "ui" / "equipment.png"
SHEET = ROOT / "art" / "ui" / "equipment2.png"

TOOLS = [
    ("rogatina", "a heavy boar spear: a long ash shaft with a broad leaf-shaped iron blade and a short iron crossbar below it, red cord binding"),
    ("kremen", "a flint and steel: a C-shaped iron fire striker and a sharp grey flint stone beside it, a few sparks between them"),
    ("chesnok", "a short braid of three garlic bulbs tied with red thread, papery skins, a few loose cloves"),
    ("strela_ogon", "a fire arrow: a long arrow with a bundle of burning tow wrapped behind the iron head, small flames, red fletching"),
    ("set_serebr", "a small hunting net of fine cord with little silver weights along its edge, gathered in a loose bundle"),
    ("voda_svyat", "a small round glass flask of holy water with a wooden stopper and a tiny tin cross hanging from it on red thread"),
    ("klin", "a short thick wedge of pale aspen wood, sharpened to a split point, rough bark on its back, bound with red cord"),
    ("oborona", "a tall narrow wooden standing shield of planks bound with iron bands, a red folk pattern painted across it"),
    ("volchiy_kapkan", "a wolf pit seen from the edge: sharpened wooden stakes pointing up from a square pit of dark earth, a few branches over it"),
    ("dorozhka", "a small linen sack spilling a thin line of white salt that winds across the ground in a curve"),
    ("kapkan", "an open iron leg-hold trap with toothed jaws and a coiled spring, a short chain with a ring"),
    ("silok", "a snare: a noose of thin cord tied to a bent springy twig, a little red thread on the knot"),
    ("kropilo", "an aspergillum: a short wooden handle ending in a bunch of dry herbs, drops of water flying from it"),
    ("krug", "a circle of poured white salt seen from above on dark floorboards, closed, a small heap of salt where it begins"),
    ("primanka", "bait: a piece of raw red meat hanging on an iron hook from a cord"),
    ("yad", "a sprig of deadly nightshade with black berries beside a small dark glass vial sealed with red wax"),
]

PROMPT = (
    "The attached image is a STYLE reference: a sheet of objects from the same card game. Match its style exactly: "
    "an inked woodcut engraving with fine hatching, warm grey ink, a few dull red accents (cord, thread, wax, flame), "
    "the same line weight and the same scale of detail. Do not copy its objects.\n\n"
    "Image: ONE object alone, centred, filling about 75% of a square picture, seen from the front or slightly from above, "
    "no ground, no scenery, no frame, no text, no letters.\n"
    "Object: {what}.\n\n"
    "Background: flat solid pure magenta (#FF00FF) everywhere outside the object, no shadow, no gradient, "
    "and no magenta or pink inside the object."
)


def run(item):
    cid, what = item
    dst = RAW / f"tool_{cid}.png"
    if dst.exists():
        print("skip", cid, flush=True)
        return
    cmd = [shutil.which("codex.cmd") or "codex", "exec", "--skip-git-repo-check", "--sandbox", "read-only", "-i", str(REF), "-"]
    r = subprocess.run(cmd, input=HEAD + PROMPT.format(what=what), text=True, encoding="utf-8", errors="replace",
                       capture_output=True, cwd=str(ROOT))
    p = image_of((r.stdout or "") + (r.stderr or ""))
    if p is None:
        print("FAIL", cid, (r.stdout or "")[-300:], flush=True)
        return
    shutil.copy(p, dst)
    print("ok", cid, flush=True)


def cut(path):
    """Magenta to alpha, soft edge, trimmed to the object."""
    from PIL import Image
    import numpy as np
    im = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    # distance from magenta: green low while red and blue high
    key = np.clip(((np.minimum(r, b) - g) - 25.0) / 50.0, 0, 1)
    alpha = 1.0 - key
    # remove the magenta tint left on soft edges
    spill = np.minimum(r, b) - g
    fix = np.clip(spill, 0, None) * (1 - alpha)
    rgb = np.stack([r - fix, g, b - fix], -1).clip(0, 255)
    out = Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), "RGBA")
    return out.crop(out.getbbox())


def sheet():
    from PIL import Image
    side = 1254
    cell = side // 4
    pad = int(cell * 0.09)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    for i, (cid, _) in enumerate(TOOLS):
        obj = cut(RAW / f"tool_{cid}.png")
        obj.thumbnail((cell - 2 * pad, cell - 2 * pad), Image.LANCZOS)
        x = (i % 4) * cell + (cell - obj.width) // 2
        y = (i // 4) * cell + (cell - obj.height) // 2
        canvas.alpha_composite(obj, (x, y))
    canvas.save(SHEET)
    print("sheet", SHEET)


if __name__ == "__main__":
    if "--sheet" in sys.argv:
        sheet()
    else:
        RAW.mkdir(parents=True, exist_ok=True)
        with ThreadPoolExecutor(5) as ex:
            list(ex.map(run, TOOLS))
