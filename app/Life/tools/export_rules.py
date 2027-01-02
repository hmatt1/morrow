"""Writes the files that a life in Swift is lived by: all definitions, the words of the diary, and how a world begins.

    uv run python app/Life/tools/export_rules.py

`rules.json` is what `morrow-ontology export` writes, letter for letter.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from morrow_ontology.exporting import export
from morrow_ontology.model import load

from simulation.book import ROOT

RESOURCES = Path(__file__).resolve().parents[1] / "Sources" / "Definitions" / "Resources"


def rules() -> str:
    """The export of this checkout's ontology."""
    return export(load(ROOT))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--to", type=Path, default=RESOURCES, help="the folder they go to")
    args = parser.parse_args()
    args.to.mkdir(parents=True, exist_ok=True)

    def write(name: str, text: str) -> None:
        (args.to / name).write_text(text, encoding="utf-8", newline="\n")

    write("rules.json", rules())
    texts = json.loads((ROOT / "simulation" / "data" / "texts.json").read_text(encoding="utf-8"))
    # Here it counts in which order things stand in a dictionary. In JSON they have none, so each becomes a list.
    texts["habits"]["lots"] = [{"kind": kind, "says": says} for kind, says in texts["habits"]["lots"].items()]
    texts["marks"] = [{"name": name, **kind} for name, kind in texts["marks"].items()]
    # How often a week anybody at all does something, by the kind of home: the diary tells what one does more than others.
    texts["ordinary"] = json.loads((ROOT / "simulation" / "data" / "ordinary.json").read_text(encoding="utf-8"))
    write("texts.json", json.dumps(texts, indent=1, ensure_ascii=False) + "\n")
    start = json.loads((ROOT / "simulation" / "data" / "players.json").read_text(encoding="utf-8"))["start"]
    write("start.json", json.dumps({name: start[name] for name in ("species", "things")}, indent=1, ensure_ascii=False) + "\n")
    print(f"Written to {args.to}")


if __name__ == "__main__":
    main()
