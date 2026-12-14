"""Cuts the Codex images in art/raw into game layers and measures the rig.

    python tools/cut.py

body_<fam>.png       -> art/bodies/<fam>.png       (magenta keyed, trimmed, scaled down)
<fam>_<part>.png     -> art/parts/<fam>_<part>.png (pairs are split: _l.png, _r.png)
kit_ui / kit_icons   -> art/ui/*.png, art/icons/*.png
bg_*, sc_*           -> art/bg/<name>.jpg
data/rig.json        <- body anchors in fractions of the trimmed body image, and each part's slot, attach point,
                        size (height / body height) or size_w (width / body height) and layer.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "art" / "raw"

PARTS = {
    "drowned_arms": {"slot": "arms", "pair": True, "size": 0.50, "attach": [0.5, 0.04], "layer": "back"},
    "wolf_claws": {"slot": "arms", "pair": True, "size": 0.46, "attach": [0.5, 0.05], "layer": "back"},
    "drowned_shells": {"slot": "shoulder_r", "size_w": 0.17, "attach": [0.40, 0.30], "layer": "front"},
    "drowned_lungs": {"slot": "chest", "size_w": 0.15, "attach": [0.5, 0.45], "layer": "front"},
    "drowned_belly": {"slot": "belly", "size_w": 0.13, "attach": [0.5, 0.5], "layer": "front"},
    "drowned_hair": {"slot": "head", "size": 0.30, "attach": [0.5, 0.03], "layer": "front"},
    "drowned_tail": {"slot": "hips", "size": 0.42, "attach": [0.5, 0.02], "layer": "back"},
    "wolf_jaw": {"slot": "face", "size_w": 0.10, "attach": [0.5, 0.12], "layer": "front"},
    "wolf_nose": {"slot": "face_up", "size_w": 0.075, "attach": [0.5, 0.35], "layer": "front"},
    "wolf_scruff": {"slot": "neck", "size_w": 0.32, "attach": [0.5, 0.30], "layer": "front"},
    "wolf_throat": {"slot": "neck", "size_w": 0.16, "attach": [0.5, 0.45], "layer": "front"},
    "wolf_legs": {"slot": "legs", "pair": True, "size": 0.47, "attach": [0.5, 0.03], "layer": "front"},
    "witch_tongue": {"slot": "face", "size": 0.15, "attach": [0.5, 0.08], "layer": "front"},
    "witch_eye": {"slot": "brow", "size_w": 0.06, "attach": [0.5, 0.5], "layer": "front"},
    "witch_braid": {"slot": "head", "size": 0.42, "attach": [0.5, 0.02], "layer": "front"},
    "witch_hump": {"slot": "back", "size_w": 0.30, "attach": [0.5, 0.80], "layer": "back"},
    "witch_doll": {"slot": "waist", "size": 0.13, "attach": [0.5, 0.0], "layer": "front"},
    "witch_leg": {"slot": "hip_r", "size": 0.48, "attach": [0.5, 0.02], "layer": "front"},
    "miller_stone": {"slot": "neck", "size_w": 0.15, "attach": [0.5, 0.10], "layer": "front"},
    "wings_upyr": {"slot": "back", "size_w": 0.80, "attach": [0.5, 0.80], "layer": "back"},
    # upyr
    "upyr_fangs": {"slot": "face", "size_w": 0.10, "attach": [0.5, 0.15], "layer": "front"},
    "upyr_wings": {"slot": "back", "size_w": 0.85, "attach": [0.5, 0.80], "layer": "back"},
    "upyr_gaze": {"slot": "brow", "size_w": 0.12, "attach": [0.5, 0.5], "layer": "front"},
    "upyr_hand": {"slot": "arms", "pair": True, "size": 0.50, "attach": [0.5, 0.04], "layer": "back"},
    "upyr_membrane": {"slot": "neck", "size_w": 0.30, "attach": [0.5, 0.40], "layer": "front"},
    "upyr_heart": {"slot": "chest", "size_w": 0.15, "attach": [0.5, 0.45], "layer": "front"},
    # spirit
    "spirit_mirror": {"slot": "chest", "size_w": 0.12, "attach": [0.5, 0.2], "layer": "front"},
    "spirit_cradle": {"slot": "waist", "size": 0.20, "attach": [0.5, 0.0], "layer": "front"},
    "spirit_clock": {"slot": "belly", "size": 0.22, "attach": [0.5, 0.15], "layer": "front"},
    "spirit_portrait": {"slot": "face", "size_w": 0.11, "attach": [0.5, 0.45], "layer": "front"},
    "spirit_candle": {"slot": "shoulder_r", "size": 0.18, "attach": [0.5, 0.95], "layer": "front"},
    "spirit_door": {"slot": "back", "size": 0.78, "attach": [0.5, 0.72], "layer": "back"},
    # leshy
    "leshy_horns": {"slot": "head", "size_w": 0.45, "attach": [0.5, 0.92], "layer": "back"},
    "leshy_roots": {"slot": "legs", "pair": True, "size": 0.47, "attach": [0.5, 0.03], "layer": "front"},
    "leshy_bark": {"slot": "shoulder_r", "size_w": 0.17, "attach": [0.40, 0.30], "layer": "front"},
    "leshy_moss": {"slot": "chest", "size_w": 0.15, "attach": [0.5, 0.45], "layer": "front"},
    "leshy_nest": {"slot": "back", "size_w": 0.40, "attach": [0.5, 0.80], "layer": "back"},
    "leshy_beard": {"slot": "face", "size": 0.20, "attach": [0.5, 0.05], "layer": "front"},
    # the dead
    "dead_jaw": {"slot": "face", "size_w": 0.10, "attach": [0.5, 0.12], "layer": "front"},
    "dead_hand": {"slot": "arms", "pair": True, "size": 0.50, "attach": [0.5, 0.04], "layer": "back"},
    "dead_ribs": {"slot": "chest", "size_w": 0.20, "attach": [0.5, 0.40], "layer": "front"},
    "dead_shroud": {"slot": "head", "size": 0.32, "attach": [0.5, 0.03], "layer": "front"},
    "dead_gut": {"slot": "belly", "size_w": 0.13, "attach": [0.5, 0.5], "layer": "front"},
    "dead_bell": {"slot": "waist", "size": 0.12, "attach": [0.5, 0.0], "layer": "front"},
    # the swarm
    "swarm_mandibles": {"slot": "face", "size_w": 0.11, "attach": [0.5, 0.2], "layer": "front"},
    "swarm_sting": {"slot": "hips", "size": 0.38, "attach": [0.5, 0.02], "layer": "back"},
    "swarm_larvae": {"slot": "belly", "size_w": 0.14, "attach": [0.5, 0.5], "layer": "front"},
    "swarm_wings": {"slot": "back", "size_w": 0.75, "attach": [0.5, 0.80], "layer": "back"},
    "swarm_carapace": {"slot": "shoulder_r", "size_w": 0.17, "attach": [0.40, 0.30], "layer": "front"},
    "swarm_web": {"slot": "neck", "size_w": 0.32, "attach": [0.5, 0.30], "layer": "front"},
    # changelings
    "changeling_face": {"slot": "face", "size_w": 0.10, "attach": [0.5, 0.45], "layer": "front"},
    "changeling_voice": {"slot": "neck", "size": 0.12, "attach": [0.5, 0.0], "layer": "front"},
    "changeling_fingers": {"slot": "arms", "pair": True, "size": 0.60, "attach": [0.5, 0.03], "layer": "back"},
    "changeling_skin": {"slot": "chest", "size_w": 0.15, "attach": [0.5, 0.45], "layer": "front"},
    "changeling_cry": {"slot": "waist", "size": 0.14, "attach": [0.5, 0.0], "layer": "front"},
    "changeling_joints": {"slot": "legs", "pair": True, "size": 0.50, "attach": [0.5, 0.03], "layer": "front"},
    # imps
    "imp_horns": {"slot": "head", "size_w": 0.20, "attach": [0.5, 0.85], "layer": "back"},
    "imp_tail": {"slot": "hips", "size": 0.40, "attach": [0.5, 0.02], "layer": "back"},
    "imp_hooves": {"slot": "legs", "pair": True, "size": 0.47, "attach": [0.5, 0.03], "layer": "front"},
    "imp_tongue": {"slot": "face", "size": 0.15, "attach": [0.5, 0.08], "layer": "front"},
    "imp_seal": {"slot": "chest", "size_w": 0.15, "attach": [0.5, 0.40], "layer": "front"},
    "imp_wings": {"slot": "back", "size_w": 0.80, "attach": [0.5, 0.80], "layer": "back"},
    # the great beasts' own parts
    "vozhak_pelt": {"slot": "neck", "size_w": 0.42, "attach": [0.5, 0.30], "layer": "front"},
    "barynya_veil": {"slot": "head", "size": 0.33, "attach": [0.5, 0.03], "layer": "front"},
    "hozyain_crown": {"slot": "head", "size_w": 0.50, "attach": [0.5, 0.90], "layer": "back"},
    "matka_comb": {"slot": "back", "size_w": 0.45, "attach": [0.5, 0.80], "layer": "back"},
    "zvonar_bell": {"slot": "neck", "size_w": 0.18, "attach": [0.5, 0.10], "layer": "front"},
    "nyanka_spindle": {"slot": "hip_r", "size": 0.40, "attach": [0.5, 0.10], "layer": "front"},
    "shinkar_ledger": {"slot": "waist", "size": 0.16, "attach": [0.5, 0.0], "layer": "front"},
}
KITS = {
    "kit_ui": (3, 2, ["ui/card", "ui/seal", "ui/candle", "ui/bag", "ui/label", "ui/plank"]),
    "kit_icons": (4, 3, ["icons/silver", "icons/salt", "icons/aspen", "icons/fire", "icons/iron", "icons/blow",
                         "icons/guard", "icons/blood", "icons/eye", "icons/brand_own", "icons/brand_alien", "icons/herbs"]),
}
# single interface objects: raw name -> (served name, longest side)
OBJECTS = {"ui_sheet": ("sheet", 700), "ui_strip": ("strip", 460), "ui_strip_seal": ("strip_seal", 460), "ui_tag": ("tag", 280),
           "ui_note": ("note", 520), "ui_satchel": ("satchel", 600), "ui_divider": ("divider", 800), "ui_frame": ("frame", 900), "ui_smear": ("smear", 420), "ui_hook": ("hook", 160)}
EMBLEMS2 = ["emblem_bind", "emblem_inq"]
EMBLEMS = ["emblem_execut", "emblem_alch", "emblem_trap"]
BODY_H = 1100
PART_MAX = 640


def key(im):
    """Magenta background -> transparency, with the pink fringe pulled back to the local colour."""
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mag = (np.minimum(r, b) - g) / 255.0
    alpha = np.clip(1.0 - (mag - 0.08) / 0.22, 0.0, 1.0)
    excess = np.clip(np.minimum(r, b) - g - 6, 0, None) * (alpha < 0.98)
    out = np.dstack([r - excess, g, b - excess, alpha * 255.0])
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def clean(im):
    """Drops specks: keeps only connected pieces bigger than 0.5% of the largest one."""
    a = np.asarray(im).copy()
    mask = a[..., 3] > 24
    lab, n = ndimage.label(mask)
    if n > 1:
        sizes = ndimage.sum(mask, lab, range(1, n + 1))
        for i, s in enumerate(sizes):
            if s < sizes.max() * 0.005:
                a[lab == i + 1, 3] = 0
    return Image.fromarray(a, "RGBA")


def trim(im, pad=4):
    box = im.split()[3].point(lambda v: 255 if v > 24 else 0).getbbox()
    if box is None:
        return im
    x0, y0, x1, y1 = box
    return im.crop((max(0, x0 - pad), max(0, y0 - pad), min(im.width, x1 + pad), min(im.height, y1 + pad)))


def shrink(im, limit, by_height=False):
    s = limit / (im.height if by_height else max(im.size))
    if s < 1:
        im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.LANCZOS)
    return im


def split_pair(im):
    """Left and right halves at the emptiest column near the middle."""
    a = np.asarray(im)[..., 3] > 24
    cols = a.sum(axis=0)
    w = im.width
    mid = int(np.argmin(cols[w // 3: 2 * w // 3])) + w // 3
    return trim(im.crop((0, 0, mid, im.height))), trim(im.crop((mid, 0, w, im.height)))


def body_rig(im):
    a = np.asarray(im)[..., 3] > 24
    h, w = a.shape
    rows = [(np.flatnonzero(r)[0], np.flatnonzero(r)[-1]) if r.any() else None for r in a]
    best, by = -1, 0
    for y in range(int(h * 0.10), int(h * 0.30)):
        if rows[y] and rows[y][1] - rows[y][0] > best:
            best, by = rows[y][1] - rows[y][0], y
    l, r = rows[by]
    inset = (r - l) * 0.035
    hy = int(h * 0.06)
    hl, hr = rows[hy] if rows[hy] else (l, r)
    cx = (hl + hr) / 2 / w
    sy = by / h
    k = h / w   # converts a fraction of height into a fraction of width

    def pt(x, y):
        return [round(x, 4), round(y, 4)]
    return {
        "shoulder_l": pt((l + inset) / w, sy), "shoulder_r": pt((r - inset) / w, sy),
        "head": pt(cx, 0.03), "brow": pt(cx, 0.045), "face_up": pt(cx, 0.06), "face": pt(cx, 0.085),
        "neck": pt(cx, sy - 0.03), "back": pt(cx, sy + 0.02), "chest": pt(cx, sy + 0.08), "belly": pt(cx, sy + 0.20),
        "waist": pt(cx + 0.045 * k * 0.5, sy + 0.24), "hips": pt(cx, sy + 0.29),
        "hip_l": pt(cx - 0.034 * k * 0.5, 0.50), "hip_r": pt(cx + 0.034 * k * 0.5, 0.50),
        "shoulder_w": round((r - l) / w, 4),
    }


def cut_grid(name, cols, rows, outs):
    im = clean(key(Image.open(RAW / f"{name}.png")))
    cw, ch = im.width / cols, im.height / rows
    for i, out in enumerate(outs):
        cx, cy = i % cols, i // cols
        cell = im.crop((int(cx * cw), int(cy * ch), int((cx + 1) * cw), int((cy + 1) * ch)))
        dst = ROOT / "art" / f"{out}.png"
        dst.parent.mkdir(parents=True, exist_ok=True)
        shrink(trim(cell), 360).save(dst)


def main():
    for d in ["bodies", "parts", "bg", "ui", "icons"]:
        (ROOT / "art" / d).mkdir(parents=True, exist_ok=True)
    rig = {"bodies": {}, "parts": {}}
    # The district atlases have hand-placed anchors and their own sprite packer.
    previous = json.loads((ROOT / "data" / "rig.json").read_text(encoding="utf-8"))
    # Points on the square combat paintings are placed by hand: keep them.
    if "combat" in previous:
        rig["combat"] = previous["combat"]
    families = json.loads((ROOT / "data" / "families.json").read_text(encoding="utf-8"))
    for fam, family in families.items():
        if isinstance(family, dict) and family.get("district"):
            rig["bodies"][fam] = previous["bodies"][fam]
            for pid in family["parts"]:
                key = f"{fam}_{pid}"
                rig["parts"][key] = previous["parts"][key]
    for src in sorted(RAW.glob("*.png")):
        name = src.stem
        if name.startswith(("bg_", "sc_")):
            dst = name[3:] if name.startswith("bg_") else name
            im = Image.open(src).convert("RGB")
            shrink(im, 1600).save(ROOT / "art" / "bg" / f"{dst}.jpg", quality=88)
            continue
        if name in KITS:
            cut_grid(name, *KITS[name])
            continue
        if name in OBJECTS:
            dst, lim = OBJECTS[name]
            shrink(trim(clean(key(Image.open(src))), 2), lim).save(ROOT / "art" / "ui" / f"{dst}.png")
            continue
        if name == "ui_emblems2":
            im = clean(key(Image.open(src)))
            lab, n = ndimage.label(np.asarray(im)[..., 3] > 24)
            objs = sorted(ndimage.find_objects(lab), key=lambda sl: (sl[1].stop - sl[1].start) * (sl[0].stop - sl[0].start), reverse=True)[:2]
            objs.sort(key=lambda sl: sl[1].start)
            for nm, sl in zip(EMBLEMS2, objs):
                shrink(im.crop((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop)), 360).save(ROOT / "art" / "ui" / f"{nm}.png")
            continue
        if name == "ui_emblems":
            im = clean(key(Image.open(src)))
            lab, n = ndimage.label(np.asarray(im)[..., 3] > 24)
            objs = sorted(ndimage.find_objects(lab), key=lambda sl: (sl[1].stop - sl[1].start) * (sl[0].stop - sl[0].start), reverse=True)[:3]
            objs.sort(key=lambda sl: sl[1].start)
            for nm, sl in zip(EMBLEMS, objs):
                crop = im.crop((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop))
                shrink(crop, 360).save(ROOT / "art" / "ui" / f"{nm}.png")
            continue
        im = clean(key(Image.open(src)))
        if name.startswith("body_"):
            body = shrink(trim(im), BODY_H, by_height=True)
            fam = name[5:]
            body.save(ROOT / "art" / "bodies" / f"{fam}.png")
            r = body_rig(body)
            r["size"] = [body.width, body.height]
            rig["bodies"][fam] = r
            continue
        if name not in PARTS:
            continue
        spec = dict(PARTS[name])
        if spec.get("pair"):
            left, right = split_pair(im)
            left, right = shrink(left, PART_MAX), shrink(right, PART_MAX)
            left.save(ROOT / "art" / "parts" / f"{name}_l.png")
            right.save(ROOT / "art" / "parts" / f"{name}_r.png")
            spec["img"] = [list(left.size), list(right.size)]
        else:
            t = shrink(trim(im), PART_MAX)
            t.save(ROOT / "art" / "parts" / f"{name}.png")
            spec["img"] = [list(t.size)]
        rig["parts"][name] = spec
    (ROOT / "data" / "rig.json").write_text(json.dumps(rig, ensure_ascii=False, indent=1), encoding="utf-8")
    print("bodies", list(rig["bodies"]), "\nparts", len(rig["parts"]))


if __name__ == "__main__":
    main()
