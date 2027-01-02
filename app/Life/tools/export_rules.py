"""Writes the files that a life in Swift is lived by: all definitions, the words of the diary, and how a world begins.

    uv run python app/Life/tools/export_rules.py

`rules.json` is what `morrow-ontology export` writes, letter for letter. `calm.json` says which of them there are not in a world where
nobody falls ill and nobody dies.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

from morrow_ontology.exporting import export
from morrow_ontology.model import load

from simulation.book import ROOT

RESOURCES = Path(__file__).resolve().parents[1] / "Sources" / "Definitions" / "Resources"


def rules(direction: str = "") -> str:
    """The export of this checkout's ontology, with one of its directions laid over it."""
    return export(load(ROOT, direction=direction or None))


def without(plain: dict[str, Any], other: dict[str, Any]) -> str:
    """A direction that only leaves something out, as what it leaves out: so nobody has to carry nearly the same file twice."""
    gone = []
    for name, entries in plain["definitions"].items():
        there = {e["id"]: e for e in other["definitions"][name]}
        gone += [e["id"] for e in entries if e["id"] not in there]
        if [e for e in entries if e["id"] in there] != other["definitions"][name]:
            raise SystemExit(f"This direction does more than leave something out: see {name}")
    if plain["systems"] != other["systems"]:
        raise SystemExit("This direction changes systems")
    return json.dumps({"of": plain["fingerprint"], "fingerprint": other["fingerprint"], "without": sorted(gone)}, indent=1) + "\n"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--to", type=Path, default=RESOURCES, help="the folder they go to")
    args = parser.parse_args()
    args.to.mkdir(parents=True, exist_ok=True)

    def write(name: str, text: str) -> None:
        (args.to / name).write_text(text, encoding="utf-8", newline="\n")

    exported = rules()
    write("rules.json", exported)
    write("calm.json", without(json.loads(exported), json.loads(rules("calm"))))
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
