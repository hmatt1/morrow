"""The command line: `morrow-ontology build` checks the ontology and writes the generated files, `check` only checks."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from . import atlas, causality, inheritance, rules_page, stories, structure
from .model import Check, Ontology, OntologyError, data_context, load

ROOT = Path(__file__).resolve().parents[2]

# Each stage relies on the ones before it, so the first to find a problem is the last to run.
STAGES: list[tuple[str, list[Check]]] = [
    ("Input", [structure.check_input]),
    (
        "Structure",
        [
            structure.check_vocabulary,
            structure.check_roots,
            structure.check_numbers,
            structure.check_meanings,
            structure.check_choices,
            structure.check_saved,
            structure.check_nothing_is_foretold,
            structure.check_fields_and_shapes,
            structure.check_defaults,
            structure.check_recognition,
            structure.check_components,
            structure.check_outsiders,
            structure.check_rules,
            structure.check_names,
            structure.check_retired,
            structure.check_samples_stay_apart,
            structure.check_schema_shapes,
        ],
    ),
    ("Shapes", [structure.check_shapes]),
    (
        "Contracts",
        [
            structure.check_systems,
            structure.check_writers,
            structure.check_circles,
            structure.check_roles,
            structure.check_participants,
            structure.check_influences,
            structure.check_signal_order,
            structure.check_kinds,
            structure.check_ages,
            inheritance.check_founders,
            inheritance.check_mutations,
            inheritance.check_directions,
        ],
    ),
    ("Rules of life", causality.CHECKS),
]
# The stories are told with the samples, so there are none to check without them.
STORIES: tuple[str, list[Check]] = ("Stories", [stories.check])


def find_problems(o: Ontology, samples: bool = True) -> list[str]:
    problems: list[str] = []
    for stage, checks in [*STAGES, *([STORIES] if samples else [])]:
        problems += [f"{stage}: {problem}" for check in checks for problem in check(o)]
        # A broken vocabulary makes sound input look wrong, so the first two are told together.
        if problems and stage != "Input":
            return problems
    return []


def generate(o: Ontology) -> dict[str, str]:
    """Every generated file, by its path from the root."""
    context = json.dumps({"@context": data_context(o.schema)}, indent=2) + "\n"
    return {"ontology/context.jsonld": context, "ATLAS.md": atlas.generate(o), "docs/RULES.md": rules_page.generate(o)}


def main() -> int:
    parser = argparse.ArgumentParser(prog="morrow-ontology", description=__doc__)
    parser.add_argument("command", choices=["build", "check"], help="check also fails when a generated file is out of date")
    command = parser.parse_args().command

    try:
        o, bare = load(ROOT), load(ROOT, samples=False)
    except OntologyError as error:
        print(f"[FAIL] {error}", file=sys.stderr)
        return 1
    problems = find_problems(o) or [f"without the samples: {problem}" for problem in find_problems(bare, samples=False)]
    if problems:
        print(f"[FAIL] {len(problems)} problem(s), so nothing was written:", file=sys.stderr)
        print("\n".join(f"  - {problem}" for problem in problems), file=sys.stderr)
        return 1
    print(f"[PASS] {len(o.entries)} definitions and systems hold together, and {len(bare.entries)} without the samples.")
    for line in [*structure.open_rules(o), *causality.report(o)]:
        print(f"[REPORT] {line}")

    files = generate(o)
    stale = [path for path, content in files.items() if not (ROOT / path).is_file() or (ROOT / path).read_text(encoding="utf-8") != content]
    if command == "check":
        if stale:
            print(f"[FAIL] out of date, run `uv run morrow-ontology build`: {', '.join(stale)}", file=sys.stderr)
        return 1 if stale else 0
    for path in stale:
        (ROOT / path).write_text(files[path], encoding="utf-8", newline="\n")
        print(f"  wrote {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
