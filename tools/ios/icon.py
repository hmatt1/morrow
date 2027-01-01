#!/usr/bin/env python3
"""The icon: what one sees first of Pip in Wind country, a tail and two ears over the grass.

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


def icon(c):
    im = Image.new("RGB", (N, N), c["sky"])
    d = ImageDraw.Draw(im)

    def shape(points, color):
        d.polygon([(x * N, y * N) for x, y in points], fill=color)

    def disc(x, y, r, color):
        d.ellipse([(x - r) * N, (y - r) * N, (x + r) * N, (y + r) * N], fill=color)

    # Sky in bands with a slow wave in their edges, a sun, and one hill.
    for y, name in ((0.3, "mid"), (0.52, "low")):
        shape([(0, 1), *((i / 60, y + 0.016 * math.sin(i / 11 + y * 9)) for i in range(61)), (1, 1)], c[name])
    disc(0.755, 0.245, 0.118, c["cloud"])
    shape([(0, 1), *((i / 60, 0.66 - 0.05 * math.sin(i / 60 * 3.6 + 0.5)) for i in range(61)), (1, 1)], c["hill"])
    chance = random.Random(4)

    def grass(n, y, high, color, lean=0.1):
        for i in range(n):
            x, h = (i + chance.random()) / n * 1.2 - 0.12, high * chance.uniform(0.6, 1.15)
            b, w = lean * chance.uniform(0.4, 1.5), 0.0125 * chance.uniform(0.8, 1.3)
            shape(
                [
                    (x - w, y + 0.06),
                    (x + b * 0.35 - w * 0.7, y - h * 0.55),
                    (x + b, y - h),
                    (x + b * 0.35 + w * 0.7, y - h * 0.55),
                    (x + w, y + 0.06),
                ],
                color,
            )

    shape([(0, 1), (0, 0.76), (0.5, 0.73), (1, 0.75), (1, 1)], c["back"])
    grass(60, 0.78, 0.13, c["back"])
    # The tail: one large shape that ends in five points, its tip in cream.
    line, wide = [(0.47, 0.95), (0.31, 0.77), (0.24, 0.55), (0.3, 0.33)], [0.04, 0.15, 0.15]
    shape(along(line, wide), c["red"])
    shape(along(line, wide, (0.3, 1)), c["red2"])
    edge = [(0.118, 0.44), (0.2, 0.505), (0.243, 0.425), (0.29, 0.52), (0.345, 0.425), (0.395, 0.49), (0.447, 0.385)]
    tips = [(0.47, 0.25), (0.412, 0.262), (0.418, 0.135), (0.345, 0.2), (0.3, 0.083), (0.262, 0.2), (0.17, 0.145)]
    tips += [(0.178, 0.262), (0.09, 0.29)]
    shape(edge + tips, c["cream"])
    shape([(0.345, 0.425), (0.395, 0.49), (0.447, 0.385), (0.47, 0.25), (0.412, 0.262), (0.418, 0.135), (0.372, 0.3)], c["cream2"])
    # The ears, curved like horns, and a little of the head.
    left, right = (
        [(0.665, 0.72), (0.625, 0.56), (0.53, 0.475), (0.445, 0.515)],
        [(0.755, 0.72), (0.79, 0.555), (0.875, 0.475), (0.955, 0.53)],
    )
    for line in (left, right):
        shape(along(line, [0.032, 0.044, 0.036, 0.002]), c["red"])
        shape(along(line, [0.032, 0.044, 0.036, 0.002], (0.25, 1) if line is right else (-1, -0.25)), c["red2"])
    disc(0.71, 0.79, 0.112, c["cream"])
    grass(46, 0.9, 0.17, c["root"])
    grass(40, 1.0, 0.24, c["grass"])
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
