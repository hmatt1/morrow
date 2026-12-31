"""What the tests share: a copy of the real ontology to break, and the shape of a case that breaks it."""

from __future__ import annotations

import functools
import json
import re
import shutil
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path

import pytest
from morrow_ontology.cli import ROOT, find_problems
from morrow_ontology.model import Ontology, data_files, load


@functools.cache
def real(direction: str | None = None) -> Ontology:
    """The ontology as it is in the repository, read once. Nothing may change it: use a Copy for that."""
    return load(ROOT, direction=direction)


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

    def retune(self, change: Callable[[dict], object]) -> None:
        """Changes every entry of the data."""
        for path in data_files(self.root / "ontology", samples=True):
            document = json.loads(path.read_text(encoding="utf-8"))
            for node in document["@graph"]:
                change(node)
            path.write_text(json.dumps(document), encoding="utf-8")

    def lift(self, rule: str) -> None:
        """Takes a rule out of rules.ttl, and changes nothing else."""
        path = self.root / "ontology/rules.ttl"
        text, found = re.subn(rf"^life:{rule} a life:Rule ;.*?\n\n", "", path.read_text(encoding="utf-8"), flags=re.MULTILINE | re.DOTALL)
        assert found == 1, rule
        path.write_text(text, encoding="utf-8")

    def problems(self, direction: str | None = None) -> list[str]:
        return find_problems(load(self.root, direction=direction))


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


@pytest.fixture
def life(tmp_path: Path) -> Copy:
    return Copy(tmp_path)
