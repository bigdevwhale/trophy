"""Original wolf jaw and in-game crest. For the app launcher, run tools/launcher.gd in Godot."""
from PIL import Image, ImageDraw, ImageFilter
import os

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
jaw = Image.open(os.path.join(root, "art/parts/wolf_jaw.png")).convert("RGBA")
jaw = jaw.crop(jaw.getbbox())


def fit(img, box):
    w, h = img.size
    k = min(box / w, box / h)
    return img.resize((max(1, int(w * k)), max(1, int(h * k))), Image.LANCZOS)


def icon(size, part, bg):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    if bg:
        d = ImageDraw.Draw(im)
        d.rounded_rectangle([0, 0, size - 1, size - 1], radius=size // 6, fill=(28, 26, 22, 255))
        glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse([size * .12, size * .12, size * .88, size * .88], fill=(120, 70, 30, 160))
        im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(size / 10)))
    j = fit(jaw, int(size * part))
    shadow = Image.new("RGBA", j.size, (0, 0, 0, 0))
    shadow.putalpha(j.getchannel("A").point(lambda a: a * 0.6))
    shadow = shadow.filter(ImageFilter.GaussianBlur(size / 60))
    x, y = (size - j.width) // 2, (size - j.height) // 2
    im.alpha_composite(shadow, (x + size // 80, y + size // 50))
    im.alpha_composite(j, (x, y))
    return im


icon(512, 0.78, True).save(os.path.join(root, "art/icon.png"))
icon(432, 0.55, False).save(os.path.join(root, "art/icon_fg.png"))
bg = Image.new("RGBA", (432, 432), (28, 26, 22, 255))
glow = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([80, 80, 352, 352], fill=(120, 70, 30, 170))
bg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(40)))
bg.save(os.path.join(root, "art/icon_bg.png"))
