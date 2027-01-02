"""What the tests share: a copy of the real ontology to break, and the shape of a case that breaks it."""

from __future__ import annotations

import functools
import json
import os
import re
import shutil
from collections.abc import Callable, Iterable
from dataclasses import dataclass
from pathlib import Path

import pytest
from morrow_ontology.cli import ROOT, find_problems
from morrow_ontology.model import Ontology, data_files, load
from morrow_ontology.stories import outdated
from parts import part_to_run


def pytest_collection_modifyitems(config: pytest.Config, items: list[pytest.Item]) -> None:
    """With PART only one part of all that was asked for is run. See parts.py."""
    if asked := os.environ.get("PART"):
        try:
            mine = part_to_run([item.nodeid for item in items], asked)
        except ValueError as error:
            raise pytest.UsageError(str(error)) from error
        config.hook.pytest_deselected(items=[item for item in items if item.nodeid not in mine])
        items[:] = [item for item in items if item.nodeid in mine]


@functools.cache
def real(direction: str | None = None) -> Ontology:
    """The ontology as it is in the repository, read once. Nothing may change it: use a Copy for that."""
    return load(ROOT, direction=direction)


# The directions that have groups in them, in a repository that has the module for that.
WITH_GROUPS = ("behavior-first", "wild-valley")


class Copy:
    """A copy of the ontology to break."""

    def __init__(self, root: Path) -> None:
        self.root = root
        shutil.copytree(ROOT / "ontology", root / "ontology")

    def _file_with(self, name: str) -> tuple[Path, dict]:
        for path in data_files(self.root / "ontology", samples=True):
            document = json.loads(path.read_text(encoding="utf-8"))
            if any(node["@id"] == f"life:{name}" for node in document["@graph"]):
                return path, document
        raise KeyError(name)

    def set(self, name: str, **fields: object) -> None:
        """Changes fields of one entry. None removes a field."""
        path, document = self._file_with(name)
        node = next(n for n in document["@graph"] if n["@id"] == f"life:{name}")
        for key, value in fields.items():
            if value is None:
                del node[key]
            else:
                node[key] = value
        path.write_text(json.dumps(document), encoding="utf-8")

    def remove(self, *names: str) -> None:
        for name in names:
            path, document = self._file_with(name)
            document["@graph"] = [n for n in document["@graph"] if n["@id"] != f"life:{name}"]
            path.write_text(json.dumps(document), encoding="utf-8")

    def add(self, name: str, cls: str, **fields: object) -> None:
        self.add_node({"@id": f"life:{name}", "@type": cls, "summary": "Added by a test.", **fields})

    def add_node(self, node: object) -> None:
        path = self.root / "ontology/samples/time.jsonld"
        document = json.loads(path.read_text(encoding="utf-8"))
        document["@graph"].append(node)
        path.write_text(json.dumps(document), encoding="utf-8")

    def edit(self, where: str, old: str, new: str) -> None:
        """Changes the first place some text is at, in a file or in any file of a folder, for what `set` can't say."""
        path = self.root / "ontology" / where
        files = [path] if path.suffix else sorted(p for p in path.rglob("*") if p.is_file())
        found = next((file for file in files if old in file.read_text(encoding="utf-8")), None)
        assert found, f"{where} no longer has {old!r}"
        found.write_text(found.read_text(encoding="utf-8").replace(old, new, 1), encoding="utf-8")

    def renumber(self, where: str, name: str, new: str) -> None:
        """Writes something else for the first number of that name in a file, whatever it is tuned to. `new` can have the old one as {}."""
        path = self.root / "ontology" / where
        text, found = re.subn(rf'("{name}": )(-?[\d.]+)', lambda m: m[1] + new.format(m[2]), path.read_text(encoding="utf-8"), count=1)
        assert found, f"{where} has no number called {name}"
        path.write_text(text, encoding="utf-8")

    def append(self, file: str, text: str) -> None:
        path = self.root / "ontology" / file
        path.write_text(path.read_text(encoding="utf-8") + "\n" + text, encoding="utf-8")

    def retell(self, file: str, change: Callable[[dict[str, dict]], object]) -> None:
        """Changes one story. `change` is handed everything in it by name, with the story itself as "Story"."""
        path = self.root / "ontology/samples/stories" / f"{file}.jsonld"
        document = json.loads(path.read_text(encoding="utf-8"))
        told = {("Story" if node["@type"] == "Story" else node["@id"].removeprefix("life:")): node for node in document["@graph"]}
        change(told)
        document["@graph"] = list(told.values())
        path.write_text(json.dumps(document), encoding="utf-8")

    def found(self, change: Callable[[dict[str, dict]], object]) -> None:
        """Changes what founders carry. `change` is handed each of their blocks by name."""
        _, document = self._file_with("Species_Morrow")
        species = next(n for n in document["@graph"] if n["@id"] == "life:Species_Morrow")
        change({block["block"].removeprefix("life:Block_"): block for block in species["foundsWith"]})
        self.set("Species_Morrow", foundsWith=species["foundsWith"])

    def drop_lines(self) -> None:
        """Takes out the lines founders come of, so that every founder is as its species says."""
        (self.root / "ontology/samples/lines.jsonld").unlink(missing_ok=True)

    def retune(self, change: Callable[[dict], object]) -> None:
        """Changes every entry of the data."""
        for path in data_files(self.root / "ontology", samples=True):
            document = json.loads(path.read_text(encoding="utf-8"))
            for node in document["@graph"]:
                change(node)
            path.write_text(json.dumps(document), encoding="utf-8")

    def without_taste_for(self, gene: str) -> None:
        """Takes the gene out of what draws anybody to an action. What goes by it there alone draws nobody any more."""

        def change(node: dict) -> None:
            if "appeal" in node:
                node["appeal"] = [pull for pull in node["appeal"] if all(by.get("quantity") != gene for by in parts(pull.get("scaledBy")))]

        def parts(value: object) -> list[dict]:
            return value if isinstance(value, list) else [value] if isinstance(value, dict) else []

        self.retune(change)

    def pin(self) -> None:
        """Sets the numbers that decide who has room for the wing and who is old enough for young to what they were when the stories were
        written, and has founders come of no line. What a test says of these must not depend on what they are tuned to by now."""
        self.drop_lines()
        limits = {"mostParts": 24, "deepestBranching": 4, "mostOccurrences": 12, "additionsPerPassing": 1}
        self.set("Species_Morrow", bodyLimits=limits)
        self.set("Reading_BroadestSurface", fullAt=4)
        self.set("Circumstance_BroadWinged", onlyWhen=[{"quantity": "life:Reading_BroadestSurface", "atLeast": 0.78}])
        days = {"FreshEgg": (0, 1), "RipeEgg": (1, None), "Newborn": (0, 1), "Infant": (1, 3), "Juvenile": (3, 7), "Adolescent": (7, 14)}
        for name, (starts, ends) in {**days, "Adult": (14, 100), "Elder": (100, None)}.items():
            self.set(f"LifeStage_{name}", startsAtDay=starts, **({"endsAtDay": ends} if ends else {}))

    def lift(self, rule: str) -> None:
        """Takes a rule out of rules.ttl, and changes nothing else."""
        path = self.root / "ontology/rules.ttl"
        text, found = re.subn(rf"^life:{rule} a life:Rule ;.*?\n\n", "", path.read_text(encoding="utf-8"), flags=re.MULTILINE | re.DOTALL)
        assert found == 1, rule
        path.write_text(text, encoding="utf-8")

    def problems(self, direction: str | None = None) -> list[str]:
        return find_problems(load(self.root, direction=direction))

    def outdated(self, direction: str | None = None) -> list[str]:
        """What the build only reports about the stories, when nothing is wrong."""
        o = load(self.root, direction=direction)
        assert find_problems(o) == []
        return outdated(o)


def scale_numbers(life: Copy, names: Iterable[str], by: float) -> None:
    """Multiplies every number of these names in the definitions. It stays within its unit, just short of an end it would go past, and a
    whole number that isn't 0 stays at least 1."""
    fields = {f.name: f for c in real().classes.values() for f in c.fields.values() if f.name in names}

    def scaled(name: str, number: float) -> float:
        f, more = fields[name], number * by
        if f.range == "integer":
            return max(1, round(more)) if number else 0
        lowest, highest = f.unit.lowest, f.unit.highest
        if highest is not None and more >= highest:
            return 0.999 * highest
        return 0.999 * lowest if lowest is not None and more <= lowest < 0 else more

    def scale(node: dict) -> None:
        for key, value in node.items():
            if key in fields and isinstance(value, (int, float)):
                node[key] = scaled(key, value)
            for part in value if isinstance(value, list) else [value]:
                if isinstance(part, dict):
                    scale(part)

    life.retune(scale)


@dataclass(frozen=True)
class Case:
    """One way to break the ontology, and what the build must say about it.

    `holds` names the shape or check that has to say it, when that one enforces a rule. test_structure.py expects one for each.
    """

    break_it: Callable[[Copy], object]
    expected: str
    holds: str | None = None
    direction: str | None = None  # the direction it is broken in

    def check(self, life: Copy) -> None:
        self.break_it(life)
        problems = life.problems(self.direction)
        assert any(self.expected in problem for problem in problems), problems


def takes_a_day(c: Copy) -> None:
    """As a kind of creature could be whose eggs take their time."""
    c.set("Species_Morrow", hatchesWhen=[{"duringStage": "life:LifeStage_RipeEgg"}, {"quantity": "life:State_Incubation", "atLeast": 0.95}])


def forgets(system: str, component: str) -> Callable[[Copy], object]:
    """A system isn't handed one component any more, in whatever way it was."""

    def change(c: Copy) -> None:
        _, document = c._file_with(f"System_{system}")
        node = next(node for node in document["@graph"] if node["@id"] == f"life:System_{system}")
        keys = [key for key in ("reads", "sees", "readsAtStart") if f"life:{component}" in node.get(key, ())]
        c.set(f"System_{system}", **{key: [name for name in node[key] if name != f"life:{component}"] for key in keys})

    return change


@pytest.fixture
def life(tmp_path: Path) -> Copy:
    return Copy(tmp_path)
