#!/usr/bin/env python3
"""The game's one typeface, Fraunces italic, cut into the four weights and sizes that are used: app/Morrow/Fonts.

    python tools/ios/fonts.py <Fraunces-Italic[SOFT,WONK,opsz,wght].ttf>        needs fonttools

The source is ofl/fraunces of github.com/google/fonts, under the SIL Open Font License, which goes along (OFL.txt). Fixed instances, because
SwiftUI doesn't reliably reach the axes of a font that has several. rvrn has to stay: without it h, l, k and b are curled and
hard to read. Latin with its accents; other scripts fall back to the system's serif."""

import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

TO = Path(__file__).resolve().parents[2] / "app" / "Morrow" / "Fonts"
# Name, weight, optical size: what somebody is called, what is said of it, the words to touch, and the title of a page
CUTS = (("BeastsName", 560, 14), ("BeastsLine", 330, 14), ("BeastsWord", 430, 14), ("BeastsTitle", 420, 14))


def main():
    TO.mkdir(parents=True, exist_ok=True)
    for name, weight, size in CUTS:
        font = instancer.instantiateVariableFont(TTFont(sys.argv[1]), {"wght": weight, "opsz": size, "SOFT": 0, "WONK": 0})
        options = subset.Options(
            layout_features=["rvrn", "kern", "liga", "mark", "mkmk", "ccmp", "locl"], name_IDs=["*"], notdef_outline=True
        )
        cut = subset.Subsetter(options)
        cut.populate(unicodes=[*range(0x20, 0x250), *range(0x2010, 0x2028), 0x2030, 0x2032, 0x2033, 0x20AC, 0x2212])
        cut.subset(font)
        for entry in font["name"].names:
            text = {1: name, 2: "Regular", 3: f"{name} of Fraunces", 4: name, 6: name, 16: name, 17: "Regular"}.get(entry.nameID)
            if text:
                entry.string = text
        font["OS/2"].usWeightClass = 400
        font.save(TO / f"{name}.ttf")
        print(name, (TO / f"{name}.ttf").stat().st_size)


if __name__ == "__main__":
    main()
