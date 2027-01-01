"""The rule book: every definition, and what the schema says of components and records, as plain data.

It is read through the build's own reader (`morrow_ontology.model`), and kept as one JSON file so that a life can begin without reading the
ontology again. That file is named by a print of all it was made from, so a changed ontology is always read anew. An entry is a dictionary
with `@class`, its `@name` and every field of its class: what was left out has its default, a list that was left out is empty, and anything
else is None. A part is the same without a name.
"""

from __future__ import annotations

import hashlib
import json
import os
from functools import lru_cache
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
CACHE = Path(__file__).resolve().parent / ".cache"

Entry = dict[str, Any]


def plain(value: Any) -> Any:
    """A value of the build's reader as plain data."""
    if isinstance(value, tuple):
        return [plain(item) for item in value]
    if not hasattr(value, "cls"):
        return value
    fields = {name: plain(value[name]) for name in value.cls.fields}
    return {"@class": value.cls.name, **fields}


def written(o: Any) -> dict[str, Any]:
    """All the simulation needs of an ontology, as JSON can hold it."""
    from morrow_ontology.causality import withheld
    from morrow_ontology.model import LIFE

    def field(f: Any) -> dict[str, Any]:
        bound = None
        if f.bound:
            bound = {"how": f.bound.how, "limit": f.bound.limit, "lowest": list(f.bound.forgets_lowest), "never": f.bound.never_forgets}
        return {
            "kind": f.kind,
            "range": f.range,
            "required": f.required,
            "many": f.many,
            "keyedBy": f.keyed_by,
            "identifiedBy": list(f.identified_by),
            "bound": bound,
        }

    entries = {name: {"@name": name, **plain(e)} for name, e in sorted(o.entries.items()) if not o.in_module(name)}
    classes = {
        c.name: {
            "root": c.root,
            "fields": {name: field(f) for name, f in c.fields.items()},
            "recognizedBy": c.recognized_by,
            **({"ownedBy": list(c.owned_by), "writeOnce": c.write_once, "setsAside": c.sets_aside} if c.root == "Component" else {}),
        }
        for c in o.classes.values()
        if c.root in ("Component", "Record") and not o.in_module(c.name)
    }
    abstract = sorted({a.rsplit("#", 1)[-1] for c in o.classes.values() for a in map(str, o.ancestors(c.uri))})
    return {
        "entries": entries,
        "classes": classes,
        "entities": sorted(name for name in o.entities if not o.in_module(name)),
        "kindsOf": {
            name: [c.name for c in o.kinds_of(name) if not o.in_module(c.name)] for name in abstract if (LIFE[name], None, None) in o.schema
        },
        "someone": sorted(str(u).rsplit("#", 1)[-1] for u in o.leaves(LIFE.Someone)),
        "goesRound": sorted(str(name) for name in o.schema.objects(LIFE.Primitive, LIFE.goesRound)),
        "withheld": {i.name: withheld(o, i) for i in o.all("IllnessDefinition")},
    }


class Book:
    """The definitions, asked for by name or by class. Nothing ever changes it."""

    def __init__(self, data: dict[str, Any]) -> None:
        self.data = data
        self.entries: dict[str, Entry] = data["entries"]
        self.classes: dict[str, dict[str, Any]] = data["classes"]
        self.entities: list[str] = data["entities"]
        self.someone = frozenset(data["someone"])
        self._by_class: dict[str, list[Entry]] = {}
        for entry in self.entries.values():
            self._by_class.setdefault(entry["@class"], []).append(entry)
        self.components = {name: c for name, c in self.classes.items() if c["root"] == "Component"}
        # By the property that holds it: the component something is in.
        self.component_of = {prop: name for name, c in self.components.items() for prop in c["fields"]}
        self.systems = sorted(self.all("System"), key=lambda s: s["order"])
        (self.world_rules,) = self.all("WorldRulesDefinition")

    def __getitem__(self, name: str) -> Entry:
        return self.entries[name]

    def all(self, class_name: str) -> list[Entry]:
        """Every entry of a class or of any kind of it, in the order of their names."""
        names = self.data["kindsOf"].get(class_name, [class_name])
        return sorted((e for name in names for e in self._by_class.get(name, ())), key=lambda e: e["@name"])


def files_of(root: Path, direction: str | None) -> list[Path]:
    folder = root / "ontology"
    found = [
        *folder.glob("schema/**/*.ttl"),
        *folder.glob("shapes/**/*.ttl"),
        *folder.glob("data/**/*.jsonld"),
        *folder.glob("samples/*.jsonld"),
    ]
    if direction:
        found += (folder / "samples" / "directions" / direction).glob("*.json*")
    return sorted([*found, folder / "rules.ttl", Path(__file__)])


@lru_cache(maxsize=8)
def read(root: Path = ROOT, direction: str | None = None) -> Book:
    """The book of an ontology, with its samples and perhaps a direction laid over them."""
    print_of = hashlib.sha256((direction or "").encode())
    for path in files_of(root, direction):
        print_of.update(path.name.encode() + b"\0" + path.read_bytes())
    cached = CACHE / f"book-{print_of.hexdigest()[:24]}.json"
    if cached.is_file():
        return Book(json.loads(cached.read_text(encoding="utf-8")))
    from morrow_ontology.model import load

    o = load(root, direction=direction)
    if o.load_problems:
        raise ValueError("the ontology can't be read: " + "; ".join(o.load_problems))
    data = written(o)
    CACHE.mkdir(exist_ok=True)
    (CACHE / ".gitignore").write_text("*\n", encoding="utf-8")
    fresh = cached.with_suffix(f".{os.getpid()}")
    fresh.write_text(json.dumps(data), encoding="utf-8")
    fresh.replace(cached)  # whoever else is writing the same one at the same time writes the same
    return Book(data)
