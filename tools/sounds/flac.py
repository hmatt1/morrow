"""Puts the finished sounds into the app, as FLAC: a fifth as large, and not a bit of them lost.

    uv run --no-project --with soundfile==0.14.0 --with numpy==2.6.0 python -I tools/sounds/flac.py <folder with the .caf files>

Only what the app plays (app/Core/Sources/MorrowCore/Sounds/Tones.swift) goes in, and what it doesn't play any more goes out.
"""
import pathlib
import re
import sys

import numpy as np
import soundfile as sf

root = pathlib.Path(__file__).resolve().parents[2] / "app/Core/Sources/MorrowCore"
source, out = pathlib.Path(sys.argv[1]), root / "Resources/Sounds"
wanted = set()
for stem, takes in re.findall(r'Way\(stem: "([^"]+)", takes: (\d+)', (root / "Sounds/Tones.swift").read_text(encoding="utf8")):
    n = int(takes)
    wanted |= {stem} if n == 1 else {f"{stem}-{i:02}" if stem == "egg" else f"{stem}-{i}" for i in range(1, n + 1)}
out.mkdir(exist_ok=True)
for old in out.glob("*.flac"):
    if old.stem not in wanted:
        old.unlink()
size = was = 0
for name in sorted(wanted):
    samples, rate = sf.read(source / f"{name}.caf", dtype="int16")
    assert rate == 48000 and samples.ndim == 1, name
    sf.write(out / f"{name}.flac", samples, rate, format="FLAC", subtype="PCM_16", compression_level=1.0)
    again, _ = sf.read(out / f"{name}.flac", dtype="int16")
    assert np.array_equal(samples, again), name
    size += (out / f"{name}.flac").stat().st_size
    was += (source / f"{name}.caf").stat().st_size
print(f"{len(wanted)} sounds, {size / 1e6:.2f} MB, and {was / 1e6:.2f} MB before")
