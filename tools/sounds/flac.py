"""Puts the finished sounds into the app, as FLAC: a fifth as large, and not a bit of them lost.

    uv run --no-project --with soundfile==0.14.0 --with numpy==2.6.0 python -I tools/sounds/flac.py <folder with the .caf files>

Every file in that folder goes in, and whatever else was there goes out. That the app plays each of them, and has each that it plays, `HeardTests` checks.
"""
import pathlib
import sys

import numpy as np
import soundfile as sf

out = pathlib.Path(__file__).resolve().parents[2] / "app/Core/Sources/MorrowCore/Resources/Sounds"
source = {p.stem: p for p in pathlib.Path(sys.argv[1]).glob("*.caf")}
out.mkdir(exist_ok=True)
for old in out.glob("*.flac"):
    if old.stem not in source:
        old.unlink()
size = was = 0
for name, path in sorted(source.items()):
    samples, rate = sf.read(path, dtype="int16")
    assert rate == 48000 and samples.ndim == 1, name
    sf.write(out / f"{name}.flac", samples, rate, format="FLAC", subtype="PCM_16", compression_level=1.0)
    again, _ = sf.read(out / f"{name}.flac", dtype="int16")
    assert np.array_equal(samples, again), name
    size += (out / f"{name}.flac").stat().st_size
    was += path.stat().st_size
print(f"{len(source)} sounds, {size / 1e6:.2f} MB, and {was / 1e6:.2f} MB before")
