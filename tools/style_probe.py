"""Draws the same monster in several candidate art styles with the Codex CLI image tool.

    python tools/style_probe.py            # every missing variant
    python tools/style_probe.py lubok oil  # only these

Results land in art/style/<name>.png; existing files are skipped.
"""
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "style"
GEN = Path.home() / ".codex" / "generated_images"

HEAD = "Use your image generation tool to create ONE image. Do nothing else (no file copying, no code).\n\n"

SUBJECT = (
    "Image: a single monster from a dark-fantasy folk-horror card game about a monster hunter, portrait 2:3. "
    "The monster is a drowned man risen from a mill pond at night: tall, gaunt and hunched, standing in shallow black water and facing the viewer, "
    "full figure from head to knees, large and centred. He wears the rotten remains of a long burial shirt. Wet hair like pond weed hangs over "
    "most of his face. He is visibly assembled from mismatched parts: his own long thin arms reach almost to the knees; "
    "a wolf's lower jaw and muzzle that does not belong to him is attached to his face with a row of coarse thick stitches; "
    "and his left shoulder and upper arm are crusted with a heavy growth of river shells and barnacles like a piece of armour. "
    "Each of the three parts (arms, wolf jaw, shell growth) reads as a separate piece that could be cut off. "
    "Behind him only a hint of place: dark still water and the wheel of an old mill, kept quiet. "
    "Mood: uneasy, restrained, menacing; dread rather than gore; no splatter, no screaming, nothing comical or pitiful. "
    "Exactly two arms, five fingers on each hand. No text, no letters, no numbers, no signatures, no frame.\n\n"
)

STYLES = {
    "ink": (
        "Style: bold graphic ink illustration for a horror comic. Large flat areas of solid black shadow that swallow half the figure, "
        "sharp angular shapes, very few lines, no cross-hatching, no gradients. A limited flat palette: black, cold grey-blue, bone, "
        "and one muted accent of dull red. Strong single light source from one side."
    ),
    "linocut": (
        "Style: a stark expressionist linocut print. Rough hand-carved white lines cut out of solid black, heavy gouge marks, "
        "uneven hand-pulled ink. Two colours only: black and off-white paper, plus ONE flat block of dark blood red."
    ),
    "fairytale": (
        "Style: an early 20th-century Russian fairy-tale book illustration turned dark. Clear even contour line, flat areas of muted "
        "watercolour, stylised pattern in the water and reeds, a narrow ornamental band along the top and bottom edges. "
        "Night palette: deep indigo, moss green, cold moonlit white, dull brick red. Elegant and cold rather than cute."
    ),
    "aquatint": (
        "Style: an old aquatint etching in the manner of late 18th-century Spanish satirical and nightmare prints. Grainy tonal plates, "
        "soft dense blacks, scratched highlights, the figure emerging from a dark grainy void. Monochrome warm black on cream paper."
    ),
    "photo": (
        "Style: a damaged 19th-century photograph, as if it were real evidence kept by the hunter. The monster looks like a real "
        "preserved specimen photographed by lamplight: sepia tones, shallow focus, vignette, scratches, stains, chemical blotches and "
        "a torn corner. Unsettlingly realistic, quiet, documentary."
    ),
    "puppet": (
        "Style: a photograph of a handmade stop-motion puppet on a miniature set. The monster is a real physical puppet built from "
        "cloth, wire, wax, bone and thread, with visible hand stitching and rough textures; shallow depth of field, a single small "
        "warm lamp, deep shadows, dusty air. Muted earthy colours."
    ),
    "gouache": (
        "Style: a moody matte gouache painting with simplified shapes and visible dry brush, like a concept painting for a grim "
        "folk-horror film. Low contrast fog, the figure a dark simplified mass with a few cold highlights. "
        "Palette: desaturated teal, slate grey, dirty ochre, one small dull red."
    ),
    "palekh": (
        "Style: a Russian lacquer miniature in the Palekh tradition. Glossy pure black lacquer background; the figure painted in "
        "vivid egg tempera, rich scarlet, emerald, ultramarine, orange and white, with elongated elegant proportions and every form "
        "outlined and highlighted with fine gold hatching. Luminous, jewel-like, beautiful and sinister at once."
    ),
    "stained": (
        "Style: a medieval stained glass window lit from behind. Bold black lead lines divide the picture into pieces of glowing "
        "coloured glass: deep ruby red, cobalt blue, emerald green, amber yellow, violet. Flat luminous colour, painted grisaille details, "
        "slightly uneven hand-made glass."
    ),
    "riso": (
        "Style: a vivid two-and-three-colour risograph horror poster. Flat overlapping layers of saturated ink with visible grain and "
        "slight misregistration: hot magenta, deep teal, acid yellow, on black. Bold simplified shapes, strong silhouette, no gradients."
    ),
    "jewel": (
        "Style: rich painterly fantasy card art with saturated jewel tones. Deep night scene glowing with colour: emerald and turquoise "
        "water light from below, violet and indigo shadows, crimson and gold accents on the stitches and shells. Confident visible "
        "brush work, strong rim light, high colour contrast, still dark and menacing."
    ),
    "giallo": (
        "Style: a still from a 1970s horror film lit with coloured gels. The figure is hit by saturated red light from one side and "
        "poisonous green from the other, with deep blue-black shadows between; film grain, soft bloom, hard theatrical lighting, "
        "painted with gouache as a film poster."
    ),
    "embroidery": (
        "Style: folk embroidery and applique on dark cloth. The whole picture is stitched: the figure made of patches of coloured "
        "fabric sewn on with thick visible thread, bright red, mustard, turquoise, white and green on black linen, with a cross-stitch "
        "ornamental border of red thread. Flat, tactile, hand-made; the monster's stitches are real stitches."
    ),
}


def image_of(output):
    m = re.search(r"session id:\s*([0-9a-f-]+)", output)
    if not m:
        return None
    pngs = sorted((GEN / m.group(1)).glob("*.png"), key=lambda p: p.stat().st_mtime)
    return pngs[-1] if pngs else None


def run(name):
    dst = OUT / f"{name}.png"
    if dst.exists():
        print("skip", name, flush=True)
        return
    cmd = [shutil.which("codex.cmd") or "codex", "exec", "--skip-git-repo-check", "--sandbox", "read-only", "-"]
    r = subprocess.run(cmd, input=HEAD + SUBJECT + STYLES[name], text=True, encoding="utf-8", errors="replace",
                       capture_output=True, cwd=str(ROOT))
    p = image_of((r.stdout or "") + (r.stderr or ""))
    if p is None:
        print("FAIL", name, (r.stdout or "")[-400:], (r.stderr or "")[-400:], flush=True)
        return
    shutil.copy(p, dst)
    print("ok", name, flush=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or list(STYLES)
    with ThreadPoolExecutor(3) as ex:
        list(ex.map(run, names))


if __name__ == "__main__":
    main()
