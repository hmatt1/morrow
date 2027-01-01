"""Writes the files that a life in Swift is lived by: all definitions, the words of the diary, and how a world begins.

    uv run python app/Life/tools/export_rules.py
    uv run python app/Life/tools/export_rules.py --exporter ../morrow

`rules.json` is what `morrow-ontology export` writes, letter for letter. An ontology from before there was one is read and written by the
build of another checkout. `calm.json` says which of them there are not in a world where nobody falls ill and nobody dies.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any

from simulation.book import ROOT, read

RESOURCES = Path(__file__).resolve().parents[1] / "Sources" / "Definitions" / "Resources"


EXPORT = """
import sys
from pathlib import Path
from morrow_ontology import exporting
from morrow_ontology.model import load
root = Path(sys.argv[1])
if not (root / "ontology" / exporting.VERSION).is_file():
    exporting.rules_version = lambda o: 1
sys.stdout.buffer.write(exporting.export(load(root, direction=sys.argv[2] or None)).encode())
"""


def rules(other: Path | None, direction: str = "") -> str:
    """The export of this checkout's ontology, with one of its directions laid over it. In a process of its own, so
    that two builds are never mixed up."""
    tools = (other or ROOT).resolve() / "tools"
    made = subprocess.run(
        [sys.executable, "-c", EXPORT, str(ROOT), direction],
        env={**os.environ, "PYTHONPATH": str(tools)},
        stdout=subprocess.PIPE,
        check=True,
    )
    return made.stdout.decode()


def same(a: Any, b: Any) -> bool:
    """Whether a value of Python's book is one of the export, in whatever order their lists are."""
    if isinstance(a, list):
        left = list(b)
        for one in a:
            at = next((i for i, other in enumerate(left) if same(one, other)), None)
            if at is None:
                return False
            del left[at]
        return not left
    if isinstance(a, dict):
        return b.get("kind", a["@class"]) == a["@class"] and all(same(value, b[key]) for key, value in a.items() if key[0] != "@")
    return a == (b.removeprefix("life:") if isinstance(b, str) else b)


def order(a: Any, b: Any) -> dict[str, Any] | None:
    """In which order Python has the lists of something, where the export has another: by field, by place in the export's list, and under
    `order` where in the export each one of Python's is."""
    found: dict[str, Any] = {}
    if isinstance(a, dict):
        found = {key: order(value, b[key]) for key, value in a.items() if key[0] != "@" and value is not None}
    elif isinstance(a, list):
        left, places = list(range(len(b))), []
        for one in a:
            at = next(i for i in left if same(one, b[i]))
            left.remove(at)
            places.append(at)
        found = {str(at): order(one, b[at]) for one, at in zip(a, places)}
        if places != sorted(places):
            found["order"] = places
    return {key: value for key, value in found.items() if value} or None


def orders(exported: dict[str, Any]) -> str:
    """Python adds and multiplies, and gives ids, in the order in which its book has a list. The export has each in the one order there is.
    Where those differ this says how, and as soon as Python goes by that order too there is nothing in it, and it can go."""
    data = read().data
    there = {one["id"][5:]: one for some in [*exported["definitions"].values(), exported["systems"]] for one in some}
    wrong = [name for name, e in data["entries"].items() if name not in there or not same(e, there[name])]
    if wrong:
        raise SystemExit(f"The export says something else than simulation/book.py of: {', '.join(wrong)}")
    found = {name: how for name, e in data["entries"].items() if (how := order(e, there[name]))}
    return json.dumps({"of": exported["fingerprint"], "orders": found}, sort_keys=True, separators=(",", ":")) + "\n"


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
    parser.add_argument("--exporter", type=Path, help="another checkout, whose build writes the export while this one has none")
    args = parser.parse_args()
    args.to.mkdir(parents=True, exist_ok=True)

    def write(name: str, text: str) -> None:
        (args.to / name).write_text(text, encoding="utf-8", newline="\n")

    exported = rules(args.exporter)
    write("rules.json", exported)
    write("orders.json", orders(json.loads(exported)))
    write("calm.json", without(json.loads(exported), json.loads(rules(args.exporter, "calm"))))
    texts = json.loads((ROOT / "simulation" / "data" / "texts.json").read_text(encoding="utf-8"))
    # The only place where it counts in which order things stand in a dictionary. In JSON they have none, so it becomes a list.
    texts["habits"]["lots"] = [{"kind": kind, "says": says} for kind, says in texts["habits"]["lots"].items()]
    write("texts.json", json.dumps(texts, indent=1, ensure_ascii=False) + "\n")
    start = json.loads((ROOT / "simulation" / "data" / "players.json").read_text(encoding="utf-8"))["start"]
    write("start.json", json.dumps(start, indent=1, ensure_ascii=False) + "\n")
    print(f"Written to {args.to}")


if __name__ == "__main__":
    main()
