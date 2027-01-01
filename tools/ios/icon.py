#!/usr/bin/env python3
"""The icon: Pip has come up out of the grass of Wind country, a tail, two ears like sickles, and somebody who looks at you.
The owner has chosen it; it changes only when they ask for that.

    python tools/ios/icon.py        needs Pillow; writes the three pictures of app/Morrow/Assets.xcassets

Two tones and hard edges, as everything in the game. Drawn four times as large and made smaller, so that the edges are smooth."""

import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

TO = Path(__file__).resolve().parents[2] / "app" / "Morrow" / "Assets.xcassets"
SIZE, N = 1024, 4096

DAY = {
    "sky": "#7fcfcb",
    "mid": "#a5dccd",
    "low": "#d3ead0",
    "cloud": "#fff6dc",
    "cloud2": "#f3b596",
    "hill": "#8cc4a6",
    "red": "#e23a62",
    "red2": "#9c0f4a",
    "cream": "#fff1d6",
    "cream2": "#eab592",
    "back": "#a8bb4d",
    "grass": "#e2d568",
    "root": "#8fae48",
}
NIGHT = DAY | {
    "sky": "#0d2c37",
    "mid": "#123a45",
    "low": "#1f5459",
    "cloud": "#ffeebb",
    "cloud2": "#ffeebb",
    "hill": "#174a50",
    "red": "#d43a62",
    "red2": "#6d1146",
    "cream": "#f2e6c6",
    "cream2": "#8fa79b",
    "back": "#1d5a56",
    "grass": "#5fae95",
    "root": "#337a70",
}
GRAY = dict(
    zip(
        DAY,
        (
            "#101010",
            "#161616",
            "#1e1e1e",
            "#2c2c2c",
            "#262626",
            "#242424",
            "#c9c9c9",
            "#8a8a8a",
            "#ffffff",
            "#b4b4b4",
            "#3a3a3a",
            "#6e6e6e",
            "#505050",
        ),
    )
)


def curve(points, n=60):
    """A smooth line through points."""
    p = [points[0], *points, points[-1]]

    def at(a, b, c, d, t):
        return (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3) / 2

    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        out += [(at(a[0], b[0], c[0], d[0], i / n), at(a[1], b[1], c[1], d[1], i / n)) for i in range(n)]
    return [*out, points[-1]]


def along(points, widths, side=(-1, 1)):
    """A shape as wide as said along a line. side: how much of the breadth on either hand."""
    line, left, right = curve(points), [], []
    for i, (x, y) in enumerate(line):
        (x0, y0), (x1, y1) = line[max(0, i - 1)], line[min(len(line) - 1, i + 1)]
        s = i / (len(line) - 1) * (len(widths) - 1)
        k = min(int(s), len(widths) - 2)
        ease = (1 - math.cos((s - k) * math.pi)) / 2
        w, long = widths[k] + (widths[k + 1] - widths[k]) * ease, math.hypot(x1 - x0, y1 - y0) or 1
        nx, ny = -(y1 - y0) / long * w, (x1 - x0) / long * w
        left.append((x + nx * side[0], y + ny * side[0]))
        right.append((x + nx * side[1], y + ny * side[1]))
    return left + right[::-1]


DAY |= {"eye": "#1b1033", "light": "#fffaf0", "blush": "#ff9d8a"}
NIGHT |= {"eye": "#0d0a1c", "light": "#fff6dc", "blush": "#c9707f", "cream2": "#b9b492"}
GRAY |= {"eye": "#0a0a0a", "light": "#ffffff", "blush": "#d0d0d0", "cloud": "#565656"}

X, Y, R = 0.675, 0.7, 0.185


def icon(c):
    im = Image.new("RGB", (N, N), c["sky"])
    d = ImageDraw.Draw(im)

    def shape(p, col):
        d.polygon([(x * N, y * N) for x, y in p], fill=c[col])

    def H(u, v):
        return (X + u * R, Y + v * R)  # on the head, in its radius

    def oval(u, v, ru, rv, col, turn=0.0):
        a, b = math.sin(turn), math.cos(turn)
        k = [(math.cos(i / 120 * math.tau) * ru, math.sin(i / 120 * math.tau) * rv) for i in range(120)]
        shape([H(u + p * b - q * a, v + p * a + q * b) for p, q in k], col)

    for y, name in ((0.3, "mid"), (0.52, "low")):
        shape([(0, 1), *((i / 60, y + 0.016 * math.sin(i / 11 + y * 9)) for i in range(61)), (1, 1)], name)
    sx, sy, sr = 0.775, 0.175, 0.095
    d.ellipse([(sx - sr) * N, (sy - sr) * N, (sx + sr) * N, (sy + sr) * N], fill=c["cloud"])
    shape([(0, 1), *((i / 60, 0.66 - 0.05 * math.sin(i / 60 * 3.6 + 0.5)) for i in range(61)), (1, 1)], "hill")
    chance = random.Random(4)

    def blade(x, y, h, b, w, col):
        shape(
            [
                (x - w, y + 0.06),
                (x + b * 0.35 - w * 0.7, y - h * 0.55),
                (x + b, y - h),
                (x + b * 0.35 + w * 0.7, y - h * 0.55),
                (x + w, y + 0.06),
            ],
            col,
        )

    def grass(n, y, high, col, free=None):
        for i in range(n):
            x, h = (i + chance.random()) / n * 1.2 - 0.12, high * chance.uniform(0.6, 1.15)
            b, w = 0.1 * chance.uniform(0.4, 1.5), 0.0125 * chance.uniform(0.8, 1.3)
            if free and free[0] < x + b and x < free[1]:
                continue
            blade(x, y, h, b, w, col)

    shape([(0, 1), (0, 0.76), (0.5, 0.73), (1, 0.75), (1, 1)], "back")
    grass(60, 0.78, 0.13, "back")

    # The tail, as the owner likes it.
    def T(p):
        return [((x - 0.3) * 0.97 + 0.245, (y - 0.6) * 0.97 + 0.6) for x, y in p]

    line, wide = T([(0.4, 0.87), (0.31, 0.77), (0.24, 0.55), (0.3, 0.33)]), [0.09, 0.1455, 0.1455]
    shape(along(line, wide), "red")
    shape(along(line, wide, (0.3, 1)), "red2")
    edge = [(0.118, 0.44), (0.2, 0.505), (0.243, 0.425), (0.29, 0.52), (0.345, 0.425), (0.395, 0.49), (0.447, 0.385)]
    tips = [
        (0.47, 0.25),
        (0.412, 0.262),
        (0.418, 0.135),
        (0.345, 0.2),
        (0.3, 0.083),
        (0.262, 0.2),
        (0.17, 0.145),
        (0.178, 0.262),
        (0.09, 0.29),
    ]
    shape(T(edge + tips), "cream")
    shape(T([(0.345, 0.425), (0.395, 0.49), (0.447, 0.385), (0.47, 0.25), (0.412, 0.262), (0.418, 0.135), (0.372, 0.3)]), "cream2")
    grass(46, 0.9, 0.17, "root")
    # The back, one sweep from the tail to behind the cheek, and a cream edge of belly under it.
    top = curve([(0.27, 0.86), (0.33, 0.775), (0.42, 0.722), (0.52, 0.735), (0.62, 0.79)], 30)
    shape([*top, (0.62, 0.885), (0.45, 0.868), (0.33, 0.885)], "cream2")
    shape([*top, (0.62, 0.845), *curve([(0.56, 0.835), (0.46, 0.815), (0.36, 0.845), (0.28, 0.9)], 20)], "red")

    # The ears: long, all red, bent like sickles, dark on the side away from the sky.
    def ear(outer, inner, middle):
        a, b, m = (curve([H(*q) for q in line], 40) for line in (outer, inner, middle))
        shape(a + b[::-1], "red")
        shape(m + b[::-1], "red2")

    for k in (-1, 1):
        ear(
            [(k * 0.2, -0.8), (k * 0.36, -1.42), (k * 0.78, -1.92), (k * 1.22, -1.9), (k * 1.5, -1.5)],
            [(k * 0.7, -0.62), (k * 0.84, -1.16), (k * 1.08, -1.5), (k * 1.5, -1.5)],
            [(k * 0.5, -0.7), (k * 0.66, -1.3), (k * 0.98, -1.66), (k * 1.26, -1.64), (k * 1.5, -1.5)],
        )
    # The head, in two tones, and the red of the forehead that runs under both ears.
    oval(0, 0, 1.04, 0.96, "cream")
    rim = [H(math.cos(t) * 1.04, math.sin(t) * 0.96) for t in [math.radians(a) for a in range(-62, 62, 2)]]
    inner = curve([H(0.3, -0.5), H(0.62, -0.42), H(0.86, -0.12), H(0.84, 0.26), H(0.56, 0.72), H(0.49, 0.84)], 16)
    shape([H(0.3, -0.5), H(0.42, -0.88), *rim, *inner[::-1]], "cream2")
    brow = [H(math.cos(t) * 1.04, math.sin(t) * 0.96) for t in [math.radians(a) for a in range(-136, -43, 2)]]
    shape([H(-0.72, -0.72), *brow, H(0.72, -0.72), H(0.34, -0.47), H(0.16, -0.66), H(0, -0.34), H(-0.16, -0.66), H(-0.34, -0.47)], "red")
    for side in (-1, 1):
        u, v = side * 0.49, 0.08
        oval(u, v, 0.24, 0.305, "eye", side * 0.1)
        oval(u - 0.075, v - 0.125, 0.082, 0.098, "light")
        oval(u + 0.085, v + 0.14, 0.048, 0.05, "light")
        oval(side * 0.74, 0.44, 0.125, 0.07, "blush")
    oval(0, 0.37, 0.092, 0.066, "eye")
    # It sits in the grass: a few blades cross the chin, and none the face.
    chance = random.Random(11)

    def front(n, y, high, col):
        for i in range(n):
            x, h = (i + chance.random()) / n * 1.2 - 0.12, high * chance.uniform(0.65, 1.15)
            b, w = 0.1 * chance.uniform(0.4, 1.5), 0.0135 * chance.uniform(0.85, 1.35)
            tip = x + b * 0.8
            if 0.5 < tip < 0.85:
                u = (tip - 0.675) / 0.19
                h = min(h, y - (0.878 - 0.05 * u * u - 0.012 * chance.random()))
            blade(x, y, h, b, w, col)

    front(44, 0.94, 0.19, "root")
    front(40, 1.0, 0.24, "grass")
    for x, h, b, w in ((0.565, 0.165, 0.05, 0.016), (0.745, 0.175, 0.045, 0.016), (0.8, 0.19, 0.06, 0.015)):
        blade(x, 1.0, h, b, w, "grass")
    return im.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    folder = TO / "AppIcon.appiconset"
    folder.mkdir(parents=True, exist_ok=True)
    images, info = [], {"author": "xcode", "version": 1}
    for look, colors in ((None, DAY), ("dark", NIGHT), ("tinted", GRAY)):
        name = f"icon-{look}.png" if look else "icon.png"
        im = icon(colors)
        (im.convert("L") if look == "tinted" else im).save(folder / name, optimize=True)
        entry = {"filename": name, "idiom": "universal", "platform": "ios", "size": "1024x1024"}
        images.append(entry | ({"appearances": [{"appearance": "luminosity", "value": look}]} if look else {}))
    (folder / "Contents.json").write_text(json.dumps({"images": images, "info": info}, indent=2) + "\n", newline="\n")
    (TO / "Contents.json").write_text(json.dumps({"info": info}, indent=2) + "\n", newline="\n")


if __name__ == "__main__":
    main()
