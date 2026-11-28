# Writes Code/Media/portrait-trail.tga: the pencil trail drawn over the game's
# world globe (Interface\WorldMap\UI-World-Icon) in the window's round portrait
# (Code/Window.lua). Only the trail and its two red X marks: the globe stays the
# game's own. Drawn at 512 px, saved at 128 px. Same drawing on every run (seeded).
#   python3 tools/build-portrait-trail.py
import math, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

N = 512
rng = random.Random(11)

# Old map trail: thin pencil dashes of uneven length (- -- - --- - -- ---), red X at the end.
DASH_PATTERN = [14, 30, 14, 46, 14, 30, 46, 14, 30]
GAP = 17
WIDTH = 13
INK = (46, 36, 28)
PARCHMENT = (236, 222, 186)


# Waypoints on the globe (512 px): Kalimdor on the left, around the Maelstrom,
# the small island below it, then up the big yellow continent on the right.
WAYPOINTS = [(96, 292), (128, 336), (166, 318), (150, 272), (186, 252), (196, 316),
             (240, 348), (262, 300), (300, 318), (334, 286), (318, 236), (360, 214),
             (344, 170), (372, 140)]
MIDDLE_X = 6   # the island: an X before the last one


def catmull_rom(points, steps=120):
    result = []
    padded = [points[0]] + points + [points[-1]]
    for i in range(1, len(padded) - 2):
        p0, p1, p2, p3 = padded[i - 1], padded[i], padded[i + 1], padded[i + 2]
        for k in range(steps):
            t = k / steps
            result.append(tuple(0.5 * (2 * p1[c] + (-p0[c] + p2[c]) * t + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * t * t
                                  + (-p0[c] + 3 * p1[c] - 3 * p2[c] + p3[c]) * t * t * t) for c in (0, 1)))
    result.append(points[-1])
    return result


def path_points():
    wandering = [(x + rng.uniform(-6, 6), y + rng.uniform(-6, 6)) for x, y in WAYPOINTS]
    return catmull_rom(wandering)


def split_by_length(points):
    dashes, current, walked, index = [], [points[0]], 0.0, 0
    drawing, target = True, DASH_PATTERN[0]
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        walked += math.hypot(x1 - x0, y1 - y0)
        if drawing:
            current.append((x1, y1))
        if walked >= target:
            walked = 0.0
            if drawing:
                dashes.append(current)
                index += 1
                target = GAP + rng.uniform(-3, 3)
            else:
                current = [(x1, y1)]
                target = DASH_PATTERN[index % len(DASH_PATTERN)] * rng.uniform(0.9, 1.1)
            drawing = not drawing
    if drawing and len(current) > 1:
        dashes.append(current)
    return dashes


def pencil_line(draw, points, width):
    jitter = [(x + rng.uniform(-0.6, 0.6), y + rng.uniform(-0.6, 0.6)) for x, y in points[::4]] + [points[-1]]
    pressure = rng.uniform(0.85, 1.1)
    draw.line(jitter, fill=255, width=int(width * pressure), joint="curve")
    for x, y in (jitter[0], jitter[-1]):
        r = width * pressure * 0.45
        draw.ellipse((x - r, y - r, x + r, y + r), fill=255)


def graphite_grain():
    noise = Image.new("L", (N, N // 8))
    noise.putdata([rng.randint(0, 255) for _ in range(noise.width * noise.height)])
    noise = noise.resize((N, N), Image.BILINEAR).rotate(-40, resample=Image.BILINEAR, fillcolor=255)
    return noise.point(lambda v: 255 if v > 45 else 150 + v)


def layer(maskImage, color, haloStrength):
    alpha = ImageChops.multiply(maskImage.filter(ImageFilter.GaussianBlur(0.7)), graphite_grain())
    halo = maskImage.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(3)).point(lambda v: int(v * haloStrength))
    result = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    for c, a in ((PARCHMENT, halo), (color, alpha)):
        part = Image.new("RGBA", (N, N), c + (0,))
        part.putalpha(a)
        result = Image.alpha_composite(result, part)
    return result


points = path_points()
middleIndex = MIDDLE_X * 120
clearance = 40   # trail stops short of each X
trailMask = Image.new("L", (N, N), 0)
draw = ImageDraw.Draw(trailMask)
for part in (points[:middleIndex - clearance], points[middleIndex + clearance:-clearance]):
    for dash in split_by_length(part):
        pencil_line(draw, dash, WIDTH)

crossMask = Image.new("L", (N, N), 0)
draw = ImageDraw.Draw(crossMask)
for (x, y), size in ((points[middleIndex], 0.05 * N), (points[-1], 0.07 * N)):
    for (ax, ay), (bx, by) in (((-1, -1), (1, 1)), ((-1, 1), (1, -1))):
        arm = [(x + size * (ax + (bx - ax) * t), y + size * (ay + (by - ay) * t) + 3 * math.sin(t * 3)) for t in [i / 30 for i in range(31)]]
        pencil_line(draw, arm, WIDTH * 1.4)

trail = Image.alpha_composite(layer(trailMask, INK, 0.55), layer(crossMask, (196, 30, 24), 0.55))
trail.resize((128, 128), Image.LANCZOS).save("Code/Media/portrait-trail.tga", orientation=1)   # top-left origin, as StoryMode's working TGAs
