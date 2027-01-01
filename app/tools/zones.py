#!/usr/bin/env python3
"""Where the city of each time zone lies: app/Core/Sources/MorrowCore/Resources/zones.json, {name: [north, east]} in degrees.

    uv run --no-project --with tzdata python app/tools/zones.py

From zone.tab and the links of tzdata.zi in the time zone database, which is in the public domain."""

import json
import re
from importlib.resources import files
from pathlib import Path

ZONEINFO = files("tzdata") / "zoneinfo"


def degrees(text: str) -> float:
    """+DDMM, +DDMMSS, +DDDMM or +DDDMMSS."""
    digits = text[1:]
    whole = len(digits) - (4 if len(digits) > 5 else 2)
    value = int(digits[:whole]) + int(digits[whole : whole + 2]) / 60
    return round(-value if text[0] == "-" else value, 1)


zones = {}
for line in (ZONEINFO / "zone.tab").read_text(encoding="utf-8").splitlines():
    if line and line[0] != "#":
        _, where, name = line.split("\t")[:3]
        north, east = re.findall(r"[+-]\d+", where)
        zones[name] = [degrees(north), degrees(east)]
links = [line.split()[1:3] for line in (ZONEINFO / "tzdata.zi").read_text(encoding="utf-8").splitlines() if line.startswith("L ")]
for _ in range(3):  # a link may lead to another one
    for to, name in links:
        if name not in zones and to in zones:
            zones[name] = zones[to]
        if to not in zones and name in zones:
            zones[to] = zones[name]
out = Path(__file__).parents[1] / "Core/Sources/MorrowCore/Resources/zones.json"
rows = ",\n".join(f" {json.dumps(n)}: {json.dumps(zones[n])}" for n in sorted(zones))
out.write_text("{\n" + rows + "\n}\n", encoding="utf-8", newline="\n")
print(len(zones), "zones,", out.stat().st_size, "bytes")
