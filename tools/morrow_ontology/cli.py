"""The command line: `morrow-ontology build` checks the ontology and writes the generated files, `check` only checks, and `export`
writes all there is as one JSON file."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from rdflib import Graph

from . import atlas, causality, exporting, inheritance, numbers_page, occasions, population, reference, rules_page, stories, structure
from .model import Check, Ontology, OntologyError, data_context, directions, load

ROOT = Path(__file__).resolve().parents[2]

# What is so of the schema, the shapes and the rules, whatever is written with them.
VOCABULARY: list[Check] = [
    structure.check_vocabulary,
    structure.check_roots,
    structure.check_numbers,
    structure.check_meanings,
    structure.check_choices,
    structure.check_saved,
    structure.check_nothing_is_foretold,
    structure.check_player_never_designs,
    structure.check_nothing_is_rewritten,
    structure.check_only_age_ends_a_full_life,
    structure.check_fields_and_shapes,
    structure.check_defaults,
    structure.check_recognition,
    structure.check_components,
    structure.check_storage,
    structure.check_what_worlds_tell_each_other,
    structure.check_outsiders,
    structure.check_rules,
    structure.check_schema_shapes,
    population.check_no_pool_is_saved,
]
# Each stage relies on the ones before it, so the first to find a problem is the last to run.
STAGES: list[tuple[str, list[Check]]] = [
    ("Input", [structure.check_input]),
    ("Structure", [*VOCABULARY, structure.check_names, structure.check_retired, structure.check_samples_stay_apart]),
    ("Shapes", [structure.check_shapes]),
    (
        "Contracts",
        [
            structure.check_systems,
            structure.check_systems_know_enough,
            structure.check_eggs_are_safe,
            structure.check_only_pethood_protects,
            structure.check_illnesses_reach_whom_they_are_for,
            structure.check_help_counts_until_it_has_worked,
            structure.check_head_counts_are_whole,
            structure.check_writers,
            structure.check_circles,
            structure.check_roles,
            structure.check_participants,
            structure.check_visiting,
            structure.check_homes,
            structure.check_whoever_is_cut_off_has_shelter,
            structure.check_everything_shows,
            structure.check_body_can_be_seen,
            structure.check_influences,
            structure.check_signal_order,
            structure.check_kinds,
            structure.check_one_old_age,
            structure.check_ends_wait_for_what_it_does,
            occasions.check_dates,
            structure.check_ages,
            inheritance.check_founders,
            inheritance.check_newborns_have_a_face,
            inheritance.check_mutations,
            inheritance.check_shared_among,
            inheritance.check_circles_of_color,
            inheritance.check_directions,
            structure.check_released_cores,
            population.check_rules_for_groups,
            population.check_feeding,
        ],
    ),
    ("Rules of life", [*causality.CHECKS, population.check_ways_can_be_lived]),
]
# The stories are told with the samples, so there are none to check without them.
STORIES: tuple[str, list[Check]] = ("Stories", [stories.check])
# What is released is the game itself, with its samples and without any direction.
RELEASE: tuple[str, list[Check]] = ("Release", [exporting.check_version])


# What nothing was wrong with but perhaps its stories, by fingerprint, and the vocabularies nothing was wrong with. The same text is read
# into the same graphs, so neither is checked twice.
SOUND: set[str] = set()
SOUND_VOCABULARIES: set[tuple[Graph, Graph, Graph]] = set()


def find_problems(o: Ontology, samples: bool = True) -> list[str]:
    problems: list[str] = []
    vocabulary = o.schema, o.shapes, o.rule_facts
    for stage, checks in STAGES if o.written not in SOUND else ():
        known = VOCABULARY if vocabulary in SOUND_VOCABULARIES else ()
        problems += [f"{stage}: {problem}" for check in checks if check not in known for problem in check(o)]
        # A broken vocabulary makes sound input look wrong, so the first two are told together.
        if problems and stage != "Input":
            return problems
        if stage == "Structure":
            SOUND_VOCABULARIES.add(vocabulary)
    SOUND.add(o.written)
    last = [STORIES, *([RELEASE] if o.direction is None else [])] if samples else []
    return [f"{stage}: {problem}" for stage, checks in last for check in checks for problem in check(o)]


def generate(o: Ontology) -> dict[str, str]:
    """Every generated file, by its path from the root."""
    context = json.dumps({"@context": data_context(o.schema)}, indent=2) + "\n"
    pages = {"ATLAS.md": atlas.generate(o), "docs/REFERENCE.md": reference.generate(o), "docs/RULES.md": rules_page.generate(o)}
    pages |= {"docs/NUMBERS.md": numbers_page.generate(o), "docs/EXPORT.md": exporting.page(o)}
    return {"ontology/context.jsonld": context, **pages}


def export(path: Path) -> int:
    """Writes the export to a file, unless something is wrong with what would be in it."""
    try:
        o = load(ROOT)
        problems = find_problems(o)
        text = "" if problems else exporting.export(o)
    except OntologyError as error:
        problems = [str(error)]
    if problems:
        print(f"[FAIL] {len(problems)} problem(s), so nothing was written:", file=sys.stderr)
        print("\n".join(f"  - {problem}" for problem in problems), file=sys.stderr)
        return 1
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")
    print(f"  wrote {path} ({len(text.encode()) / 1e6:.1f} MB)")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(prog="morrow-ontology", description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("build", help="check everything and write the generated files")
    commands.add_parser("check", help="only check, which also fails when a generated file is out of date")
    commands.add_parser("export", help="write every definition and system as one JSON file").add_argument("file", type=Path)
    given = parser.parse_args()
    command = given.command
    if command == "export":
        return export(given.file)

    try:
        o, bare = load(ROOT), load(ROOT, samples=False)
        ways = {name: load(ROOT, direction=name) for name in directions(ROOT)}
    except OntologyError as error:
        print(f"[FAIL] {error}", file=sys.stderr)
        return 1
    problems = find_problems(o) or [f"without the samples: {problem}" for problem in find_problems(bare, samples=False)]
    problems = problems or [f"with the direction {name}: {problem}" for name, way in ways.items() for problem in find_problems(way)]
    if problems:
        print(f"[FAIL] {len(problems)} problem(s), so nothing was written:", file=sys.stderr)
        print("\n".join(f"  - {problem}" for problem in problems), file=sys.stderr)
        return 1
    print(f"[PASS] {len(o.entries)} definitions and systems hold together, and {len(bare.entries)} without the samples.")
    lifted = {name: f" (without {' and '.join(sorted(way.without.lifts))})" if way.without.lifts else "" for name, way in ways.items()}
    print(f"[PASS] So they do with each direction: {', '.join(name + lifted[name] for name in ways)}.")
    outdated = stories.outdated(o)
    for name, way in ways.items():
        outdated += [f"with the direction {name}: {line}" for line in stories.outdated(way) if line not in outdated]
    for line in [*structure.open_rules(o), *structure.lifted_rules(o), *causality.report(o), *outdated]:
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
