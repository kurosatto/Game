# make_play_graphics.py
# Google Play store graphics from the app icon drawing (generate_icon.py):
#   docs/google-play/graphics/icon_512.png        512x512, opaque (Play icon)
#   docs/google-play/graphics/feature_graphic.png 1024x500 banner
# Run from the project folder: python3 tools/make_play_graphics.py
import math
import os
import sys
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.getcwd())
import generate_icon as gi  # noqa: E402

OUT = "docs/google-play/graphics"


def text_font(size):
    return ImageFont.truetype("assets/ui/Fredoka-SemiBold.ttf", size)


def main():
    os.makedirs(OUT, exist_ok=True)
    icon = gi.amoeba(gi.paper(gi.S, 1, roundel=True))
    gi.down(icon, 512).convert("RGB").save(f"{OUT}/icon_512.png")

    # Banner: paper across, the roundel with the amoeba on the left, title right
    W, H = 1024, 500
    pap = gi.paper(gi.S, 3, roundel=False)
    band = pap.crop((0, (gi.S - gi.S * H // W) // 2, gi.S, (gi.S + gi.S * H // W) // 2)).resize((W, H), Image.LANCZOS)
    img = band.convert("RGBA")
    # Cut the roundel out of the icon (round mask just inside the dark surround)
    r = 430
    small = gi.down(icon, r)
    m = Image.new("L", (r, r), 0)
    ImageDraw.Draw(m).ellipse([r * 0.055, r * 0.055, r * 0.945, r * 0.945], fill=255)
    img.paste(small, (40, (H - r) // 2), m)
    d = ImageDraw.Draw(img)
    ink = gi.INK
    x = 480
    d.text((x, 128), "Evo Roguelike", font=text_font(76), fill=ink)
    d.text((x + 4, 222), "PRIMORDIAL GENESIS", font=text_font(38), fill=(120, 82, 48, 255))
    # a hand-ruled pen line under the subtitle
    pts = [(x + 4 + i * 4.6, 282 + 1.6 * math.sin(i * 0.37)) for i in range(100)]
    d.line(pts, fill=ink, width=3)
    d.text((x + 4, 306), "Evolve from an ancient cell", font=text_font(34), fill=ink)
    d.text((x + 4, 350), "through real fossil lineages", font=text_font(34), fill=ink)
    img.convert("RGB").save(f"{OUT}/feature_graphic.png")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
