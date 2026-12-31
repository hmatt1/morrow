"""The command line: `morrow-ontology build` checks the ontology and writes the generated files, `check` only checks."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from . import atlas, causality, structure, swift
from .model import Ontology, OntologyError, data_context, load

ROOT = Path(__file__).resolve().parents[2]

# Each stage relies on the ones before it, so the first to find a problem is the last to run.
STAGES = [
    ("Schema and shapes", [structure.check_schema, structure.check_names]),
    ("Data", [structure.check_shapes]),
    ("Contracts", [structure.check_components, structure.check_systems]),
    (
        "Rules of life",
        [
            causality.check_life_stages,
            causality.check_windows,
            causality.check_nature_and_nurture,
            causality.check_feedback_loops,
            causality.check_conditions,
        ],
    ),
]


def find_problems(o: Ontology) -> list[str]:
    for stage, checks in STAGES:
        problems = [f"{stage}: {problem}" for check in checks for problem in check(o)]
        if problems:
            return problems
    return []


def generate(o: Ontology) -> dict[str, str]:
    """Every generated file, by its path from the root."""
    context = json.dumps({"@context": data_context(o.schema)}, indent=2) + "\n"
    return {"ontology/context.jsonld": context, "ATLAS.md": atlas.generate(o), **swift.generate(o)}


def main() -> int:
    parser = argparse.ArgumentParser(prog="morrow-ontology", description=__doc__)
    parser.add_argument("command", choices=["build", "check"], help="check also fails when a generated file is out of date")
    command = parser.parse_args().command

    try:
        o = load(ROOT)
    except OntologyError as error:
        print(f"[FAIL] {error}", file=sys.stderr)
        return 1
    problems = find_problems(o)
    if problems:
        print(f"[FAIL] {len(problems)} problem(s), so nothing was written:", file=sys.stderr)
        print("\n".join(f"  - {problem}" for problem in problems), file=sys.stderr)
        return 1
    print(f"[PASS] {len(o.data)} facts about life hold together.")
    for line in causality.report(o):
        print(f"[REPORT] {line}")

    files = generate(o)
    stale = [path for path, content in files.items() if not (ROOT / path).is_file() or (ROOT / path).read_text(encoding="utf-8") != content]
    if command == "check":
        if stale:
            print(f"[FAIL] out of date, run `uv run morrow-ontology build`: {', '.join(stale)}", file=sys.stderr)
        return 1 if stale else 0
    for path in stale:
        (ROOT / path).parent.mkdir(parents=True, exist_ok=True)
        (ROOT / path).write_text(files[path], encoding="utf-8", newline="\n")
        print(f"  wrote {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
