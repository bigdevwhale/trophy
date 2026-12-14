"""Contact sheets of build/screens/<orientation>/*.png -> build/screens/<orientation>_<n>.jpg (eight shots each)."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent / "build" / "screens"
for o, (w, h, cols) in {"landscape": (640, 360, 2), "portrait": (270, 585, 4)}.items():
    fs = sorted((ROOT / o).glob("*.png"))
    for k in range(0, len(fs), 8):
        part = fs[k:k + 8]
        rows = (len(part) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * w, rows * h))
        for i, f in enumerate(part):
            sheet.paste(Image.open(f).convert("RGB").resize((w, h)), ((i % cols) * w, (i // cols) * h))
        sheet.save(ROOT / f"{o}_{k // 8}.jpg", quality=85)
    print(o, len(fs))
