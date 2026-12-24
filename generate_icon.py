# generate_icon.py
# Draws the app icon: the starting amoeba in pen and sepia ink on a paper
# roundel, matching the game's naturalist-sketchbook look (kuro picked this
# design on 2026-12-24). Writes every icon the exports use:
#   icon.png (project, 512)          assets/icon_192.png (Android legacy)
#   assets/icon_background.png       assets/icon_foreground.png
#   assets/icon_monochrome.png       (Android adaptive layers, 432)
#   assets/web/icon_144/180/512.png  (web app)   assets/icon.ico (Windows)
import math
import random
from PIL import Image, ImageChops, ImageDraw, ImageFilter

S = 1536  # working size, downscaled at the end for smooth ink
INK = (58, 36, 22, 255)
PAPER = (238, 228, 198, 255)
DARK = (84, 58, 38, 255)
TINT = (214, 196, 150, 255)   # pale sepia wash
TINT2 = (196, 170, 120, 255)
PEN = 1.7  # global pen width multiplier


def ink_line(img, pts, w, taper=False):
    """A pen stroke: a chain of dots with a slight width wobble."""
    d = ImageDraw.Draw(img)
    n = len(pts)
    for i in range(n - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        seg = max(1, int(math.hypot(x1 - x0, y1 - y0) / 1.5))
        for j in range(seg):
            t = j / seg
            u = (i + t) / (n - 1)
            ww = PEN * w * (0.85 + 0.3 * math.sin(u * 17 + w))
            if taper:
                ww *= min(1, 4 * u, 4 * (1 - u)) * 0.8 + 0.2
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            d.ellipse([x - ww / 2, y - ww / 2, x + ww / 2, y + ww / 2], fill=INK)


def ring(x, y, rx, ry=None, n=60):
    ry = rx if ry is None else ry
    return [(x + math.cos(k / n * math.tau) * rx, y + math.sin(k / n * math.tau) * ry) for k in range(n + 1)]


def mask_of(pts, size):
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return m


def hatch(img, mask, spacing, angle, w):
    size = img.size[0]
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    ca, sa = math.cos(angle), math.sin(angle)
    for k in range(-size * 2, size * 2, spacing):
        cx, cy = size / 2 - sa * k, size / 2 + ca * k
        d.line([(cx - ca * size * 1.5, cy - sa * size * 1.5), (cx + ca * size * 1.5, cy + sa * size * 1.5)],
               fill=INK, width=int(w))
    img.paste(layer, (0, 0), ImageChops.multiply(layer.getchannel("A"), mask))


def stipple(img, mask, n, r, seed):
    rnd = random.Random(seed)
    d = ImageDraw.Draw(img)
    size = img.size[0]
    placed = tries = 0
    while placed < n and tries < n * 40:
        tries += 1
        x, y = rnd.uniform(0, size), rnd.uniform(0, size)
        if mask.getpixel((int(x), int(y))) > 128:
            rr = r * rnd.uniform(0.6, 1.2)
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=INK)
            placed += 1


def blob(cx, cy, R, lobes, seed, n=240):
    rnd = random.Random(seed)
    ph = [rnd.uniform(0, 6.28) for _ in lobes]
    pts = []
    for k in range(n + 1):
        a = k / n * math.tau
        r = R + sum(R * amp * math.sin(a * f + p) for (f, amp), p in zip(lobes, ph))
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def paper(size, seed, roundel):
    """Fibrous paper with a soft vignette. With roundel, a torn paper disc
    with a double inked rim sits on a dark hatched surround."""
    rnd = random.Random(seed)
    c = size / 2
    R = size * 0.43 if roundel else size * 0.75
    pap = Image.new("RGBA", (size, size), PAPER)
    pd = ImageDraw.Draw(pap)
    for _ in range(int(1400 * (size / S) ** 2)):
        x, y, l = rnd.uniform(0, size), rnd.uniform(0, size), rnd.uniform(10, 60) * size / S
        pd.line([(x, y), (x + l * 0.15, y + l)], fill=rnd.choice([(228, 216, 182, 255), (244, 236, 210, 255)]),
                width=max(1, int(2 * size / S)))
    vig = Image.new("L", (size, size), 0)
    vd = ImageDraw.Draw(vig)
    for r in range(int(R), 0, -4):
        t = r / R
        vd.ellipse([c - r, c - r, c + r, c + r], fill=int(70 * max(0, t - 0.55) / 0.45))
    pap = Image.composite(Image.new("RGBA", (size, size), (150, 115, 70, 255)), pap, vig)
    if not roundel:
        return pap
    img = Image.new("RGBA", (size, size), DARK)
    d = ImageDraw.Draw(img)
    for i in range(-size, size * 2, 9):
        d.line([(i, 0), (i - size, size)], fill=(70, 47, 30, 255), width=3)
    pts = []
    for k in range(360):
        a = k / 360 * math.tau
        r = R * (1 + 0.008 * math.sin(a * 7 + 1) + 0.006 * math.sin(a * 19) + rnd.uniform(-0.004, 0.004))
        pts.append((c + math.cos(a) * r, c + math.sin(a) * r))
    img.paste(pap, (0, 0), mask_of(pts, size).filter(ImageFilter.GaussianBlur(2)))
    ink_line(img, pts + [pts[0]], 9)
    inner = [(c + (x - c) * 0.95, c + (y - c) * 0.95) for x, y in pts]
    ink_line(img, inner + [inner[0]], 4)
    return img


def amoeba(img, scale=1.0):
    """The ancestral amoeba: lobed pseudopods, stippled cytoplasm, hatched
    shadow side, hatched nucleus with its nucleolus, food vacuoles."""
    size = img.size[0]
    c = size / 2
    k = scale
    body = blob(c, c + 10 * k, size * 0.25 * k, [(3, 0.13), (5, 0.07), (2, 0.06), (9, 0.015)], 11)
    d = ImageDraw.Draw(img)
    d.polygon(body, fill=TINT)
    m = mask_of(body, size)
    off = mask_of([(x - 60 * k, y - 70 * k) for x, y in body], size)
    hatch(img, ImageChops.subtract(m, off), 15, -0.75, 3)
    stipple(img, m, 900, 2.6, 7)
    nx, ny, nr = c - size * 0.04 * k, c - size * 0.02 * k, size * 0.085 * k
    d.ellipse([nx - nr, ny - nr, nx + nr, ny + nr], fill=TINT2)
    hatch(img, mask_of(ring(nx, ny, nr), size), 11, 0.7, 2.5)
    ink_line(img, ring(nx, ny, nr, n=80), 8)
    d.ellipse([nx - nr * 0.3, ny - nr * 0.35, nx + nr * 0.3, ny + nr * 0.25], fill=INK)
    for vx, vy, vr in ((0.13, -0.11, 0.035), (0.12, 0.12, 0.028), (-0.15, 0.13, 0.022),
                       (0.02, 0.17, 0.018), (-0.17, -0.1, 0.02)):
        x, y, r = c + vx * size * k, c + vy * size * k, vr * size * k
        d.ellipse([x - r, y - r, x + r, y + r], fill=PAPER)
        ink_line(img, ring(x, y, r, n=40), 5)
        d.ellipse([x - r * 0.1, y - r * 0.1, x + r * 0.5, y + r * 0.5], fill=INK)
    ink_line(img, body, 13)
    inner = [(c + (x - c) * 0.93, c + 10 * k + (y - c - 10 * k) * 0.93) for x, y in body]
    ink_line(img, inner[20:150], 3.5, taper=True)
    return img


def down(img, size):
    return img.resize((size, size), Image.LANCZOS)


def monochrome(fg):
    """Android 13 themed icon: the amoeba as one solid shape with the
    outline, nucleus and vacuoles cut out so it still reads."""
    a = fg.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    dark = fg.convert("L").point(lambda v: 255 if v < 90 else 0)
    a = Image.composite(Image.new("L", fg.size, 0), a, dark)
    out = Image.new("RGBA", fg.size, (255, 255, 255, 0))
    out.putalpha(a)
    return out


def main():
    icon = amoeba(paper(S, 1, roundel=True))
    icon512 = down(icon, 512)
    icon512.save("icon.png")
    down(icon, 192).save("assets/icon_192.png")
    for s in (144, 180, 512):
        down(icon, s).save(f"assets/web/icon_{s}.png")
    icon512.save("assets/icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])

    # Android adaptive layers: full-bleed paper behind, amoeba kept inside
    # the 66% safe zone in front (launchers crop to circles, squircles...).
    down(paper(S, 1, roundel=False), 432).save("assets/icon_background.png")
    fg = down(amoeba(Image.new("RGBA", (S, S), (0, 0, 0, 0)), scale=0.8), 432)
    fg.save("assets/icon_foreground.png")
    monochrome(fg).save("assets/icon_monochrome.png")


if __name__ == "__main__":
    main()
